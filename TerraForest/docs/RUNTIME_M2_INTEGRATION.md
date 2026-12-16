<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 implementation and the 3 ms gap

16 December 2026 · [Implementation plan](RUNTIME_IMPLEMENTATION_PLAN.md) · [Five milestones](RUNTIME_MILESTONES.md) · [Evidence reader](../tools/analyze_m2_integration.py)

**Stop before the final comparison.** The simulation prototype ran end to
end in the test arena. It missed 330 of 2,028 deadlines. The worst step
needs 5.7078 ms removed. The controls disagree on when saved bodies become
active and how later contacts evolve. No measured improvement applies to
the complete game step. M2 remains at **one of two attempts**, with
**zero of two routes qualified**. Keep the implementation local and off.

## What is built

| Responsibility | Delivered locally | Still blocking use in play |
| --- | --- | --- |
| Actor update | Native world registry, ordered spacing pass, body entry and exit checks, cached clip names and joint descriptions, standing approach and live motion guard | Much of the original behavior, animation, navigation and collision work remains. Combined host and callback cost is inside control variation. |
| Physics | Preserve all bodies in order, skip the idle joint setup and restore joint types on transfer. All four checkpoints through the first physical solve match the original. | Later contact sequences vary even in unchanged controls. Synchronous collision shape installation alone exceeds the deadline. |
| Saved state | Six real saved records, pose reconstruction with cached transforms, checked publication and cancellation | Real-time service publishes on different ticks. Full game save, reload, wake and pressure parity remain open. |
| Retirement | Remove a departing actor from the roster, allow its last scheduled callback, confirm destruction before reusing its slot | Four aligned retirement steps still miss. Two roster releases take longer in this single candidate capture. Sustained replacement pressure is unqualified. |
| Complete step | Direct cost from opening service through scene completion, engine physics and handoff, plus separate first-use tests and a replay of ten saved schedules | No bound for both rendered routes, catch-up, 30 Hz authority or 120 Hz vehicles. No full-game comparison was started. |

