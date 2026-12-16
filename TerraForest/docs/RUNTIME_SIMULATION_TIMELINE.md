<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Engine, workers and scene completion on one timeline

16 December 2026 · [Milestones](RUNTIME_MILESTONES.md#m2-simulation) · [Step design](RUNTIME_SIMULATION_DESIGN.md) · [Reproduce](#reproduction)

## Decision

**Stop here with M2 at 1/2. Keep the final comparison in reserve.**
One calibration and two complementary headless observations are complete.
The same game work can miss for different reasons. No measured correction
covers the complete 3,000 µs step. No gameplay or power change, new walk,
performance credit or route qualification. M3–M5 stay blocked.

| Observation | Evidence on a single tick | Design consequence |
| --- | --- | --- |
| B1936, restoring bodies | At least 16,011.5 µs through physics end **after** the last scene marker. The pool recorded 271,732,940 cycles around that window. | A faster actor update or process handoff cannot cover this step. No specific lock or worker is identified. |
| A1445, early rejection | After workers advanced, 61 closely spaced reads showed unchanged counters on the main thread and all 12 workers over 1,438.2 µs before physics finished. | Distinguish work, blocked time and time ready to run. The counters alone cannot choose between them. |
| B162 and A1442 | B162 spent 1,481–1,522 µs between engine timers. A1442 spent 610–659 µs from process start to the script. | The handoff has separate boundaries. Include the relevant work once. |
| B1553, retirement | 3,508.5 µs between deletion sentinels. Of that, 3,426.2 µs followed the actor's tree exit. | A short retirement callback gives no guarantee that disposal is cheap. |
| B1384, unchanged roster | The scene alone took 3,485.8 µs, including 3,231.7 µs before the deferred marker. | Fixing destruction alone leaves a separate scene delay. |

Across **4,056 fixture steps**, 625 exceeded 3 ms. Setting the entire
closing window to zero leaves 411 misses. Setting all measured project
work to zero instead leaves seven. Two scene spans and two intervals
through physics end independently exceed the deadline. The
[budget test](#what-still-has-to-fit) retains all observations, including
the ones without high-rate sampling. These are diagnostic fixture counts.
They cannot be used as gameplay rates.

## Controls and scope

Used the existing Steam Godot 4.7.2 executable and the same save,
section, actor sources, native game binaries and fixed meter as
[T1](RUNTIME_SERVER_BOUNDS.md#controlled-observations). One physics
step per process frame, 60 Hz simulation time, no rendering or FPS
conversion. AC and Legion Quiet Mode throughout. Each protected run
used an exclusive runtime slot, private desktop and unchanged
before/after input inventory. No clock, affinity, priority, driver,
firmware, scheduling policy or installed engine changes.

* [C](../reports/checks/20261216T092733271499Z/run.json) recorded three
  known tasks, then 996 calibration steps. Four separate marker controls
  inserted delays of 1,328, 1,553, 1,803 and 1,709 µs. Their placement
  was checked independently. Exclude all of C from workload statistics.
* [A](../reports/checks/20261216T092901034044Z/run.json) sampled every
  other 32-step group starting with the first in each fixture block.
  [B](../reports/checks/20261216T092928789119Z/run.json) sampled the
  complementary groups. Both retained the normal meter, profiler,
  scene markers and enclosing main and pool counters on every step.
  **Off** disables only the additional high-rate observer for that step.
  All three engine processes ran sequentially.

The common input digest is
`9b13c385b8937d2cd32257e07790108c599c7e7afd188cd1905c5991d43ddecf`.
Of 384 source paths, only the fixture, its launcher and the protected
runner differ from T1. The separate meter adds a locked build receipt.
The [offline reader](../tools/analyze_simulation_timeline.py) pins each
receipt and uncompressed log independently.

<!-- timeline:work -->
| Run | Steps | Body calls | Slides | Prefix | Ordinary rig differences | Shapes | Worker profiles | Pending tasks | Forced joins |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | 2028 | 24144 | 37099 | 192 | 10 | 162 | 0 | 0 | 0 |
| B | 2028 | 24144 | 37099 | 192 | 10 | 162 | 0 | 0 | 0 |
<!-- /timeline -->

All 64 live actor hashes, counted work and 54 fixed rig hashes match
T1 in each observation. The prefix is the 192 matching live steps in
the loaded and bare controls. Both publication schedules finish the
same six records with identical geometry. All ten ordinary rig hashes
differ from T1 in each observation. Timing changes cooperative progress.
Keep these steps in the totals and exclude them from paired estimates.
Neither ordinary spike is a deterministic replay of a historical stall.

Each run published 140 spatially deduplicated and 22 hand shapes across
the two schedules. No shape profile reported a worker cook, no hull job
was pending at the service or handoff checks and no forced join ran.
This rules out charging a measured hull join here. The other engine
workers remain in scope. Peak recorded resident bytes were 239,616,000
and 239,067,136. Peak sampled private bytes were 242,663,424 and
242,237,440. Both reported a static memory peak of 166,536,934 bytes.
No project change or claim of improved allocation or memory use.

## Clock alignment

All tables use elapsed **microseconds** except where labeled. A or B
and a number identify one engine tick in that capture. Block positions
are zero-based. The meter records 10 counter ticks per microsecond
using Windows QueryPerformanceCounter (QPC). Zero in the step inspector
is the first fixture stamp. The engine physics timer starts earlier.

| Interval | Boundaries | What remains charged |
| --- | --- | --- |
| Project J | Marks 0–4 | Service, lifetime request, host update, callbacks through the late physics node |
| Late scene S | Marks 4–10 | Deferred dispatch, timers, transforms, time before, within and after the two deletion sentinels, opening pool scan |
| Window W | Marks 10–11 | Enclosing marker, engine return including both servers, engine transition and process entry up to the process signal read |
| Fixture | Marks 0–11 | J + S + W, using successive read starts |
| Physics P | Engine physics start through E | Earlier synchronization, queries and fixture setup, J, S and the part of W through physics end |

The [clock proof](RUNTIME_SERVER_BOUNDS.md#clock-and-interval-proof)
bounds physics end E, process start B and their separation in integer
engine microseconds. The process script runs at c before the process
signal and a late process marker at z must precede process end.
For the same physics bounds L and U, process duration Q and unassigned
frame time G, the feasible process start range is

```text
max(L, z − Q) ≤ B ≤ min(c, U + G)
physics start = E − P
start to script = c − B
```

The verifier enumerates all feasible pairs of E and B on each of
the 5,052 measured clocks including C. It checks both endpoints and
their separation. For engine timestamp t, take the common feasible
counter origins O and enclose it by [min(O) + 10t, max(O) + 10t + 9].
Clip to known native read boundaries. Use the earliest and latest E
to partition W into **certainly through E**, **uncertain**, and
**certainly after E**. All 13 consecutive pieces sum exactly to the
fixture duration. Uncertainty is a location range for one boundary.
It has no separate CPU cost. Opposite endpoints of the through and
after ranges sum to W. Never add their maxima or add P to the fixture.

<!-- timeline:clocks -->
| Run | Steps | Origin span in ticks | Physics over | Only physics over | Of which staged | Only fixture over | After ≥250 | Transition ≥250 | To script ≥250 | To signal ≥250 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | 2028 | 9 | 396 | 69 | 53 | 1 | 3 | 0 | 1 | 1 |
| B | 2028 | 9 | 367 | 70 | 56 | 0 | 2 | 1 | 0 | 1 |
<!-- /timeline -->

**Only physics over** counts a P above 3,000 µs while the fixture
was within budget. On 109 of those 139 ticks the fixture prepared a
cleanup subject before mark 0. For example B1553 had 5,097.7–5,147.5 µs
before mark 0 including setup, a 6,058 µs fixture and an 11,140 µs
physics timer. This is not a production spawn cost. A1438 alone crossed
the other way. Its process-side delay pushed a 2,915 µs physics timer
to a 3,397.4 µs fixture with a different starting boundary. The last
four columns count lower bounds of at least 250 µs after E and in
its three parts. They need not sum. Integer engine durations can differ
from continuous time by less than 1 µs.

The [fixture omissions](RUNTIME_SIMULATION_FIXED_COSTS.md#fixture-totals-and-uncertainty)
still apply. Normal world streaming, the real player and live readiness
queries are absent. No catch-up frame was exercised. The final game
comparison must charge all due work on its actual tick.

## Which thread observations are usable

An isolated native observer discovers the 12 pool threads before
measurement and keeps query-only handles to them and the main thread.
One additional thread in the same process reads the main counter,
then the 12 pool counters, in a sweep. Every sweep records the QPC
start, end of the main read, end of the pool reads, which counters
advanced or reversed and the main and pooled cycle deltas. Nominal
spacing is 120 µs during project work, then 24 µs from just before
mark 4. No injected job, worker census or file write inside an
observation. The observer consumes CPU while active.

[Windows cycle counts](https://learn.microsoft.com/en-us/windows/win32/api/realtimeapiset/nf-realtimeapiset-querythreadcycletime)
are evidence of counter changes. A flat trace means **no observed
advance** over the indicated span. Reads can be delayed. No frequency
division, inferred sleep duration, ready state or exclusive job identity
is valid. Main-thread [profiling data](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-readthreadprofilingdata)
provide switch counts and a mask of reasons across a bracket, with
no per-switch timing. A separate local API preflight rejected remote
cleanup of a thread profiling handle. Only the established main-thread
meter uses profiling handles. The new observer only reads cycle counts.
No [system scheduler trace](https://learn.microsoft.com/en-us/windows/win32/etw/configuring-and-starting-a-systemtraceprovider-session)
was available under the current permissions. No elevation, trace session
or permissions change.

### Known work, sleep and join

Three controls submitted a single marked pool task and waited for it.
The worker recorded its lane at entry. The main thread recorded both
sides of submission and join. The submission instant is somewhere
inside the submit call. **Body end to join return** includes worker
return, completion bookkeeping and any caller scheduling delay. Join
and worker body overlap.

<!-- timeline:joins -->
| Trial | Lane | Submit call | Submit to worker | Worker body | Join call | Body end to join return |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 1 | 25 | 11.9–36.9 | 4500.3 | 4542.6 | 30.6 |
| 2 | 8 | 6.8 | 48.2–55 | 4500 | 4686.8 | 138.8 |
| 3 | 4 | 9.1 | 42.9–52 | 4500 | 4675.8 | 133.2 |
<!-- /timeline -->

For each control, trim 100 µs from each end. For the worker use only
the intersection of its body and the caller's join. Count consecutive
pairs of complete interior sweeps. Require at least 15 pairs in two of
three trials per control. Busy needs ≥70% main advances. Sleep and join
need ≤15% main advances and a ≥1,000 µs flat main span. Join also needs
≥60% advances on the known lane. Every trial passed. Busy advanced
532/532 times. Sleep advanced 0/532 times. During join the main thread
advanced 0/517 times and the worker advanced 515/517 times. This checks
sensitivity to those controls, without assigning a cause to similar
patterns elsewhere.

<!-- timeline:known -->
| Trial | Control | Duration | Pairs | Main advanced | Named worker advanced | Longest flat main |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | Busy | 4501.7 | 178 | 178 | 0 | 0 |
| 1 | Sleep | 4109.6 | 160 | 0 | 0 | 3886.8 |
| 1 | Worker and join | 4500.3 | 177 | 0 | 177 | 4279.8 |
| 2 | Busy | 4510 | 177 | 177 | 0 | 0 |
| 2 | Sleep | 4745.8 | 178 | 0 | 0 | 4516 |
| 2 | Worker and join | 4500 | 170 | 0 | 169 | 4279.6 |
| 3 | Busy | 4502.6 | 177 | 177 | 0 | 0 |
| 3 | Sleep | 4909.3 | 194 | 0 | 0 | 4677.5 |
| 3 | Worker and join | 4500 | 170 | 0 | 169 | 4261.5 |
<!-- /timeline -->

### Coverage and interference

A pair counts inside W only when both sweeps fit from the **end** of the
opening stamp to the **start** of the closing stamp. No delta crosses a
reversal. The verifier checks each nested main and pool sum against the
independent enclosing counters on that same step. All 1,890 usable
windows passed. The other 138 armed windows lack an interior pair.
Their high-rate activity is unknown, as it is for all 2,028 off steps.

<!-- timeline:coverage -->
| Run | Armed | Reads | No reads | Capped late | Reversals | Nested windows | Pairs | Main inner | Main outer | Pool inner | Pool outer |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | 1056 | 57173 | 1 | 0 | 0 | 992 | 6815 | 267362926 | 340441527 | 1263636842 | 1359716180 |
| B | 972 | 54428 | 17 | 1 | 0 | 898 | 5858 | 229261604 | 296670827 | 965441185 | 1047291594 |
<!-- /timeline -->

Of 111,601 reads, none reversed. The per-step cap of 2,048 reads was
reached on B70 only after the process marker, with the final read
55,808.9 µs past its closing stamp. C14 and C654 likewise reached
the cap after the step. No capped interval is extended beyond the
last read. All 18 empty observations remain in the workload. A scan
that straddles a boundary cannot support attribution to either side.

<!-- timeline:stages -->
| Run | Sampler | Steps | Over | Whole | Project | Late scene | Window |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A | off | 972 | 145 | 2351 / 3599.5 / 4902.1 / 6270.2 | 1809.3 / 2905.3 / 4197.5 / 5407.9 | 309.7 / 638 / 803.3 / 1494 | 171.2 / 364.3 / 709.6 / 2036 |
| A | on | 1056 | 183 | 2361.1 / 4027.4 / 5837.8 / 8311.3 | 1820.9 / 3178.6 / 4748.5 / 7785.7 | 315.8 / 666.4 / 1385.9 / 2890.3 | 170.2 / 400 / 647.8 / 1811.5 |
| B | off | 1056 | 127 | 2302.8 / 3655.5 / 5221.8 / 18170 | 1780.7 / 2917.3 / 4170.3 / 5486.3 | 305 / 511.5 / 809.6 / 3897.6 | 162.5 / 387.4 / 993.8 / 16175.3 |
| B | on | 972 | 170 | 2376.6 / 3864.7 / 5285.1 / 8384.2 | 1827.8 / 3070.3 / 4387.7 / 7792.5 | 316.2 / 638.3 / 1438.8 / 3485.8 | 164.6 / 399.9 / 710.9 / 2854.8 |
<!-- /timeline -->

Distributions are **p50 / p95 / p99 / maximum**, nearest rank.
Subsets differ in work. Compare positions only with equal state and
operation counts, excluding ordinary service and any cooperative
configuration. On minus off has a median of +32.3 µs across 1,698
pairs, but a range from −4,111.1 to +6,382.4 µs. A and B have different
run order, neighboring samples and scheduling. This comparison checks
interference. It cannot isolate observer cost. No median subtraction,
outlier exclusion or gain claim.

<!-- timeline:comparison -->
| Span | Pairs | On higher | Ties | Only on over | Only off over | Both over | Difference p5 / p50 / p95 | Min | Max |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| full | 1698 | 944 | 2 | 214 | 133 | 46 | -1011.5 / 32.3 / 1458.6 | -4111.1 | 6382.4 |
| project | 1698 | 928 | 2 | 85 | 48 | 7 | -866.4 / 19.3 / 1168.8 | -3902.2 | 6344.2 |
| scene | 1698 | 946 | 0 | 1 | 1 | 0 | -106.7 / 5.4 / 200.6 | -3196.2 | 2345.9 |
| window | 1698 | 902 | 6 | 0 | 0 | 0 | -110 / 1.2 / 125.8 | -1894.2 | 2707.5 |
<!-- /timeline -->

## Read a single step

The next tables use the same tick keys. They include every miss with
one eighth of project cost, every W above 1,500 µs, every certain
after-E span of at least 250 µs and the long, densely sampled flat
intervals. Each run's longest such through-E interval is included.
The sampler column refers only to the high-rate observer.

<!-- timeline:joined -->
| Run | Tick | Position | Sampler | Whole | Project | Scene | Window | Through end | After | Transition |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | 890 | loaded/115 tick | off | 4226 | 2264.2 | 282 | 1679.8 | 1313.7–1673.5 | 6.3–366.1 | 0–1 |
| A | 1149 | bare/85 tick | on | 2642.4 | 1607.6 | 287.7 | 747.1 | 706–739.8 | 7.3–41.1 | 0–2 |
| A | 1438 | cleanup/86 tick | on | 3397.4 | 2003.7 | 355 | 1038.7 | 473.1–526.9 | 511.8–565.6 | 0–4 |
| A | 1442 | cleanup/90 tick | on | 8186.7 | 7044.8 | 356.4 | 785.5 | 109.4–160.2 | 625.3–676.1 | 0–3 |
| A | 1445 | cleanup/93 reject_early | on | 3999.7 | 1861.4 | 326.8 | 1811.5 | 1757.7–1800.5 | 11–53.8 | 0–2 |
| A | 1467 | cleanup/115 tick | off | 3735.6 | 1411.5 | 288.1 | 2036 | 1993.1–2026.9 | 9.1–42.9 | 0–1 |
| A | 1502 | cleanup/150 tick | on | 5621.4 | 3377.6 | 591.2 | 1652.6 | 1575.6–1635.4 | 17.2–77 | 0–3 |
| A | 1569 | cleanup/217 retire | on | 4924.3 | 1870.3 | 2890.3 | 163.7 | 113.2–155 | 8.7–50.5 | 0–2 |
| A | 1633 | cleanup/281 retire | on | 4332.5 | 2077.8 | 1452 | 802.7 | 412.9–459.7 | 343–389.8 | 78–123 |
| B | 162 | fixed/91 gap | off | 5126.9 | 3206.8 | 284.4 | 1635.7 | 74.2–117 | 1518.7–1561.5 | 1481–1522 |
| B | 636 | fixed/565 gap | on | 2669.6 | 1655 | 258.5 | 756.1 | 652.9–726.7 | 29.4–103.2 | 0–1 |
| B | 1308 | bare/244 tick | on | 3621.4 | 1708.4 | 308.4 | 1604.6 | 1550.1–1591.9 | 12.7–54.5 | 0–3 |
| B | 1384 | cleanup/32 tick | on | 5299.1 | 1635.8 | 3485.8 | 177.5 | 113.2–154 | 23.5–64.3 | 0–4 |
| B | 1472 | cleanup/120 tick | on | 5085.4 | 2314.2 | 2664.2 | 107 | 70.6–99.4 | 7.6–36.4 | 0–2 |
| B | 1487 | cleanup/135 tick | off | 5389.3 | 2389 | 2864.9 | 135.4 | 81.3–124.1 | 11.3–54.1 | 0–3 |
| B | 1553 | cleanup/201 retire | off | 6058 | 1976.8 | 3897.6 | 183.6 | 118.1–167.9 | 15.7–65.5 | 0–3 |
| B | 1661 | cleanup/309 discard | on | 5248.6 | 1732.5 | 661.3 | 2854.8 | 2799–2841.8 | 13–55.8 | 0–4 |
| B | 1687 | cleanup/335 tick | off | 3715.5 | 1436.4 | 247 | 2032.1 | 1966.2–2017 | 15.1–65.9 | 0–3 |
| B | 1871 | ordinary/134 fit | off | 6091.3 | 2651.9 | 272.4 | 3167 | 3028.3–3142.1 | 24.9–138.7 | 0–2 |
| B | 1936 | ordinary/199 poll | off | 18170 | 1708.7 | 286 | 16175.3 | 16011.5–16143.3 | 32–163.8 | 0–3 |
| B | 1983 | ordinary/246 poll | on | 3706.3 | 1630.4 | 1575.6 | 500.3 | 124.2–237 | 263.3–376.1 | 0–3 |
<!-- /timeline -->

**Before fixture** runs from engine physics start to mark 0. **Process
start offset** is measured from mark 10. **Transition** above and
**start to script** below use integer engine durations. **Script to
signal** is the QPC range from c to mark 11. The script runs after
process timing begins and before the process signal read.

<!-- timeline:handoff -->
| Run | Tick | Before fixture | Process start offset | Start to script | Script to signal |
| --- | --- | --- | --- | --- | --- |
| A | 890 | 35.3–395.1 | 1314.7–1673.5 | 0–357 | 6.3–8.1 |
| A | 1149 | 32.9–66.7 | 708–739.8 | 0–30 | 7.3–9.1 |
| A | 1438 | 29.4–83.2 | 477.1–530.9 | 227–279 | 280.8–282.6 |
| A | 1442 | 29.6–80.4 | 112.4–163.2 | 610–659 | 12.3–14.1 |
| A | 1445 | 155.3–198.1 | 1759.7–1800.5 | 0–39 | 11–12.8 |
| A | 1467 | 29.5–63.3 | 1994.1–2026.9 | 0–31 | 9.1–10.9 |
| A | 1502 | 42.8–102.6 | 1578.6–1635.4 | 0–55 | 17.2–19 |
| A | 1569 | 3334.4–3376.2 | 115.2–155 | 0–38 | 8.7–10.5 |
| A | 1633 | 3817.5–3864.3 | 535.9–570.7 | 0–33 | 232–233.8 |
| B | 162 | 24.8–67.6 | 1596.2–1627 | 0–29 | 8.7–10.5 |
| B | 636 | 31.8–105.6 | 653.9–726.7 | 0–71 | 29.4–31.2 |
| B | 1308 | 43.3–85.1 | 1553.1–1591.9 | 0–37 | 12.7–14.5 |
| B | 1384 | 43.4–84.2 | 117.2–154 | 0–35 | 23.5–25.3 |
| B | 1472 | 962.2–991 | 72.6–99.4 | 0–25 | 7.6–9.4 |
| B | 1487 | 50–92.8 | 84.3–124.1 | 0–38 | 11.3–13.1 |
| B | 1553 | 5097.7–5147.5 | 121.1–167.9 | 0–45 | 15.7–17.5 |
| B | 1661 | 3106.4–3149.2 | 2803–2841.8 | 0–37 | 13–14.8 |
| B | 1687 | 23.6–74.4 | 1969.2–2017 | 0–46 | 15.1–16.9 |
| B | 1871 | 41.6–155.4 | 3030.3–3142.1 | 0–110 | 24.9–26.7 |
| B | 1936 | 44–175.8 | 16014.5–16143.3 | 0–127 | 32–33.8 |
| B | 1983 | 34–146.8 | 127.2–237 | 0–108 | 263.3–265.1 |
<!-- /timeline -->

* B162 places at least 1,518.7 µs after E. The transition accounts for
  1,481–1,522 µs. The script-to-signal span is at most 10.5 µs.
* A1442 places at least 625.3 µs after E but the transition is at most
  3 µs on the engine clock. At least 610 µs on that clock elapsed in
  process before script entry. A1438 and B1983 show another location,
  with at least 280.8 and 263.3 µs from script entry to the signal read.
* B1871 and B1936 each already exceed 3 ms between mark 10 and the
  **earliest** feasible E. High-rate sampling was off for both. The
  remaining always-on meters and debug build still matter.

### Engine execution and synchronization

**Physics** is P. The five timed 2D step phases, delivered at the
following flush, sum to zero at this resolution on both runs. The
current 2D query flush precedes mark 0. Neither observation proves
zero 2D overhead. **Jobs** gives the largest named aggregate and
sum across names in the measured step. Switches, reason mask and
main cycles refer to the enclosing main observations. Pool cycles
include all activity in the wider pool scans. **Extra span** is how
much wider the outer bracket is than W. **Pairs** are high-rate
interior observations.

<!-- timeline:counters -->
| Run | Tick | Physics | 2D phases | 2D flush | Jobs max / sum | Switches | Mask | Main cycles | Pool cycles | Extra span | Pairs |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | 890 | 4255 | 0 | 1 | 61 / 98 | 2 | 0x180000000 | 222228 | 1285766 | 17.1 | 0 |
| A | 1149 | 2668 | 0 | 1 | 1 / 4 | 1 | 0x2000000000 | 317558 | 514639 | 17.9 | 29 |
| A | 1438 | 2915 | 0 | 1 | 54 / 76 | 1 | 0x40 | 2922390 | 1100091 | 301.8 | 11 |
| A | 1442 | 7591 | 0 | 1 | 10 / 33 | 3 | 0x2040000040 | 330623 | 1236877 | 19.7 | 7 |
| A | 1445 | 4144 | 0 | 1 | 102 / 209 | 1 | 0x40 | 153581 | 1963234 | 18.1 | 67 |
| A | 1467 | 3756 | 0 | 1 | 1854 / 1939 | 3 | 0x40000040 | 239482 | 1402854 | 16.8 | 0 |
| A | 1502 | 5647 | 0 | 1 | 1 / 1 | 1 | 0x2000000000 | 1281890 | 769486 | 23.5 | 21 |
| A | 1569 | 8250 | 0 | 2 | 14 / 40 | 1 | 0x40 | 375210 | 1486719 | 171.2 | 5 |
| A | 1633 | 7807 | 0 | 1 | 37 / 130 | 0 | 0x0 | 1998908 | 1144947 | 418.5 | 10 |
| B | 162 | 3633 | 0 | 1 | 9 / 25 | 1 | 0x40 | 249101 | 873594 | 15.9 | 0 |
| B | 636 | 2672 | 0 | 1 | 65 / 157 | 2 | 0x80000040 | 191107 | 1389032 | 15.1 | 31 |
| B | 1308 | 3652 | 0 | 2 | 14 / 17 | 1 | 0x80000000 | 262254 | 650002 | 34.3 | 22 |
| B | 1384 | 5319 | 0 | 1 | 22 / 63 | 5 | 0xc0000040 | 274635 | 696282 | 24.1 | 6 |
| B | 1472 | 6040 | 0 | 1 | 6 / 18 | 0 | 0x0 | 264406 | 536570 | 14 | 3 |
| B | 1487 | 5428 | 0 | 1 | 39 / 67 | 2 | 0x80000000 | 321699 | 1050256 | 18.8 | 0 |
| B | 1553 | 11140 | 0 | 1 | 28 / 103 | 4 | 0x80000040 | 242282 | 1058393 | 33.3 | 0 |
| B | 1661 | 8342 | 0 | 2 | 37 / 40 | 1 | 0x2000000000 | 275382 | 319323 | 17.9 | 35 |
| B | 1687 | 3724 | 0 | 1 | 4 / 6 | 1 | 0x80000000 | 361166 | 1156077 | 98 | 0 |
| B | 1871 | 6108 | 0 | 2 | 181 / 359 | 1 | 0x80000000 | 299226 | 1877039 | 28.9 | 0 |
| B | 1936 | 18182 | 0 | 2 | 8 / 24 | 2 | 0x2080000000 | 919722 | 271732940 | 26.6 | 0 |
| B | 1983 | 3477 | 0 | 1 | 24 / 65 | 2 | 0x40000040 | 309519 | 1199027 | 36.9 | 12 |
<!-- /timeline -->

<!-- timeline:history -->
| Run | Peak tick | Previous cycles | Pool peak | Following cycles | Next largest | Jobs sum | Max name | Awake | Bones | Pool CPU ms |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | 687 | 1670124 | 5125356 | 1723119 | 3972442 | 553 | 163 | 14 | 81 | 0.000 |
| B | 1936 | 2004214 | 271732940 | 2717784 | 4335183 | 24 | 8 | 14 | 81 | 109.375 |
<!-- /timeline -->

On **B1936**, the largest pool delta is 53 times the next largest
across both observations. The wider pool bracket exceeds W by
26.6 µs. The separately read pool CPU total is coarse and summed
across threads, in 15.625 ms increments here. Its 109.375 ms cannot
be placed wholly within W or added to elapsed time. The 24 µs of
named timers do not account for that pool activity. The high-rate
observer was off, so there is no subinterval or lane assignment.
By contrast **A1467** has 1,854 µs under a single name within a
2,036 µs window. A name can combine invocations and overlaps other
work. Neither case permits subtraction to derive a wait duration.

The [four earlier controls](RUNTIME_SIMULATION_FIXED_COSTS.md) and
[two prior clock observations](RUNTIME_SERVER_BOUNDS.md) contain
the same enclosing counters. Among 16,224 measured windows from the
eight observations, B1936 is the largest pool delta. The next largest
is 17,767,951 cycles on D2 tick 1895, where W was just 1,167.1 µs.
In six observations the busiest pool bracket and longest W even occur
on different ticks. **At W** refers to the longest W. **At peak** refers
to the largest pool delta. Main and pool columns are cycles. Instruments
differ across families. Preserve earlier evidence without pooling their
timings into a gameplay forecast.

<!-- timeline:prior -->
| Run | Longest tick | Longest W | Pool at W | Main at W | Jobs at W | Peak tick | Peak pool | W at peak | Extra at peak |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| D1 | 1807 | 1537.4 | 4657633 | 542245 | off | 124 | 13287887 | 780.1 | 19.8 |
| D2 | 1102 | 4128.4 | 3276257 | 313090 | off | 1895 | 17767951 | 1167.1 | 24.6 |
| P1 | 1819 | 2294.6 | 2490272 | 1173401 | 804 | 1798 | 5868803 | 1501.8 | 16.4 |
| P2 | 265 | 13547.5 | 11072657 | 1741597 | 4457 | 265 | 11072657 | 13547.5 | 37.5 |
| T1 | 828 | 1884.1 | 1710741 | 307275 | 1922 | 998 | 4543399 | 724.8 | 21.5 |
| T2 | 287 | 1626.8 | 2448780 | 663467 | 237 | 1749 | 7784248 | 1069.4 | 69.4 |
| A | 1467 | 2036 | 1402854 | 239482 | 1939 | 687 | 5125356 | 1238 | 25.6 |
| B | 1936 | 16175.3 | 271732940 | 919722 | 24 | 1936 | 271732940 | 16175.3 | 26.6 |
<!-- /timeline -->

The matching engine source explains why these counters cannot identify
the dependency that held up a particular step.

* The [server](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/jolt_physics_server_3d.cpp#L1509-L1519)
  wraps the [space update](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_space_3d.cpp#L173-L199)
  in job system hooks. [PhysicsSystem](https://github.com/godotengine/godot/blob/4.7.2-stable/thirdparty/jolt_physics/Jolt/Physics/PhysicsSystem.cpp#L558)
  waits on a [barrier](https://github.com/godotengine/godot/blob/4.7.2-stable/thirdparty/jolt_physics/Jolt/Core/JobSystemWithBarrier.cpp#L97-L145).
  The caller can execute eligible work directly or wait on a semaphore.
  A direct execution bypasses the Godot worker timer. A second
  [execution attempt](https://github.com/godotengine/godot/blob/4.7.2-stable/thirdparty/jolt_physics/Jolt/Core/JobSystem.h#L213-L239)
  can return without running the body.
* The [pool wrapper](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.cpp#L38-L55)
  stops its debug timer before aggregating by name and releasing
  the job. The [aggregation lock](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.h#L69-L74)
  can [spin](https://github.com/godotengine/godot/blob/4.7.2-stable/core/os/spin_lock.h#L88-L109).
  Contention outside the named timer is a testable explanation for
  high cycles and low reported job time. No recorded stack, lock
  ownership or job ID confirms it. These debug hooks also limit what
  can be inferred about an exported release.
* Pool [submission](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.cpp#L92-L99),
  [post-step reclamation](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.cpp#L140-L161)
  and a queued job's [destructor](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.cpp#L66-L69)
  have different boundaries. The [completion call](https://github.com/godotengine/godot/blob/4.7.2-stable/core/object/worker_thread_pool.cpp#L366-L418)
  can return immediately or wait. The control demonstrates a known
  join, without identifying an equivalent wait on A or B.

### Where counters stopped advancing

Use pairs entirely within a named wall interval. **Flat main** runs
from the end of the first main read to the start of the final read with
the same count. **Dense** additionally requires each sweep to fit one
nominal period and start spacing to stay within two. **Dense all**
uses the end of the entire first sweep and requires no advance on any
of the 13 lanes. Counts require at least 250 µs. A missing pair is
unknown. Through and after exclude the uncertain band around E.

<!-- timeline:activity -->
| Run | Span | Scheduled | With pair | Flat main | Dense main | Dense all | Max main | Max dense main | Max dense all |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | project | 1056 | 1023 | 29 | 19 | 19 | 4557.1 | 839.4 | 837.8 |
| A | scene | 1056 | 1011 | 7 | 0 | 0 | 958.7 | 71.3 | 69.7 |
| A | through | 1056 | 851 | 5 | 2 | 2 | 1723.3 | 1463.8 | 1438.2 |
| A | after | 1056 | 6 | 0 | 0 | 0 | 0 | 0 | 0 |
| B | project | 972 | 935 | 50 | 45 | 44 | 5026 | 1283.1 | 1281.3 |
| B | scene | 972 | 916 | 15 | 0 | 0 | 2054.6 | 158.7 | 156.6 |
| B | through | 972 | 724 | 7 | 1 | 1 | 2696.4 | 575.4 | 430.2 |
| B | after | 972 | 3 | 0 | 0 | 0 | 203.3 | 94.9 | 93.3 |
<!-- /timeline -->

The next rows cover every through-E dense main interval ≥250 µs
or unfiltered main interval ≥1,000 µs. Reads, maximum spacing and
worker changes refer to that longest unfiltered main interval. Count
worker changes strictly inside it, excluding the last sweep. Dense
maxima are computed separately. Offsets are relative to mark 10.

<!-- timeline:flat -->
| Run | Tick | Block | Through lower | Flat main | Reads | Max spacing | Workers advancing | Cycles | Dense main | Dense all | Dense all offsets |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | 1149 | bare | 706 | 599.9 | 26 | 24.1 | 5 | 101649 | 599.9 | 550.3 | 120.4–670.7 |
| A | 1445 | cleanup | 1757.7 | 1723.3 | 65 | 120.5 | 12 | 1387285 | 1463.8 | 1438.2 | 316.4–1754.6 |
| A | 1502 | cleanup | 1575.6 | 1069 | 12 | 453.1 | 1 | 142 | 47.8 | 21.7 | 919.9–941.6 |
| B | 636 | fixed | 652.9 | 575.4 | 25 | 24 | 12 | 1198574 | 575.4 | 430.2 | 197.6–627.8 |
| B | 1308 | bare | 1550.1 | 1033.9 | 13 | 147 | 9 | 392155 | 23.1 | 20.7 | 1511.1–1531.8 |
| B | 1661 | cleanup | 2799 | 2696.4 | 31 | 428 | 6 | 79785 | 71.9 | 69.3 | 2351.4–2420.7 |
<!-- /timeline -->

**A1445** had one switch in W. During the 1,723.3 µs raw main
plateau, all 12 workers advanced somewhere, totaling 1,387,285 cycles
on interior reads. Within that span, from W + 316.4 to W + 1,754.6,
61 readings observed no change on any lane. The entire interval fits
before the earliest E at W + 1,757.7. A1149 and B636 show shorter
versions of the same pattern with different workloads. **B1661** is
a warning against interpolation. Its raw main plateau is 2,696.4 µs,
but the worst spacing is 428 µs. Only 71.9 µs survives the dense
main rule. None of these spans is a measured semaphore wait.

## Scene completion

Two sentinel nodes bracket the queued deletion work. A separate
witness records the lifetime call returning, the subject's
`tree_exiting` and `tree_exited` signals and a cleared weak reference
at the second sentinel. The instrument observes identity disappearance
by that check. It cannot measure the exact moment memory was released.

<!-- timeline:removal -->
| Run | Action | Steps | Exit and gone | Deletion p50 / p95 / max | Tick | To exit | Signals | After exit | Main cycles | Switches |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | hold | 24 | 0 | 9.2 / 13.6 / 15.1 | 1561 | – | – | – | 37178 | 0 |
| A | reject_early | 24 | 24 | 29 / 38.7 / 43.5 | 1493 | 23.4 | 3.8 | 16.3 | 105768 | 0 |
| A | discard | 48 | 48 | 369.7 / 513 / 1809.6 | 1482 | 93.8 | 4.6 | 1711.2 | 4494921 | 0 |
| A | retire | 24 | 24 | 348.7 / 585.1 / 909.4 | 1585 | 86.7 | 8.8 | 813.9 | 2268165 | 0 |
| B | hold | 24 | 0 | 8.1 / 10.1 / 10.1 | 1401 | – | – | – | 24510 | 0 |
| B | reject_early | 24 | 24 | 24.8 / 31.8 / 37 | 1413 | 17.9 | 4.5 | 14.6 | 90983 | 0 |
| B | discard | 48 | 48 | 354.6 / 445.1 / 602 | 1533 | 88.5 | 5.2 | 508.3 | 1261659 | 6 |
| B | retire | 24 | 24 | 326.3 / 535.3 / 3508.5 | 1553 | 75.4 | 6.9 | 3426.2 | 7936037 | 3 |
<!-- /timeline -->

All 192 non-held cases across both runs reached both signals and
the cleared reference. Hold controls produced no release witness.
For each action the last five columns describe its largest deletion
span. On B1553, from fixture entry, the retirement request had returned
by +26.7 µs. The sentinels began at +2,286.4 and +5,794.9 µs. Exit
signals arrived at +2,361.8 and +2,368.7 µs. The reference was cleared
by +5,828 µs. The last 3,426.2 µs between exit and the second sentinel
can include teardown, other queued work, instrumentation and scheduling.
The 7,936,037 main cycles belong to the whole deletion span.

B1384 had no disposal. Its 3,231.7 µs before the deferred marker
included 365,262 main cycles and one switch. B1487 had a 2,621.2 µs
deferred span with zero recorded switches. A1569 instead spent
2,305.6 µs before the first deletion sentinel with 5,415,049 cycles.
These intervals are independent reasons to retain the scene deadline.

## What still has to fit

Count only costs **strictly greater** than 3,000 µs, comparing integer
QPC ticks before rounding. **Free window** keeps J + S. **Free project**
keeps S + W. **Through lower alone** uses the part of W that certainly
precedes E. **Eighth** assumes J/8 + S + W. **Eighth through lower**
even drops everything from the earliest E onward. **Eighth and seventh**
assumes J/8 + (S + W)/7. No factor here is an observed saving.

<!-- timeline:debt -->
| Run | Steps | Over | Free window | Free project | Scene alone | Through lower alone | Eighth | Eighth through lower | Eighth and seventh | Worst eighth tick | Margin |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | 2028 | 328 | 219 | 1 | 0 | 0 | 1 | 1 | 0 | 1569 | -287.7875 |
| B | 2028 | 297 | 192 | 6 | 2 | 2 | 7 | 7 | 0 | 1936 | -13674.8875 |
<!-- /timeline -->

All eight misses at one eighth of J remain even if the uncertain band
and all of handoff are free. **Room** is the remaining allowance for W
after S and J/8. **Margin** is that room less actual W. Negative room
means the tick misses even with free W.

<!-- timeline:misses -->
| Run | Tick | Position | Largest scene slice | Slice | Main cycles | Switches | Room | Window | Margin |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A | 1569 | cleanup/217 retire | before_delete | 2305.6 | 5415049 | 1 | -124.0875 | 163.7 | -287.7875 |
| B | 1384 | cleanup/32 tick | defer | 3231.7 | 365262 | 1 | -690.2750 | 177.5 | -867.7750 |
| B | 1472 | cleanup/120 tick | before_delete | 2526.8 | 414332 | 0 | 46.5250 | 107 | -60.4750 |
| B | 1487 | cleanup/135 tick | defer | 2621.2 | 357597 | 0 | -163.5250 | 135.4 | -298.9250 |
| B | 1553 | cleanup/201 retire | delete | 3508.5 | 7936037 | 3 | -1144.7000 | 183.6 | -1328.3000 |
| B | 1661 | cleanup/309 discard | delete | 332.7 | 822031 | 0 | 2122.1375 | 2854.8 | -732.6625 |
| B | 1871 | ordinary/134 fit | before_delete | 144.9 | 361792 | 0 | 2396.1125 | 3167 | -770.8875 |
| B | 1936 | ordinary/199 poll | before_delete | 152.4 | 380522 | 0 | 2500.4125 | 16175.3 | -13674.8875 |
<!-- /timeline -->

B1487 has S + W = 2,864.9 + 135.4 = **3,000.3 µs**. B1472 fits
with free J but misses by 60.475 µs with J/8. The much stronger
hypothesis that divides the entire remaining tail by seven happens to
fit this fixture. It still [fails five lighter walking steps](RUNTIME_SIMULATION_DESIGN.md#one-conditional-budget-and-its-failure-points)
with the other assumptions in the design. Neither the fixture nor the
walk establishes an achievable bound.

## Return condition

Keep the original [three overruns](RUNTIME_SIMULATION_DESIGN.md#return-to-the-three-original-overruns)
open. Settlement 1990 needs identity-level evidence from activation
through first contacts. Settlement 2360 needs the actual server
dependency and handoff. Apartments 3010 needs a distinction between
pending cancellation, early scene work and real retirement. The
additional scene misses at 2170 and 2530 remain. The new observations
establish possible locations, without retroactively assigning causes.

**Do not spend attempt two on another actor-only change, job-count
tuning or a handoff shortcut.** The next discriminating evidence would
require separately authorized engine instrumentation on a matching
revision and verified scheduler coverage. On the same clock, record
each server's entry and return, job enqueue and claimant, barrier work,
body end, aggregation lock wait and hold, completion and join, queued
scene work and process signal. Match thread run, ready and blocked
events, identities, due ticks and observer overhead. Stop if those
events cannot be joined. Repeating the current captures cannot supply
the missing ownership or scheduling evidence.

Require the [existing whole-step gate](RUNTIME_SIMULATION_DESIGN.md#what-would-justify-the-last-attempt),
including stable rendered clocks, identical ordered results, verified
costs for all due work including catch-up and a concrete correction
covering the complete 3 ms step. This diagnostic authorizes no change
to the engine, power plan or normal gameplay. No further run scheduled.

### Subsequent ownership check

The [private engine calibration](RUNTIME_ENGINE_JOB_CLOCK.md)
observed submission, main and worker claims, signals and joins with
thread state samples. Two worker controls failed. Outcomes differed
from Steam. It identifies mechanisms in that calibration only. The
older B1936 cause remains unresolved. [Keep the comparison reserved](RUNTIME_ENGINE_JOB_CLOCK.md#return-condition).

## Reproduction

From `TerraForest`, the [offline verifier](../tools/analyze_simulation_timeline.py)
reads ready and archived payloads in place. The [synthetic tests](../tools/test_analyze_simulation_timeline.py)
require no receipts. They include 500 generated absolute timelines,
contradictory clocks, sparse reads, strict counter nesting, release
witnesses, malformed buffers and fractional deadline cases.

```powershell
py -3 -B tools/analyze_simulation_timeline.py check
py -3 -B tools/analyze_simulation_timeline.py report
py -3 -B tools/analyze_simulation_timeline.py inspect C --tick -1 --reads
py -3 -B tools/analyze_simulation_timeline.py inspect A --tick 1445 --reads
py -3 -B tools/analyze_simulation_timeline.py inspect B --tick 162
py -3 -B tools/analyze_simulation_timeline.py inspect B --tick 1553
py -3 -B tools/analyze_simulation_timeline.py inspect B --tick 1936
py -3 -B tools/test_analyze_simulation_timeline.py
```

Inspector offsets are **100 ns ticks** from fixture entry, or from the
busy marker for negative control ticks. Engine durations with a
`_us` suffix remain microseconds. Phase counters are main cycles and
switches. Disposal offsets are lifetime return, exiting, exited and
the weak-reference check. Scan masks use bit 0 for main and bits 1–12
for the observed workers. The last two scan values are main and pooled
cycle changes since the prior sweep. The first is a baseline.
Calibration intervals intentionally show overlapping work and join.

The following **historical** collection commands consumed the bounded
diagnostic. They require the [local fixed fixture](RUNTIME_SIMULATION_FIXED_COSTS.md#reproduction-and-limits),
its existing meter, the uncommitted switches in
`tests/fixed_simulation_cost.gd` and `tools/run_fixed_simulation.py`,
plus `addons/tf_runtime/engine/fixed_timeline.hpp` and the builder below.
The isolated build key was
`db79202253a738431ed95f6b7c7dd65f375e641e5f62b47eeb878f09b02d257b`.
All runtime diagnostics stay local and disabled by default.
[Retention](DEVELOPMENT_RETENTION.md#fixed-simulation-costs-2026-12-16)
left C and earlier controls archived, A and B ready.

```powershell
py -3 -B tools/build_fixed_timeline.py
py -3 -B tools/run_fixed_simulation.py calibrate --server-brackets --worker-timeline
py -3 -B tools/run_fixed_simulation.py observe --server-brackets --worker-timeline
```

Original AI-assisted 0BSD tools and tests, CC0-1.0 report using
retained TerraForest data. Engine and platform links are references.
No copied upstream implementation, new dependency, asset, installed
binary or license exception. No world, save or presentation changes.
