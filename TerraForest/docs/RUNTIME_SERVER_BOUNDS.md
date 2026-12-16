<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Where the physics window ends

16 December 2026 · [Milestones](RUNTIME_MILESTONES.md#m2-simulation) · [Step design](RUNTIME_SIMULATION_DESIGN.md) · [Verify the evidence](#reproduction)

## Decision

**Keep attempt two in reserve.** We can now bound how much of each
new window elapsed before and after the engine finished physics. We
cannot predict a safe maximum for the next run. At 353 of 1,697
matched positions, the two runs' intervals through physics end do
not even overlap. The original 3,014 µs settlement window and the
4,128.4 and 13,547.5 µs fixture windows remain in the evidence.

Three results change what a correction must cover.

* **Inside physics.** With 13 actors and no restored rigs, at least
  1,397.8 µs elapsed from the opening marker through physics end.
  The sum of named jobs was 14 µs. A faster handoff alone cannot
  remove that interval.
* **After physics.** In another step, 634.5–750.2 µs elapsed after
  physics end. The engine's transition to process alone accounted
  for 528–642 µs on its integer clock. Charging every delay to
  collision work would misdirect the redesign.
* **Elsewhere in the step.** Even erasing the entire window leaves
  887 and 711 misses. The [budget check](#what-still-has-to-fit)
  identifies the remaining limiting steps with the design's
  hypothetical eightfold reduction in project work.

This ends the authorized diagnostic. M2 stays at **1/2**, M3–M5 stay
blocked, neither route qualifies. All costs below are elapsed
microseconds unless labeled otherwise. No FPS inference, runtime
change, performance credit or change to the power policy.

A [subsequent timeline](RUNTIME_SIMULATION_TIMELINE.md) adds worker
counter samples, process entry bounds and identity-level exit markers.
It leaves the historical measurements and stopping rule below intact.

## What the saved data can establish

The [two surveys](RUNTIME_SIMULATION_ATTRIBUTION.md) and
[four fixed controls](RUNTIME_SIMULATION_FIXED_COSTS.md#every-server-interval-over-2-ms)
already give the enclosing duration, game-thread counters and, when
enabled, engine job timers. They do not carry the internal clock
markers used below. Retain all three original overruns and every
previous fixed window above 2 ms. D denotes direct measurement,
P includes the server profiler. Offsets in each block start at zero.

<!-- bounds:saved -->
| Source | Tick | Next signal or position | Window | Jobs max / sum | Switches | Mask | CPU | Main cycles |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Settlement | 1990 | process | 2646 | 3197 / 4248 | 18 | 0x40000041 | 2 to 5 | 1058555 |
| Settlement | 2360 | process | 3014 | 211 / 448 | 4 | 0x2040000040 | 0 to 4 | 2307649 |
| Apartments | 3010 | process | 169 | 17 / 38 | 3 | 0x2040000040 | 6 to 2 | 424813 |
| D2 | 1102 | bare/38 | 4128.4 | off | 4 | 0x40 | 1 to 8 | 313090 |
| P1 | 1808 | ordinary/71 | 2105.9 | 200 / 388 | 7 | 0x40000040 | 0 to 1 | 759313 |
| P1 | 1819 | ordinary/82 | 2294.6 | 297 / 804 | 2 | 0x80000040 | 5 to 3 | 1173401 |
| P2 | 94 | fixed/23 | 2992.6 | 14 / 23 | 2 | 0xc0000000 | 0 to 6 | 552991 |
| P2 | 206 | fixed/135 | 2262.2 | 3 / 8 | 5 | 0x20c0000000 | 6 to 0 | 395630 |
| P2 | 265 | fixed/194 | 13547.5 | 3857 / 4457 | 19 | 0x180000000 | 1 to 0 | 1741597 |
<!-- /bounds -->

[Windows thread profiling](https://learn.microsoft.com/en-us/windows/win32/api/winnt/ns-winnt-performance_data)
reports cumulative switches and a set of reasons since the preceding
read. The [reason numbers](https://learn.microsoft.com/en-us/dotnet/api/microsoft.windows.eventtracing.cpu.kernelwaitreason?view=trace-processor-dotnet-1.0)
identify bits 6, 30 and 37 in the 2360 mask as UserRequest,
WrQuantumEnd and WrAlertByThreadId. The direct bare spike shows only
bit 6. The 13,547.5 µs spike shows bits 31 and 32, WrDispatchInt
and WrPreempted. The set gives no sequence, wait duration, dependency
or worker identity. CPU columns show logical processors at the reads.
The reads sit inside the markers, so the dispatch and elapsed samples
have slightly different endpoints. Keep [thread cycles](https://learn.microsoft.com/en-us/windows/win32/api/realtimeapiset/nf-realtimeapiset-querythreadcycletime)
in their original units.

<!-- bounds:dispatch -->
| Source | Steps | No switch | Range | Switched | Range | 2360 mask | Range | Over 2 ms |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Settlement | 1807 | 262 | 117–440 | 1545 | 119–3014 | 139 | 164–3014 | 2 |
| Apartments | 1806 | 280 | 81–908 | 1526 | 94–974 | 169 | 139–910 | 0 |
| D1 | 2028 | 415 | 4.1–776.8 | 1613 | 76.9–1537.4 | 120 | 136.5–601.8 | 0 |
| D2 | 2028 | 301 | 4.2–716.1 | 1727 | 51.6–4128.4 | 121 | 129–827.9 | 1 |
| P1 | 2028 | 313 | 4.6–788.3 | 1715 | 29.7–2294.6 | 124 | 135.7–1105.1 | 2 |
| P2 | 2028 | 414 | 4.6–1705.8 | 1614 | 92.3–13547.5 | 108 | 122.8–1526.9 | 3 |
| T1 | 2028 | 270 | 6.4–567.9 | 1758 | 111–1884.1 | 115 | 131.1–854 | 0 |
| T2 | 2028 | 270 | 6.4–1065.7 | 1758 | 103.7–1626.8 | 130 | 129.1–1626.8 | 0 |
<!-- /bounds -->

The same 2360 mask occurs on apartment tick 3010 at 169 µs. Within
the settlement survey alone it spans 164–3,014 µs. All eight windows
over 2 ms across these rows had a switch, as did many short ones.
P2 also reached 1,705.8 µs without one. A switch cannot establish
the cause or cost of a stall. No sample was dropped for a switch,
processor change, high cost or lack of named work.

## Controlled observations

Used the same Steam Godot 4.7.2 binary, save and section, actor and
native inputs, isolated meter and 12 sampled worker threads as the
fixed controls. Same Legion Quiet Mode on AC. The protected headless
runner verified private desktops, exclusive slots and unchanged inputs
across one calibration and two observations. No additional walk,
build, candidate, repeat or replacement. Headless measurements do
not clear the outstanding rendered clock limits.

The new inventory digest is
`9f00a5a65cb5503a0c2b16765405aee41bef8fe32e2f38b8fa0d4ddf3c857b6e`.
Only the fixture, its launcher and the protected runner differ in the
384 measured input paths from D1. Compare observed work and limits
without claiming a speed change between instruments.

* [Calibration](../reports/checks/20261216T084317455998Z/run.json)
  used 996 measured ticks, with four separate delays in the empty
  block. It is excluded from all workload results.
* [T1](../reports/checks/20261216T084442949813Z/run.json)
  and [T2](../reports/checks/20261216T084516580484Z/run.json)
  each measured 2,028 steps. One physics tick per process frame at
  fixed 60 Hz simulation time. Profiler rows cover ticks 7–2037,
  including two setup ticks without measured windows and the final
  flush. No inserted delay on either run.

<!-- bounds:work -->
| Run | Steps | Frames | Origin span in ticks | Body calls | Slides | Live blocks | Ordinary rig differences | Prefix | 2D phases |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| T1 | 2028 | 2031 | 9 | 24144 | 37099 | 64 | 10 | 192 | 0 |
| T2 | 2028 | 2031 | 8 | 24144 | 37099 | 64 | 10 | 192 | 0 |
<!-- /bounds -->

All 64 live actor block hashes and work counters match D1 in each
run. The first 192 live steps also match across the loaded and bare
blocks within each run. Both publication schedules finish all six
saved records with matching collision geometry. All 54 fixed rig
blocks match D1. All ten ordinary rig blocks differ from D1 on each
run as timing affects ordinary service. Keep ordinary steps in totals
and exclude them from paired timing claims.

## Bounding a recorded window

### Which measurements belong together

The [main loop](https://github.com/godotengine/godot/blob/4.7.2-stable/main/main.cpp#L4570-L4637)
starts the frame and physics clocks before synchronization and query
flush. A [deferred marker](https://github.com/godotengine/godot/blob/4.7.2-stable/main/main.cpp#L4650-L4691)
after the scene's final physics timer runs before the 3D and 2D
server calls. The physics clock ends at **E**, after both calls,
the remaining message flush and iteration end. Input handling can
intervene before process begins. The [process and frame clocks](https://github.com/godotengine/godot/blob/4.7.2-stable/main/main.cpp#L4689-L4738)
end after process work. The physics duration is a maximum over the
frame. The single-step check is essential. There is no valid transfer
of this arithmetic to an unsplit catch-up frame.

The [debugger](https://github.com/godotengine/godot/blob/4.7.2-stable/core/debugger/engine_debugger.cpp#L97-L108)
and [server profiler](https://github.com/godotengine/godot/blob/4.7.2-stable/servers/debugger/servers_debugger.cpp#L322-L327)
give frame **F**, process **Q** and physics **P** for the current
frame in [that order](https://github.com/godotengine/godot/blob/4.7.2-stable/servers/debugger/servers_debugger.cpp#L84-L85).
The local receiver checked the fixed step and accepted only clock
fields resolving to integer microseconds. The current [2D query flush](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/godot_physics_2d/godot_physics_server_2d.cpp#L1215-L1257)
**D** precedes the physics callback. The five [serial 2D step timers](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/godot_physics_2d/godot_step_2d.cpp#L132-L269)
**V** and [3D job records](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/jolt_physics_server_3d.cpp#L1509-L1545)
for tick t arrive at the flush on t + 1. Check both the tick and
the process frame. Zero reported 2D phase totals leave setup, sync
and other unmarked work possible. The 627 µs 2D flush on T1 tick
973 occurred **before** the measured callback. Do not add it to
that tick's 223.9 µs closing window.

[Jolt times job executions](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.cpp#L38-L54)
and [groups their measurements by name](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.cpp#L159-L180).
They can overlap. A group can include several invocations. Summing
groups can exceed the window and cannot reconstruct a critical path.
Worker cycles cover the enclosing pool scans and any other work on
those threads. No conversion of either counter to exclusive server
time enters the bounds.

### Clock and interval proof

[SceneTree](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/main/scene_tree.cpp#L596-L674)
calls the main-loop script before each corresponding signal.
[Time](https://github.com/godotengine/godot/blob/4.7.2-stable/core/os/time.cpp#L359-L360) uses the engine OS clock.
On [Windows](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/windows/os_windows.cpp#L913-L937)
this clock takes the integer microseconds since its counter origin.
The native meter stores both ends of each read of the performance
counter (QPC). All three captures used 10,000,000 ticks per second.

| Marker | Position on one timeline |
| --- | --- |
| a | Main-loop physics entry, after sync and query flush |
| b0 and b1 | Enclose the opening native read before server work |
| E | End of engine physics timing, inferred |
| B | Start of engine process timing, inferred |
| c | Main-loop process entry before the process signal |
| h0 and h1 | Enclose the closing native read at the process signal |
| z | Late process callback, before the end of process timing |

The opening and closing QPC starts are **q0** and **q2**. The first
read ends at **q1**. The complete window **W** is q2 − q0 in counter
ticks. Opening instrumentation stays charged. The interval through
E includes the rest of that callback, server execution and waits,
any remaining deferred work and iteration end. The interval after E
includes the transition, process entry and travel to the closing read.
This is a partition of the enclosing window. No single-server timer or
exact worker wait follows from it.

In integer engine microseconds the frame must begin no earlier than
z − F. Physics must start by a − D. Process must start by c and
finish at or after z. Hence the following conservative inequalities.

```text
G = F − P − Q
L = max(b1 + V, z − F + P)
U = min(c, a + P − D)
L ≤ E ≤ U
max(0, z − Q − U) ≤ B − E ≤ min(G, c − L)
```

G also includes time before physics and after process. It is an upper
limit on the transition. A duration from two floored engine timestamps
can differ from continuous time by less than one microsecond.

For a native read spanning x through y inside engine readings i through
j, the common origin O must obey y − 10j − 9 ≤ O ≤ x − 10i.
Intersect both reads on **every step in that process**. Require a
nonempty intersection [Omin, Omax]. Keep the full rounding allowance
when moving E back to counter ticks.

```text
lo = max(q1, Omin + 10L) − q0
hi = min(q2, Omax + 10U + 9) − q0
Through physics end = [lo, hi]
After physics end   = [W − hi, W − lo]
```

The two upper endpoints cannot be added. If one side is at its upper
limit, the other is at its lower limit. The reader keeps integer counter
ticks until display and rejects crossed frames, impossible clocks and
missing flushes.

As an independent check, enumerate every integer E from b1 to c
and all transition durations consistent with the frame, the measured
process length and z. Reject the result unless the search reproduces
both extremes of E and of the transition on **every** step. The
1,173,386 candidate end times yield 1,909,200 feasible pairs across
the three captures. Each pair represents one possible clock
assignment to an existing observation.

<!-- bounds:search -->
| Capture | Steps checked | Candidate end times | Feasible end and transition pairs |
| --- | --- | --- | --- |
| C | 996 | 270517 | 375340 |
| T1 | 2028 | 447935 | 804536 |
| T2 | 2028 | 454934 | 729324 |
<!-- /bounds -->

### Calibration

Requested 1,600 µs separately in early physics, after b1, after c,
and after h1. Report the measured waits. Infer the bounds without the
wait timestamps, then check each delay lies in its assigned interval.
The inner two waits land on opposite sides of E. The outer two affect
the engine durations while leaving small marker windows.

<!-- bounds:control -->
| Slot | Tick | Wait | Physics | Process | Window | Through physics end | After physics end |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 8 | 1508 | 1687 | 89 | 19.7 | 7.1–15.1 | 4.6–12.6 |
| 2 | 9 | 1594 | 1700 | 220 | 1651.3 | 1606.8–1625.8 | 25.5–44.5 |
| 3 | 10 | 1470 | 218 | 1651 | 1527.8 | 4.4–19.4 | 1508.4–1523.4 |
| 4 | 11 | 1545 | 127 | 1640 | 17.5 | 0.5–14.5 | 3–17 |
<!-- /bounds -->

## What the two runs show

Nearest-rank quantiles over all 2,028 steps of each run. Each peak
tick is local to its row. Width is the remaining uncertainty in the
split. Transition covers only E to B. Engine physics includes work
before the fixture begins and ends before its last signal. Keep it
separate from the fixture step and from the gameplay deadline.

<!-- bounds:distribution -->
| Interval | T1 p50 / p95 / p99 / max | Tick | T2 p50 / p95 / p99 / max | Tick |
| --- | --- | --- | --- | --- |
| Window | 199.3 / 456.4 / 598 / 1884.1 | 828 | 194.8 / 486.7 / 778.1 / 1626.8 | 287 |
| Through end lower | 116.6 / 318.2 / 424 / 1725.6 | 828 | 115.1 / 345.1 / 625.6 / 1537.1 | 287 |
| Through end upper | 184.4 / 438.8 / 576.2 / 1852.4 | 828 | 180 / 465.8 / 741.9 / 1605.8 | 287 |
| After lower | 14 / 23.2 / 29.9 / 101.9 | 1337 | 12.9 / 22.9 / 32 / 634.5 | 464 |
| After upper | 96.8 / 191 / 228.5 / 627.1 | 1036 | 88 / 180.7 / 222.5 / 856.5 | 1061 |
| Split width | 80.8 / 173.8 / 208.8 / 600.8 | 1036 | 71.7 / 162.7 / 195.7 / 710.1 | 1061 |
| Transition lower | 0 / 0 / 0 / 0 | 7 | 0 / 0 / 0 / 528 | 464 |
| Transition upper | 4 / 5 / 7 / 29 | 268 | 3 / 5 / 6 / 642 | 464 |
| 2D flush | 2 / 3 / 4 / 627 | 973 | 2 / 3 / 3 / 106 | 1999 |
| Engine physics | 3147 / 6081 / 8547 / 16935 | 1545 | 2933 / 6048 / 8651 / 11847 | 1697 |
<!-- /bounds -->

The peak elapsed time through E is bounded by **1,725.6–1,852.4 µs**
in T1 and **1,537.1–1,605.8 µs** in T2. These bounds describe the
recorded runs only. The older evidence includes much longer windows
whose split is unknown.

### How much remains after the opening read

To check whether reading the meter accounts for these peaks, measure
from **b1**, after the opening read returned. On the integer clock the
remaining interval through E, labeled **Post**, lies in [L − b1,
U − b1]. Five lower limits still exceed 1,000 µs. The opening and
closing spans are b1 − b0 and h1 − h0. They enclose the native reads
and any interruption between the outer markers. The closing span
extends beyond W. No marker maximum is deducted from a different
tick. These checks do not remove profiler or scheduling effects.

<!-- bounds:markers -->
| Run | Max opening span | Max closing span | Post lower max | Post upper max | Lower over 1000 | Upper over 1000 |
| --- | --- | --- | --- | --- | --- | --- |
| T1 | 87 | 75 | 1725 | 1850 | 1 | 1 |
| T2 | 28 | 171 | 1536 | 1603 | 4 | 7 |
<!-- /bounds -->

### Long windows and other limiting cases

Every new window over 1 ms, plus the maxima of split width, lower
and upper time after physics, transition upper limit and 2D flush
in each run. The [fixture schedule](RUNTIME_SIMULATION_FIXED_COSTS.md)
defines actions. A gap is a scheduled slot without a restore slice.
Actor work still runs.

<!-- bounds:cases -->
| Run | Tick | Position | Window | Through end | After | Post | Transition | Flush |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| T1 | 268 | fixed/197 configure | 358 | 255.9–347.7 | 10.3–102.1 | 256–346 | 0–29 | 3 |
| T1 | 828 | loaded/53 tick | 1884.1 | 1725.6–1852.4 | 31.7–158.5 | 1725–1850 | 0–4 | 2 |
| T1 | 937 | loaded/162 tick | 1007.9 | 823.4–990.2 | 17.7–184.5 | 823–988 | 0–5 | 2 |
| T1 | 973 | loaded/198 tick | 223.9 | 78.1–207.9 | 16–145.8 | 78–206 | 0–5 | 627 |
| T1 | 1036 | loaded/261 tick | 629.2 | 2.1–602.9 | 26.3–627.1 | 0–599 | 0–4 | 3 |
| T1 | 1337 | bare/273 tick | 283.4 | 118.7–181.5 | 101.9–164.7 | 119–180 | 0–4 | 2 |
| T2 | 92 | fixed/21 gap | 1184.8 | 1125.1–1168.8 | 16–59.7 | 1125–1167 | 0–2 | 1 |
| T2 | 287 | fixed/216 gap | 1626.8 | 1537.1–1605.8 | 21–89.7 | 1536–1603 | 0–4 | 1 |
| T2 | 441 | fixed/370 gap | 1017.2 | 925.7–1001.4 | 15.8–91.5 | 926–1000 | 0–4 | 2 |
| T2 | 464 | fixed/393 gap | 960.1 | 209.9–325.6 | 634.5–750.2 | 209–323 | 528–642 | 2 |
| T2 | 486 | fixed/415 fit | 1317.7 | 1221–1305.7 | 12–96.7 | 1221–1304 | 0–4 | 2 |
| T2 | 1034 | loaded/259 tick | 1076.6 | 943.4–1055.1 | 21.5–133.2 | 943–1053 | 0–3 | 2 |
| T2 | 1061 | loaded/286 tick | 856.8 | 0.3–710.4 | 146.4–856.5 | 0–709 | 0–3 | 2 |
| T2 | 1089 | bare/25 tick | 1466.9 | 1397.8–1449.5 | 17.4–69.1 | 1398–1448 | 0–3 | 1 |
| T2 | 1749 | ordinary/12 publish | 1069.4 | 907.7–1021.4 | 48–161.7 | 906–1018 | 0–6 | 2 |
| T2 | 1885 | ordinary/148 poll | 1065.7 | 869.1–1044.8 | 20.9–196.6 | 868–1042 | 0–4 | 2 |
| T2 | 1931 | ordinary/194 poll | 1018.9 | 806.6–990.3 | 28.6–212.3 | 805–987 | 0–4 | 3 |
| T2 | 1999 | ordinary/262 poll | 180 | 0.6–164.3 | 15.7–179.4 | 0–162 | 0–5 | 106 |
<!-- /bounds -->

For those same steps, jobs show the largest name total and the sum
of all names. Main and pool counters use the [fixed meter's sampling
windows](RUNTIME_SIMULATION_FIXED_COSTS.md#every-server-interval-over-2-ms).

<!-- bounds:counters -->
| Run | Tick | Jobs max / sum | Switches | Mask | CPU | Main cycles | Pool cycles |
| --- | --- | --- | --- | --- | --- | --- | --- |
| T1 | 268 | 203 / 443 | 9 | 0x40000040 | 2 to 2 | 475913 | 2735207 |
| T1 | 828 | 1706 / 1922 | 5 | 0x80000040 | 6 to 9 | 307275 | 1710741 |
| T1 | 937 | 811 / 937 | 4 | 0x40 | 1 to 0 | 295722 | 3921232 |
| T1 | 973 | 46 / 155 | 4 | 0x40000040 | 1 to 6 | 308485 | 1774428 |
| T1 | 1036 | 51 / 78 | 1 | 0x40 | 9 to 4 | 493610 | 819507 |
| T1 | 1337 | 21 / 72 | 2 | 0x40 | 1 to 7 | 681765 | 1555488 |
| T2 | 92 | 17 / 45 | 2 | 0x2000000040 | 2 to 2 | 720891 | 1797624 |
| T2 | 287 | 103 / 237 | 5 | 0x2040000040 | 4 to 11 | 663467 | 2448780 |
| T2 | 441 | 15 / 48 | 1 | 0x80000000 | 0 to 6 | 367559 | 1101273 |
| T2 | 464 | 116 / 272 | 4 | 0x40000040 | 2 to 0 | 678846 | 2559526 |
| T2 | 486 | 64 / 225 | 6 | 0x2040000040 | 4 to 4 | 486021 | 2371435 |
| T2 | 1034 | 27 / 117 | 6 | 0x2040000040 | 6 to 2 | 278274 | 1496071 |
| T2 | 1061 | 14 / 35 | 0 | 0x0 | 1 to 1 | 2138039 | 1849082 |
| T2 | 1089 | 11 / 14 | 1 | 0x2000000000 | 2 to 11 | 433854 | 1372875 |
| T2 | 1749 | 693 / 1205 | 8 | 0x80000040 | 2 to 3 | 1091506 | 7784248 |
| T2 | 1885 | 1 / 2 | 0 | 0x0 | 11 to 11 | 2658604 | 0 |
| T2 | 1931 | 2016 / 2156 | 6 | 0x180000040 | 10 to 10 | 623427 | 2137888 |
| T2 | 1999 | 31 / 81 | 1 | 0x40 | 4 to 4 | 444565 | 1959238 |
<!-- /bounds -->

* **T1 828** had 13 actors and six restored rigs with no awake bones.
  Named jobs summed to 1,922 µs in a 1,884.1 µs window. This directly
  shows why subtracting job sums would fail.
* **T2 1089** had 13 actors and no rigs. At most 69.1 µs came after
  E. Heavy first contacts and slow handoff cannot explain all long
  windows. **T2 1885** included at least 869.1 µs through E with
  2 µs across named jobs, zero reported pool cycles, 2,658,604 main
  cycles and no recorded switch. A worker-only remedy has no proven
  coverage of this case.
* **T2 464** puts at least 634.5 µs after E in a 960.1 µs window.
  **T2 1061** instead leaves a 710.1 µs uncertainty. Preserve that
  uncertainty. The largest upper limit after E is not evidence that
  the full amount was spent there.

### Testing earlier maxima on the other run

Match block and offset, live and fixed rig outcomes, body and query
counters, states and actions. Omit ordinary service and any position
with cooperative configuration in any participating run. The set
therefore depends on the runs being compared. Compare the test
lower limit through E with either the other T run's upper limit
or the largest **whole window** across D1, D2, P1 and P2 at that
position. The latter is a deliberately generous reference. This
tests a proposed ceiling only. The instruments differ across series.

<!-- bounds:comparison -->
| Reference | Test | Positions | Lower exceeds reference | Largest gap at | Reference upper | Test lower | Excess |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Other T | T1 | 1697 | 197 | loaded/53 | 147.9 | 1725.6 | 1577.7 |
| D1–P2 | T1 | 1696 | 84 | loaded/53 | 193.9 | 1725.6 | 1531.7 |
| Other T | T2 | 1697 | 156 | bare/25 | 145.3 | 1397.8 | 1252.5 |
| D1–P2 | T2 | 1697 | 90 | bare/25 | 187.6 | 1397.8 | 1210.2 |
<!-- /bounds -->

The two directions identify 197 and 156 distinct positions.
The intervals are disjoint at 353 of 1,697 positions (20.8%). At bare/25 the longest earlier window was 187.6 µs,
yet the new lower limit was 1,397.8 µs. Equal observed work alone
cannot supply the missing timing guarantee. This also prevents using
the smaller new maxima to dismiss any older spike.

## What still has to fit

### Original surveys

Keep the [design's partition](RUNTIME_SIMULATION_DESIGN.md#accounting).
For this sensitivity check only, divide project work by eight, hold
scene and every other callback fixed and compute what remains of
3,000 µs for the **whole window**. The first allowance grants free
boundary probes. The second charges them. Neither grants a measured
speedup.

<!-- bounds:room -->
| Survey | Tick | Project | Scene | Other | Boundary | Window | Room free boundary | Room charged |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Settlement | 1990 | 5032 | 363 | 529 | 998 | 2646 | 1479.000 | 481.000 |
| Settlement | 2360 | 4491 | 445 | 603 | 1314 | 3014 | 1390.625 | 76.625 |
| Apartments | 3010 | 2504 | 2364 | 474 | 904 | 169 | -151.000 | -1055.000 |
<!-- /bounds -->

* **1990** needs at least 1,167 µs removed from the window under
  the generous assumption, alongside the hypothetical project
  savings. Preserve the [publication and first-contact obligations](RUNTIME_SIMULATION_FIXED_COSTS.md#1990-restore-and-first-contact).
* **2360** needs at least 1,623.375 µs removed under the same
  assumption. Its historical window has no internal markers. Assigning
  a time split from T1 or T2 would invent evidence. Even the bare
  observation at 1089 exceeds the size of the 1,390.625 µs allowance
  before E. The workloads differ, so this is a scale comparison only.
* **3010** remains 151 µs short with the whole window and both
  probes free. Investigate the 2,364 µs scene span and ownership
  through deletion independently of server changes.

A conservative design check is possible even without the old split.
Let the elapsed time through E be x in [0, W]. If a proposal claims
retained fractions f through E and g afterward, plus overhead d,
test the least favorable assignment. The maximum of
`f × x + g × (W − x) + d` is `W × max(f, g) + d`. This deliberately
allows the entire old window on either side. To cover 2360 with
free probes and zero added cost under that assumption, each fraction
must be at most 1,390.625 / 3,014, about 46.14%. A change addressing
only one side needs tighter evidence on that split. This stress
check cannot bound new workloads or justify those fractions.

### New fixture steps

Start with the exact [fixture accounting](RUNTIME_SIMULATION_DESIGN.md#repeatable-cost-and-variable-stalls).
Over counts steps above 3,000 µs at measured cost. Free window
removes W from that same step. From the fifth column onward use
one eighth of service, lifetime, host and callbacks, while holding
deferred work, timers and late scene at measured cost. Count misses
with W free, then with only the lower or upper limit through E
charged, then with W fully charged. Margin uses all of W. No phase
peak from another tick enters this calculation.

<!-- bounds:budget -->
| Run | Over | Worst step | Over free window | Eighth free window | Through end lower | Through end upper | Full window | Tightest tick | Margin |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| T1 | 1076 | 15171.7 | 887 | 0 | 1 | 2 | 2 | 1037 | -337.5000 |
| T2 | 887 | 8921.5 | 711 | 1 | 1 | 1 | 1 | 184 | -799.8125 |
<!-- /bounds -->

These are all misses under the last assumption.

<!-- bounds:misses -->
| Run | Tick | Position | Project | Other tail | Room | Window | Through end | After | Margin |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| T1 | 1036 | loaded/261 | 10573.8 | 1182 | 496.2750 | 629.2 | 2.1–602.9 | 26.3–627.1 | -132.9250 |
| T1 | 1037 | loaded/262 | 13524.8 | 1012.9 | 296.5000 | 634 | 372.7–611.5 | 22.5–261.3 | -337.5000 |
| T2 | 184 | fixed/113 | 2924.9 | 2953.5 | -319.1125 | 480.7 | 396.6–461.3 | 19.4–84.1 | -799.8125 |
<!-- /bounds -->

On T1 1036 the uncertainty straddles the remaining allowance. T1
1037 already fails at the lower limit through E. T2 184 fails
before any of W is charged. The fixture cannot qualify a route.
No arithmetic here changes the actual acceptance criterion.

## Return condition

Keep the [original stopping rules](RUNTIME_SIMULATION_DESIGN.md#what-would-justify-the-last-attempt).
The observations settle placement on these frames. They leave the
source of the historical stalls, an upper bound for unseen work and
a demonstrated whole-step remedy open. Further identical captures
alone would still lack the missing timing boundaries.

The next useful evidence would put server entry and return, job
submission, actual start, completion and join, queued work and
process handoff on one clock, with thread run, ready and wait
intervals. Resolve every due tick including catch-up. Separate the
engine work on each side of the join from time off CPU and from
observer expense. Require coverage of the original heavy cases and
the level-roster scene span. Any change to engine, scheduling or
fidelity needs a separate decision. No such work is scheduled.
Retain identical ordered outcomes, measured bounds on the complete
step and comparable rendered clocks as prerequisites for attempt two.

## Reproduction

From the project directory, the [offline verifier](../tools/analyze_server_bounds.py)
reads the pinned receipts and ready or archived payloads in place.
It validates capture identities, frame order, the single-step
requirement, work and output checks, the clock origin, calibration
placement and every marked table. The [tests](../tools/test_analyze_server_bounds.py)
include 1,000 generated timelines with known endpoints, quantization,
corrupt streams, mode separation and strict deadline arithmetic.

```powershell
py -3 -B tools/analyze_server_bounds.py check
py -3 -B tools/analyze_server_bounds.py report
py -3 -B tools/analyze_server_bounds.py inspect T2 --tick 1089
py -3 -B tools/analyze_server_bounds.py inspect T2 --tick 464
py -3 -B tools/test_analyze_server_bounds.py
```

Historical collection commands are recorded below. The calibration
and both observations are finished. Collection requires the
[local diagnostic sources](RUNTIME_SIMULATION_FIXED_COSTS.md#reproduction-and-limits)
and the existing pinned meter. The optional switch adds clock
markers in `tests/fixed_simulation_cost.gd` and captures loop times
in `tools/run_fixed_simulation.py`. These local changes stay disabled
by default and uncommitted. The same [storage and retention rules](DEVELOPMENT_RETENTION.md#fixed-simulation-costs-2026-12-16)
apply, with 6 MiB admitted per receipt, one archived calibration and
two ordinary ready observations at completion.

```powershell
py -3 -B tools/run_fixed_simulation.py calibrate --server-brackets
py -3 -B tools/run_fixed_simulation.py observe --server-brackets
```

Original AI-assisted 0BSD analysis, diagnostic code and tests.
CC0-1.0 report based on retained TerraForest measurements. Linked
engine sources and platform documentation are references. No new
dependency, imported code, asset, license exception or installed
binary. No gameplay, save, graphics, firmware or driver changes.