The only runtime gain carried forward is the **local** [50.8% median
reduction in rig setup](RUNTIME_IMPLEMENTATION_PLAN.md#ordered-rig-registration)
in the earlier five pairs. That measures construction for two groups of
13 actors. It does not establish a saving on every tick.

## One combined calibration

The two controls (A1 and A2) use ordinary operations inside the same
instrumented harness. B enables the combined implementation. Each process
used the same Steam Godot 4.7.2 executable, 384 pinned inputs including
the existing project libraries, the same saved world, 60 Hz simulation
and original Jolt settings. All ran on AC in Legion Quiet Mode on a
private desktop, headless. These are elapsed microseconds measured at
10 MHz. No graphics, display timing, FPS or rendered-route result.

<!-- combined:step -->
| Run | p95 | p99 | Maximum | Worst margin | Over | Longest streak | First miss | Worst location |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | 4436.1 | 6275.6 | 14389.6 | -11389.6 | 334 | 27 | fixed/30 | ordinary/206 |
| A2 | 4579.6 | 6592.6 | 9868.2 | -6868.2 | 396 | 15 | fixed/13 | loaded/199 |
| B | 4400.5 | 5908.9 | 8707.8 | -5707.8 | 330 | 8 | fixed/3 | ordinary/65 |
<!-- /combined:step -->

The deadline is inclusive. Every overrun counts. The whole step starts
after fixture preparation and ends at the next process signal, including
the final registry drain check. It includes probe time. Between-block
setup, roster release and separate first-use checks are reported apart
from those steps. The test creates a cleanup victim before opening its
sample and checks publication, rejection or retirement inside the sample.
The test cannot establish a full admission-to-play bound.

<!-- combined:blocks -->
| Block | Ticks | A1 over | A2 over | B over | B p95 | B p99 | B max | All three over / aligned |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| empty | 64 | 0 | 0 | 0 | 30.4 | 61.2 | 61.2 | 0 / 64 |
| fixed | 576 | 64 | 95 | 95 | 4487 | 5905.2 | 6862.9 | 13 / 566 |
| settle | 128 | 8 | 12 | 12 | 3873.8 | 5251.2 | 5760 | 0 / 128 |
| loaded | 288 | 24 | 122 | 29 | 4004 | 5968.9 | 6445.9 | 1 / 288 |
| bare | 288 | 25 | 37 | 41 | 4254.9 | 6375.9 | 6583.3 | 1 / 288 |
| cleanup | 384 | 55 | 55 | 66 | 4468.7 | 5578.1 | 6628.4 | 4 / 384 |
| ordinary | 300 | 158 | 75 | 87 | 4837.8 | 6576.3 | 8707.8 | — |
<!-- /combined:blocks -->

The last column compares the same offset, action, saved identity, awake
count, contact and navigation work, and matching progress before and
after a fixed preparation step. All 2,028 steps still count in the total.
Across the 1,718 aligned offsets, **19 missed in all three processes**.
The fixed misses include configuration, fitting and publication.
Cleanup misses at 41, 121, 201 and 329 all retire a published actor.
No single aligned offset exceeded 3 ms in the engine tail alone in
all three processes. The class of stall recurs at different offsets.

## Cost owners

These intervals are measured within B. Each last-column value removes
only that row's measured wall time from every step, holding all other
work fixed. It is an optimistic diagnostic. No removal is credited.
Intent, movement and animation are inside the callback interval. Intent
includes the live guard. The delete queue is inside scene completion.

<!-- combined:owners -->
| B interval | Total ms | Peak µs | Peak location | Whole µs | Alone over | Misses if free |
| --- | --- | --- | --- | --- | --- | --- |
| Service | 178.853 | 3084.1 | ordinary/44 | 6238 | 1 | 259 |
| Lifetime | 6.134 | 47.3 | fixed/239 | 3305.3 | 0 | 328 |
| Host | 590.047 | 3716.4 | fixed/445 | 6095.8 | 3 | 217 |
| Callbacks | 3019.280 | 6692.7 | ordinary/65 | 8707.8 | 87 | 25 |
| Intent | 934.905 | 5305 | ordinary/65 | 8707.8 | 5 | 167 |
| Movement | 777.342 | 3702 | fixed/321 | 6689.3 | 2 | 195 |
| Animation | 838.167 | 4785 | fixed/501 | 6862.9 | 6 | 180 |
| After callbacks through scene | 720.066 | 4789.2 | bare/197 | 6406.7 | 2 | 199 |
| Delete queue | 46.514 | 2162.8 | cleanup/178 | 4745.4 | 0 | 314 |
| Server | 429.151 | 3567.8 | bare/146 | 5708.7 | 3 | 237 |
<!-- /combined:owners -->

At the worst step, ordinary offset 65, record 41 was configuring.
Saved service used 800.3 µs, the host 388.6 µs and callbacks 6,692.7 µs.
Inside callbacks, the body timers reported 6,539 µs including 5,305 µs
of intent. An elapsed interval can include waiting. It does not identify
the amount recoverable by rewriting those decisions in native code.

<!-- combined:residual -->
| Run | Host + callbacks | Service | Scene | Servers | Combined tail | Without host + callbacks |
| --- | --- | --- | --- | --- | --- | --- |
| A1 | 140 | 0 | 5 | 2 | 10 | 17 |
| A2 | 154 | 1 | 8 | 3 | 12 | 13 |
| B | 124 | 1 | 2 | 3 | 9 | 13 |
<!-- /combined:residual -->

These are counts above 3 ms. Scene includes deferred work, timers,
transforms, deletion and completion. Servers include both physics
servers, worker synchronization and delivery to the process signal.
Their sum is the combined tail. In B, 13 misses survive even removing
the full host and callback intervals. No shift of work to another frame,
assumed scheduler improvement or subtraction of probes is allowed.

### Wall time, CPU and memory

Values below are elapsed milliseconds and main-thread cycles in millions
summed over the same work. The last four rows are separate from the step
totals. Setup and attachment are nested inside admissions. All phases
through handoff reconcile at the original counter resolution.

<!-- combined:scope -->
| Scope | A1 ms / M cycles | A2 ms / M cycles | B ms / M cycles |
| --- | --- | --- | --- |
| Whole step | 4942.907 / 11268.93 | 5152.891 / 11728.02 | 4943.530 / 11220.19 |
| Saved service | 194.834 / 469.98 | 190.958 / 446.73 | 178.853 / 438.10 |
| Lifecycle | 7.338 / 15.49 | 6.730 / 16.45 | 6.134 / 14.94 |
| Host | 719.521 / 1689.89 | 752.888 / 1733.59 | 590.047 / 1399.87 |
| Body callback interval | 2892.125 / 6776.54 | 3023.167 / 7090.64 | 3019.280 / 6996.40 |
| Host + callbacks | 3611.646 / 8466.44 | 3776.054 / 8824.23 | 3609.326 / 8396.28 |
| After callbacks through scene | 710.936 / 1661.15 | 740.055 / 1745.57 | 720.066 / 1685.13 |
| Delete queue within scene | 47.858 / 105.61 | 47.413 / 107.00 | 46.514 / 111.28 |
| Servers and handoff | 418.153 / 655.87 | 439.092 / 695.04 | 429.151 / 685.75 |
| 26 admissions | 77.462 / 191.60 | 92.757 / 230.72 | 70.633 / 165.15 |
| Rig setup within admissions | 25.628 / 63.45 | 29.173 / 72.55 | 13.036 / 32.24 |
| Bone attachment within setup | 2.117 / 5.27 | 2.541 / 6.32 | 2.173 / 5.39 |
| Two roster releases | 9.225 / 20.06 | 9.956 / 24.83 | 11.169 / 24.28 |
<!-- /combined:scope -->

Compared with A1, B saves 129.474 ms in the host over the full capture,
but callbacks take 127.155 ms longer. The combined difference is only
about 2.32 ms across all 2,028 steps, versus 164.408 ms between controls.
Worker CPU, extra setup objects and release costs also need review.
A single unscored B cannot establish an optimization or regression.

<!-- combined:cpu -->
| Run | Main ms | Worker ms | Extra span ms | Worker M cycles | Engine MiB | RSS MiB | Private MiB | Setup objects Δ | Nodes Δ | Net B |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | 4437.5 | 1296.9 | 46.3 | 2689.4 | 151.81 | 235.04 | 233.88 | 2158 | 2054 | 12807022 |
| A2 | 4718.8 | 1156.2 | 57.0 | 3194.8 | 151.80 | 235.54 | 224.88 | 2158 | 2054 | 12807022 |
| B | 4453.1 | 1984.4 | 47.5 | 2800.8 | 151.64 | 235.42 | 235.02 | 2184 | 2054 | 12257582 |
<!-- /combined:cpu -->

Main and worker columns use OS thread CPU counters. Worker windows
enclose the server interval, with the extra wall coverage shown above.
CPU samples overlap in time. Keep them separate from wall cost. Engine,
working set and private commit are peaks. Objects, nodes and bytes are
net changes for the two 13-actor admissions. No gross allocator trace
is available. The process resource monitor had no GPU samples and marks
its telemetry incomplete. These numbers cannot qualify graphics or
machine-wide resource use.

## State, delivery and release

Every capture matched the original Steam movement and work checks over
24,144 roster turns, 37,099 slide contacts, 1,351 route units, 15,184
scans, 30,368 rays and 15,184 sweeps. This covers the earlier
[192–223 discrepancy](RUNTIME_IMPLEMENTATION_PLAN.md#ordered-rig-registration).
The hashes include the downstream offsets. B kept all 195 bone bodies in
each 13-actor cohort in the same space and order, with 182 idle constraints
deferred. Both 13-actor groups and every cleanup victim were released.

Godot can deliver one more callback after removal from the roster.
The owner now records the generation and exact physics tick on unlink.
It lets that generation finish its last callback and verifies destruction
before recycling the slot. The 24 last updates matched in transform,
velocity, collision count and state. Together with the ordinary turns
this gives **24,168 checked entries and exits**. Six logical worlds
reserved, attached and drained 173 objects. There were 72 cancellations,
12 saved publications and three transfers to active physics. The largest
live set was 19 of 32. No live rejection, outstanding slot or owed turn
remained. Four deliberate invalid operations were refused in a separate
test. These checks cover this schedule only.

### Restoring saved bodies

Each restoration block published 44, 45, 41, 43, 42 and 40 in order
with 81 bones, 246 shapes and 32,788 points in aggregate. The geometry
matched. Fixed service pins the publication offsets and partitions fitting.
Configuration can still vary within those slots. Ordinary service uses
the real 750 µs preparation budget. Navigation still has a fixed six-unit
allowance in both conditions. This is only a partial natural-service test.

<!-- combined:progress -->
| Run | Block | Publication offsets | First change | Changed progress ticks | Changed rig hashes | Install µs | Late of 6 |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | fixed | 95, 191, 287, 383, 479, 575 | — | 0 | 0 | 37089 | 3 |
| A1 | ordinary | 15, 46, 77, 108, 140, 172 | — | 0 | 0 | 41234 | 6 |
| A2 | fixed | 95, 191, 287, 383, 479, 575 | 194 | 3 | 0 | 42451 | 5 |
| A2 | ordinary | 11, 44, 76, 107, 137, 168 | 2 | 65 | 10 | 34965 | 5 |
| B | fixed | 95, 191, 287, 383, 479, 575 | 99 | 4 | 0 | 37242 | 6 |
| B | ordinary | 13, 44, 76, 106, 137, 168 | 2 | 62 | 10 | 33887 | 5 |
<!-- /combined:progress -->

First change and differing progress counts compare pending identity,
configuration stage and bone, remaining fit and hand work, record state
and active count with A1. Rig hashes cover blocks of up to 32 ticks.
Late counts refer to complete publication steps over 3 ms. Installation
is the total for six records. In ordinary service both A2 and B already
differ from A1 at offset 2. Neither identical final geometry nor an
empty queue proves that consumers saw the same bodies at the same time.

<!-- combined:allocation -->
| Run | Block | Objects Δ | Nodes Δ | Engine Δ B | Peak growth in one step B |
| --- | --- | --- | --- | --- | --- |
| A1 | fixed | 973 | 621 | 4498882 | 251076 |
| A1 | ordinary | 959 | 621 | 4834390 | 174504 |
| A2 | fixed | 973 | 621 | 4499670 | 251076 |
| A2 | ordinary | 987 | 621 | 4845142 | 174360 |
| B | fixed | 973 | 621 | 4581406 | 316612 |
| B | ordinary | 973 | 621 | 4920314 | 174360 |
<!-- /combined:allocation -->

Object and node deltas account for the two timing markers freed on
each step. Byte deltas use the engine's static memory counter.

## Live first use

The prior owner deferred all disposable joints. The repaired transfer
recreates the 14 joint types for this fixture immediately before the
normal death path clears them and fits the current pose. It then uses
the original complete joint settings at activation. The separate profiled
handoff check matched the initial, fitted, bound and solved state of all
15 bones, including the three previously different positions. Its controls
first differed at sample 7. Transfer took 2.5, 1.9 and 654.6 µs in A1,
A2 and B respectively. That extra B work belongs to first use.

The direct test repeats activation after timed service, then twice in
new physics spaces in each process. Compare the first sequence with A1
after service, and both fresh sequences with the first fresh A1 sequence.
Each has 48 observations including suspension at 18 and wake at 21.
The first solved state matched within each condition. Even the two
fresh A1 sequences differed at sample 4. The cause of later divergence
remains open. A different order of contact reports could change a hash.
There is no tolerance, reordering or choice of a more favorable control.

<!-- combined:activation -->
| Run | World | Contacts | First change | Transfer | Install | Fit | Activate | Inner total | Observed span |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A1 | Following service | 1164 | — | 1.0 | 9726 | 12552 | 669 | 13232 | 15148.1 |
| A1 | Fresh 1 | 1183 | — | 0.9 | 7400 | 9767 | 648 | 10427 | 12812.9 |
| A1 | Fresh 2 | 1202 | 4 | 0.8 | 7843 | 10319 | 658 | 10987 | 12782.1 |
| A2 | Following service | 1201 | 4 | 1.0 | 7959 | 10434 | 658 | 11102 | 12841.2 |
| A2 | Fresh 1 | 1194 | 6 | 1.0 | 12906 | 16083 | 653 | 16749 | 18688.7 |
| A2 | Fresh 2 | 1248 | 6 | 1.0 | 7799 | 10337 | 653 | 11003 | 12860.7 |
| B | Following service | 1178 | 6 | 473.3 | 8003 | 10724 | 550 | 11283 | 13609.2 |
| B | Fresh 1 | 1202 | 4 | 328.7 | 11563 | 14111 | 575 | 14696 | 16999.7 |
| B | Fresh 2 | 1194 | 6 | 319.4 | 7878 | 10337 | 699 | 11045 | 13656.3 |
<!-- /combined:activation -->

Times are µs. A dash means exact agreement through observation 47.
Install is part of fitting. Inner total is constraint capture plus fit
plus activation from the character's own timers. Transfer precedes those
intervals. The observed outer span runs from the death request through
the process signal and includes checkpoint serialization. Keep it
separate. These activations are additional tests outside the 2,028 ticks.

The same 15 bones, 45 shapes, 8,170 points and 14 final constraints
were required in every trial. Even the fastest measured install alone
used 7,400 µs, **4,400 µs over the entire step budget** before other
work. All three B inner totals exceed 11 ms. This is a repeatable
failure of the synchronous implementation on this fixture. It supplies
no universal lower bound for a different representation. Applying a
cached or delayed pose without proving exact current geometry, contacts
and availability on the due tick would change the contract.

## What this means for the game

These six positions reproduce the operation counts of settlement tick
2360 with 13 actors, 20 slide contacts, six route units, seven scans,
14 rays and seven sweeps. Each cell gives whole step / servers in µs.
Loaded includes six settled bodies. Bare has none. B misses both
offset-170 steps. No cell recreates the rendered world or explains
the 3,014 µs interval observed there.

<!-- combined:targets -->
| Run | Loaded 12 | Loaded 96 | Loaded 170 | Bare 12 | Bare 96 | Bare 170 |
| --- | --- | --- | --- | --- | --- | --- |
| A1 | 2398.5 / 117 | 2467.3 / 92.4 | 2908 / 259.3 | 1931.2 / 94.4 | 2740.7 / 165 | 2962.7 / 251.6 |
| A2 | 4661.6 / 1899.5 | 2598.6 / 161.4 | 6836.9 / 195.8 | 2005.7 / 155.7 | 2487.5 / 152.1 | 3370.2 / 162 |
| B | 2033.8 / 151.5 | 2497.4 / 138.9 | 3137.4 / 175.2 | 2503 / 224 | 2659.9 / 158.7 | 3505.2 / 134.6 |
<!-- /combined:targets -->

### Every retained schedule

The [replay](../tools/analyze_simulation_design.py) retains all 10,831
walking and 8,112 earlier arena steps with their original clocks. Each
line is an existing capture. **These are historical costs.** With no
verified mapping from this prototype to every operation and consumer
on either rendered route, the justified credit is zero. The first six
lines include instrumentation. D1 and D2 were direct fixed tests and
P1 and P2 included the profiler.

<!-- combined:history -->
| Schedule | Ticks | Over | First miss | p95 | p99 | Peak @ tick | Worst margin | Free actors over | Tail over |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| M1 Settlement | 1806 | 1793 | 1743 | 6280 | 7128 | 14165 @ 3155 | -11165 | 1 | 0 |
| M1 Apartments | 1804 | 1782 | 2470 | 6053 | 7248 | 9685 @ 2995 | -6685 | 6 | 0 |
| R1 Settlement | 1803 | 1786 | 2718 | 7346 | 8839 | 15272 @ 4334 | -12272 | 10 | 1 |
| R1 Apartments | 1805 | 1776 | 1774 | 6852 | 8676 | 13678 @ 3342 | -10678 | 10 | 0 |
| Survey Settlement | 1807 | 1807 | 1972 | 8037 | 9388 | 11896 @ 2844 | -8896 | 82 | 3 |
| Survey Apartments | 1806 | 1806 | 2312 | 7044 | 8109 | 9748 @ 2549 | -6748 | 78 | 1 |
| D1 | 2028 | 321 | fixed/2 | 3738.4 | 4524.8 | 6274.4 @ fixed/35 | -3274.4 | — | 0 |
| D2 | 2028 | 574 | fixed/27 | 4387.1 | 5775 | 10166.7 @ bare/44 | -7166.7 | — | 1 |
| P1 | 2028 | 783 | fixed/1 | 4777.6 | 6460.9 | 9277.7 @ settle/98 | -6277.7 | — | 1 |
| P2 | 2028 | 399 | fixed/2 | 4460.9 | 6270.1 | 19873.1 @ fixed/194 | -16873.1 | — | 4 |
<!-- /combined:history -->

All times are µs. Only the two rightmost counts change the arithmetic.
“Free actors” sets the entire host and body intervals to zero, holding
models, other work, boundary probes and completion fixed. This still
leaves 82 settlement and 78 apartment misses in the detailed surveys.
The [earlier sensitivity test](RUNTIME_SIMULATION_DESIGN.md#which-costs-must-change)
removed more categories. “Tail” counts only scene and server completion
above 3 ms, including handoff. No saved cost is transferred from a
different engine, inferred from FPS or discounted as a scheduler wait.

<!-- combined:focus -->
| Route | Tick | Catch-up | Actors | Models | Other | Probes | Scene | Servers | Total | Free actors margin |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Settlement | 1990 | no | 5013 | 19 | 529 | 998 | 363 | 2646 | 9568 | -1555 |
| Settlement | 2170 | yes | 5199 | 34 | 912 | 1464 | 3847 | 382 | 11838 | -3639 |
| Settlement | 2360 | no | 4470 | 21 | 603 | 1314 | 445 | 3014 | 9867 | -2397 |
| Apartments | 2530 | no | 2711 | 26 | 667 | 905 | 3169 | 174 | 7652 | -1941 |
| Apartments | 3010 | no | 2481 | 23 | 474 | 904 | 2364 | 169 | 6415 | -934 |
<!-- /combined:focus -->

At 1990 the 3,129 µs of saved-body service is inside actors. At 2360
the server interval alone exceeds the deadline by 14 µs. At 2170 and
2530 scene completion alone exceeds it by 847 and 169 µs. Retirement
at 3010 shares the deadline with other ongoing work. Even eliminating
the actor interval leaves a 934 µs deficit there with the remaining
recorded costs fixed.

## Stopping decision

Stop the component comparison at calibration. The first solved state and
the final callbacks are repaired. A1 and A2 still disagree on service
delivery and contact history. Required shape installation alone exceeds
the deadline in every live activation. Nothing in this implementation
bounds the remaining engine, scene and callback costs together. Keep the
earlier gain and the new experiment separate and disabled. No alternating
pairs, game launch, new route or attempt two followed this result.

Reopening requires a changed design or evidence and explicit scope under
the [round rules](RUNTIME_MILESTONES.md#how-a-round-ends). The
[entry conditions](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
still apply together. In particular, demonstrate same-tick preparation
of the current pose, deterministic progression through freeze and wake,
bounded replacement and cancellation, and a single measured schedule
that fits all remaining work, including first use, misses, catch-up and
handoff. Preserve the full workload. Clock qualification on both rendered
routes, natural navigation service, full persistence and 30/120 Hz
obligations remain outstanding. M3 through M5 are still waiting.

## Reproduction and exclusions

From `TerraForest/`, verify the tables or inspect every direct overrun
from the [retained evidence](DEVELOPMENT_RETENTION.md#combined-simulation-2026-12-16).
Both commands are offline.

```text
python -B tools/analyze_m2_integration.py --check
python -B tools/analyze_m2_integration.py --json
```

The following commands describe the retained local test paths. They are
for reproduction under the original conditions. The build reuses the
existing compiler, SDK and matching native artifact. It does not rebuild
Steam or install the test extension into gameplay.

```text
python -B tools/run_m2_transition.py audit
python -B tools/build_m2_step_owner.py
python -B tools/run_m2_integrated_step.py calibrate
```

* Profiled transfer used `20261216T174654446548Z`, `20261216T174823109104Z`
  and `20261216T174839972992Z`.
* The first integrated check `20261216T175915005468Z` lacked a native
  object binding callback. Explicit registration repaired the test DLL.
* The next revision's controls `20261216T180130833741Z` and
  `20261216T180149613251Z` remain with `20261216T180209852854Z`.
  Its candidate rejected the final callback during cleanup. Neither
  rejected revision supplies timing to the tables.
* The corrected calibration used `20261216T181653762140Z`,
  `20261216T181803981069Z` and `20261216T181822783936Z` in order.
  A process pass verifies capture integrity only.

Original CC0-1.0 report based on project sources and local measurements.
AI-assisted. New original tools use 0BSD. Existing notices and dependency
terms remain in force.
