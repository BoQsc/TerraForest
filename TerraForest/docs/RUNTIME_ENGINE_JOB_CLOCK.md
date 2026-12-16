<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 engine job ownership and scheduler waits

16 December 2026 · [Milestones](RUNTIME_MILESTONES.md#m2-simulation) ·
[Prior joint timeline](RUNTIME_SIMULATION_TIMELINE.md) ·
[Offline inspection](#reproduction)

## Decision

**Stopped after one calibration. No observation pair or gameplay trial.**
Two of the three worker delays failed the original sampling check.
The private engine also produced different actor results with the
same inputs. The capture identifies where time went inside this
instrumented process. It cannot establish an improvement, a cost
limit for Steam or an equivalent workload between engines.

**M2 stays at 1/2.** On the 981 steps outside the direct controls and
their outstanding tasks, 183 exceed 3 ms. Setting all measured main
barrier semaphore and task semaphore calls to zero still leaves 150.
Even making all project work free leaves eight. Keep the final comparison
reserved. No change to normal play, power, clocks or qualification.

| Tick in calibration C | What occupies the same wall interval | Implication |
| --- | --- | --- |
| 314 | A 2.7 µs job on worker 1, then 2,968.4 µs in the main task wait. Of that wait, 2,953.6 µs overlaps the worker between releasing its reference and marking the pool task complete. | The job finished long before the caller could retire its task. |
| 407 | Main takes a collision job for 3,363.3 µs. Its worker wrapper reports zero. | Worker timers miss physics that runs on main. |
| 606 | A 2,567.9 µs barrier call overlaps 2,507.3 µs of one collision job on worker 6. | Charging both durations doubles most of that interval. |
| 971 | Of 2,224 µs in a main job, 2,191.1 µs elapses submitting a different job before insertion. | Some time inside a job belongs to scheduling another task. |
| 703 and 813 | After the last recorded job signal the main call continues for 1,177 and 2,578.9 µs. One has 49 later Standby samples and the other no interior samples. | The second cause remains open. Neither interval dates a Windows wakeup. |
| 374 and 814 | Late node processing alone takes 2,682.7 µs on 374. The physics post-step alone takes 2,673.4 µs on 814. | Worker changes alone cannot bound the full step. |

All times below are **microseconds of elapsed time** unless a column
specifies counts, bytes, cycles, MiB or a percentage. C numbers refer
only to [this calibration](../reports/checks/20261216T105903128301Z/run.json).
`Outside` denotes a subset of C. Its distributions include observer
cost and possible carryover from the controls. Counts here are neither
expected miss rates in play nor predictions for another build.

## What was measured

One isolated build of [Godot 4.7.2](https://github.com/godotengine/godot/commit/ed1daf0bf001b61586d9930840f2f1394092c079).
The [Steam reference](RUNTIME_SIMULATION_TIMELINE.md) prints `ed1daf0bf`.
The release archive embeds the same full commit. Steam stays installed
unchanged. The private executable has its own identity and contains
extra clock reads, writes and a scheduler observer. Compiler, runtime
and diagnostic switches also differ. It can expose mechanisms in these
new steps. It cannot identify the cause of an earlier stall.

**Fixed work.** Same protected 60 Hz headless fixture, hash-checked
save section, 384 game and fixture inputs, existing meter, 12 workers,
private desktop, exclusive runtime slot, AC and Legion Quiet Mode.
No change to the power scheme, thread priorities in the game, driver,
firmware, saves, normal gameplay, presentation or scheduler tracing
privileges. No FPS inference. One physics tick per process frame.
All transfers below take place **within a process** on its own 10 MHz
performance counter. The capture identities keep the three clocks apart.

**Clock checks.** On each measured tick, pair the first read of every
fixture stamp with the next first read. Enclose both ends of all twelve
reads in the actual engine callbacks. Match the fixed tick, frame,
following profiler flush and [integer bounds](RUNTIME_SERVER_BOUNDS.md).
Intersect all feasible OS clock origins in a run. One origin must
support physics begin, end, process start and script callbacks together
on every step. The observer's dispatch count inside the closing window
cannot exceed the meter's independent count. Read widths, nested job
timers, query state and thread cycles never become extra wall charges.

**Endpoints.** Keep the original deadline from actor service entry to
the first closing read inside the process signal. The wider diagnostic
starts immediately before Godot reads physics begin. Its extra prefix
includes preparation of the synthetic test. It is not a route time.
The game, scene and final window partition the original step exactly.

| Recorded span | Source and interpretation |
| --- | --- |
| Scene | Remaining node processing, deferred work, timers and tweens, transform notifications, deletion queue, idle callbacks, navigation and the first part of the navigation flush. Two disposal sentinels verify the queue. [SceneTree physics](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/main/scene_tree.cpp#L644-L667) and [actual deletion](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/main/scene_tree.cpp#L1625-L1637). |
| Closing window | Last scene stamp through the rest of the navigation flush and 3D end-sync, 3D step, 2D end-sync and step, final flush, iteration end, the engine timer reads, transition, process entry and signal. [Main loop](https://github.com/godotengine/godot/blob/4.7.2-stable/main/main.cpp#L4980-L5062) and [process callbacks](https://github.com/godotengine/godot/blob/4.7.2-stable/scene/main/scene_tree.cpp#L700-L714). |
| 3D step | [Space plus reclamation](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/jolt_physics_server_3d.cpp#L1623-L1638). Within space, the [pre-step, Jolt update and post-step](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_space_3d.cpp#L190-L220) separate work around the solver. |
| Actual owner | Job ticket at birth, submitter and pool task ID at insertion, dequeue and wrapper, thread that [successfully claims and executes the job function](https://github.com/godotengine/godot/blob/4.7.2-stable/thirdparty/jolt_physics/Jolt/Core/JobSystem.h#L233-L267), completion publication boundary and signal. Lane 0 is main. Lanes 1–12 are the participating pool threads. |
| Waiting | The [barrier caller](https://github.com/godotengine/godot/blob/4.7.2-stable/thirdparty/jolt_physics/Jolt/Core/JobSystemWithBarrier.cpp#L105-L157) may execute jobs or enter a semaphore call. The [worker pool](https://github.com/godotengine/godot/blob/4.7.2-stable/core/object/worker_thread_pool.cpp#L403-L465) has distinct completed-task and semaphore join paths. An acquire or a join can return immediately. |
| Timer coverage | The [Godot wrapper](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.cpp#L37-L74) times its call to Execute. Aggregation under a [spinlock](https://github.com/godotengine/godot/blob/4.7.2-stable/modules/jolt_physics/spaces/jolt_job_system.h), release, native task completion and join sit outside it. Publication may fall in a later tick. |

## Why the comparison stopped

The collection plan allowed one calibration, then two complementary
observations **only on a pass**. The protected process exited 0 on its
private desktop, with seven qualifying runtime slot samples. That checks
process execution. The separate diagnostic gate rejected the calibration.
The original decision, verifier and decoder are retained. The offline
reader fails if that decision changes.

### Known work before the fixture

Run a 4.5 ms spin, a requested 4 ms sleep, then a 4.5 ms worker spin
that the main thread joins. For the last two state checks use the
common interval of worker body and main semaphore call. Trim 100 µs
from both ends of each test interval and require 15 complete reads.
The required fractions in table order are 65%, 70%, 70% and 60%.
At least two of three trials must pass. All three did.

<!-- ownership:known -->
| Job | Task | Worker | Busy | Sleep | Join | Common | Busy running | Sleep waiting | Join waiting | Worker running | Gate |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 1 | 1 | 4500 | 4179.2 | 4539 | 4500.3 | 125/125 | 164/164 | 133/133 | 133/133 | pass |
| 2 | 2 | 2 | 4500.3 | 4535.7 | 4649.2 | 4500.2 | 108/108 | 81/81 | 179/179 | 179/179 | pass |
| 3 | 3 | 3 | 4500 | 4279.2 | 4642.8 | 4500.2 | 47/47 | 170/170 | 179/179 | 179/179 | pass |
<!-- /ownership -->

### Three placements in the engine

The four script controls at ticks 8–11 still satisfy the
[clock checks](RUNTIME_SERVER_BOUNDS.md). Separately, request a
2 ms worker sleep at each of three sites. The first is inside the
claimed job. The second follows the wrapper's timer before requesting
the debug timing lock. The third is inside that lock. The observed
timer includes the first delay and excludes the other two. Main can
own the job even while a worker runs its wrapper.

The original worker gate required 15 interior readings and 70% Waiting
at **each site**. I restricted that count to the job's birth tick.
That assumption failed when a wrapper outlived its 3D step. Only
site 1 passed. No retry and no change to the threshold.

<!-- ownership:pulses -->
| Site | Tick | Job | Name | Owner | Wrapper | Delay | Waiting | Timer | In Acquire | Past 3D | 3D wall | Gate |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 132 | 5125 | DetermineActiveConstraints | 2 | 2 | 2996.9 | 57/57 | 3026 | 2958.9 | 0 | 3339.2 | pass |
| 2 | 232 | 9349 | UpdateBroadPhasePrepare | 0 | 2 | 2251.8 | 8/8 | 0 | 134.3 | 1986 | 297.5 | stop |
| 3 | 332 | 13611 | UpdateBroadPhasePrepare | 0 | 4 | 23706.4 | 4/4 | 0 | 0 | 23512.2 | 234 | stop |
<!-- /ownership -->

Following the original ticket and thread through the observed return,
with the same 100 µs trim, gives the following **offline** view.
Site 2 supplies 59 Waiting observations. Site 3 still fails, with
4 Waiting and 224 Ready at one switch count. A requested sleep duration
does not specify when the thread actually resumes.

<!-- ownership:recovery -->
| Site | First tick | Return | Task done | Joined | Reads | Waiting | Ready | Running | Other | Switch counts |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | 132 | 132 | 132 | 132 | 57 | 57 | 0 | 0 | 0 | 296 |
| 2 | 232 | 233 | 233 | 233 | 59 | 59 | 0 | 0 | 0 | 555 |
| 3 | 332 | 339 | 339 | 339 | 228 | 4 | 224 | 0 | 0 | 879 |
<!-- /ownership -->

### Equivalent inputs did not give equivalent outcomes

The earlier Steam [bounds calibration](../reports/checks/20261216T084317455998Z/run.json)
and [timeline calibration](../reports/checks/20261216T092733271499Z/run.json)
match each other on sampled work keys and actor digests. Both and C
have the same measured tick positions, published shape signatures and
11,888 live body calls. C records 17,400 slide contacts against 17,605
on Steam. **31 of 34 actor digest blocks differ.** The 34 include
one empty block, which matched. These hashes cover state including motion, contacts and
animation. The first differing block covers ticks 15–46, before the
first Jolt sleep at 132. It cannot identify the first field or tick.
Differences in build, scheduling and instrumentation remain confounded.

<!-- ownership:outcomes -->
| Block | Steps | Digests | Actor differences | First different ticks | Different work | First work tick | Rig differences | Steam contacts | Private contacts |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| empty | 8 | 1 | 0 | – | 0 | – | 0 | 0 | 0 |
| fixed | 576 | 18 | 17 | 15–46 | 336 | 224 | 0 | 10582 | 10468 |
| settle | 64 | 2 | 2 | 591–622 | 64 | 591 | 0 | 954 | 878 |
| loaded | 16 | 1 | 1 | 655–670 | 0 | – | 0 | 168 | 168 |
| bare | 16 | 1 | 1 | 672–687 | 0 | – | 0 | 168 | 168 |
| cleanup | 16 | 1 | 1 | 688–703 | 0 | – | 0 | 165 | 165 |
| ordinary | 300 | 10 | 9 | 705–736 | 69 | 914 | 10 | 5568 | 5553 |
<!-- /ownership -->

The first different scheduling action is at tick 116. The first
difference in work counts is at 224, and 469 of 996 positions differ.
The fixed rig digests agree. All ten ordinary rig digests differ.
A matching shape signature or job count alone cannot qualify this test.

<!-- ownership:first -->
| Engine | Tick | Action | Residents | Slides | Routes | Scans | Rays | Sweeps | Damage ×1000 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Steam | 224 | gap | 12 | 17 | 0 | 5 | 10 | 5 | 22200 |
| Private | 224 | gap | 12 | 18 | 0 | 6 | 12 | 6 | 22200 |
<!-- /ownership -->

### Scope of the evidence

<!-- ownership:inventory -->
| Run | Receipt | Bytes | Frames | Jobs | Spans | Sweeps | Measured | Origins | Max end read | Max start read | Birth differences | Flush differences | Flush overlap |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| C | 20261216T105903128301Z | 19933068 | 1007 | 42933 | 13543 | 80957 | 996 | 1 | 0.6 | 0.6 | 11 | 1 | 4 |
<!-- /ownership -->

Frames, jobs, spans and sweeps include setup. The owner counts below
refer to measured ticks. The profiler normally reports in a later
flush. Grouping wrapper timers by job birth disagrees on 11 ticks.
Assigning each integer timer to the first flush following the
end of its update under the lock leaves one 1 µs discrepancy at 382.
Four tick windows touch possible reset overlap. The precise reset
of each name was not instrumented. Keep that residual.

<!-- ownership:owners -->
| Run | Jobs | Posted | By main | Main wins | Pool wins | Main tries | Wins before insertion | Done late | Joined late | Joins here | Prior | Quick | Semaphore | No join |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| C | 42644 | 42644 | 25637 | 16631 | 26013 | 16805 | 2431 | 590 | 591 | 42644 | 591 | 42419 | 225 | 0 |
<!-- /ownership -->

All 42,644 jobs were submitted. Main successfully took 16,631 bodies,
including 2,431 before queue insertion. It tried 16,805 times. There
were 590 tasks with a completion mark after that step's 3D return
and 591 with a later join. Every measured job has a join. Use the
actual join tick for main cost even when the ticket is older.

<!-- ownership:resources -->
| AC checks | Host busy | Body calls | Slides | Main cycles | Pool window cycles | Peak RSS MiB | Private MiB | Max net bytes | Max net objects |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 19 | 34.5% | 11888 | 17400 | 5433606236 | 1952936400 | 311.0 | 314.4 | 245312 | 64 |
<!-- /ownership -->

The resource row covers the entire calibration. Host busy is machine
wide. Main cycles are the meter's step counter. Pool cycles come from
the scans around the closing window and may extend beyond it. These
are separate counters. The two net peaks are changes in live memory and
object counts per step. They do not measure total allocation traffic.
The private engine, recorder and observer contribute to these readings.
No graphics workload, comparative energy or speed measurement was made.

## Why a delayed wrapper can disappear from the timer

**Injected case only.** Set zero to the call to sleep inside the debug
timing lock at C332. Worker 4 is aggregating a zero timer for job 13611,
task 13612. Main already claimed `UpdateBroadPhasePrepare` at −16.1
and finished the body at +7.0. The whole 3D step completes at +194.2.
Worker 4 returns from the requested 2 ms sleep at +23,706.4.

<!-- ownership:cascade -->
| Tick | Action | Begin | 3D in | 3D out | Full | Main | Pool | Late tasks | Earlier joins | Timer sum | Sweeps | Holder waiting | Holder ready | Peers running | Peers ready |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 332 | gap | -1549.1 | -39.8 | 194.2 | 1701.9 | 41 | 3 | 44 | 1 | 0 | 63 | 4 | 0 | 24 | 0 |
| 333 | pose | 538.1 | 2503.6 | 2730.1 | 2157.2 | 44 | 0 | 44 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 334 | fit | 3221 | 6107.3 | 6383.7 | 3117.9 | 44 | 0 | 44 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 335 | fit | 6893 | 11186.5 | 11423.9 | 4483 | 44 | 0 | 44 | 0 | 0 | 25 | 0 | 25 | 148 | 52 |
| 336 | fit | 11855.1 | 15616.6 | 15860.2 | 3954.8 | 44 | 0 | 44 | 0 | 0 | 124 | 0 | 124 | 608 | 741 |
| 337 | fit | 16283.3 | 18636.1 | 18850.7 | 2520 | 44 | 0 | 44 | 0 | 0 | 0 | 0 | 0 | 0 | 0 |
| 338 | fit | 19351.4 | 21574.7 | 21812.5 | 2415.4 | 44 | 0 | 44 | 0 | 0 | 71 | 0 | 71 | 419 | 362 |
| 339 | fit | 22174.2 | 24103.5 | 24420.9 | 2219.2 | 6 | 38 | 0 | 308 | 289 | 4 | 0 | 4 | 24 | 20 |
<!-- /ownership -->

Begin is the engine's first physics clock boundary. Main and Pool count
winners. Late tasks are still open at the current 3D return. Earlier
joins are charged **here**. Counts of holder and peer states use the
same trimmed interior as the control. Some ticks have no sweeps.

<!-- ownership:pressure -->
| Job | Task | Body owner | Holder | Peers | Delay | Jobs | Main wins | Wrappers after | Quick joins | Oldest job | Queue | Last done | Last join |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 13611 | 13612 | 0 | 4 | 11 | 23706.4 | 308 | 305 | 296 | 308 | 13623 | 23628.2 | 23936.3 | 24420.6 |
<!-- /ownership -->

<!-- ownership:peers -->
| Running reads | Ready reads | Other | Holder ready sweeps | Min running peers | Max running peers | Max request to entry |
| --- | --- | --- | --- | --- | --- | --- |
| 1223 | 1175 | 0 | 224 | 4 | 6 | 23906.3 |
<!-- /ownership -->

All eleven other workers have request-to-entry intervals overlapping
the injected hold. In the 224 sweeps that saw the holder Ready, four
to six peers were observed Running inside those intervals. Each lookup
has its own start and end. The sweeps are sequential. They cannot prove
simultaneous execution, continuous spinning or 23.7 ms continuously Ready.

Across 332–338, main claimed 305 of 308 jobs. 296 worker wrappers
started only after the delayed call returned. All 308 pool tasks
reached the completion mark at or after return and all joined on
339 through the already-complete path. The earlier named sums were
zero. This is a demonstrated way to shift **timer publication and
retirement** across ticks even when the solver has progressed.

The earlier [B1936](RUNTIME_SIMULATION_TIMELINE.md#what-still-has-to-fit)
had at least 16,011.5 µs through physics end following the scene marker,
271,732,940 pool cycles and a 24 µs job timer sum. C332's 234 µs 3D
step is very different. No identification of the original stall
follows. Outside the control intervals the longest individual timing
lock request is 124.7 µs. Removing that lock alone has no demonstrated
path to the deadline.

## Where the caller actually waits

The remainder of the analysis uses **981 of 996** measured steps.
Exclude the four script controls, each worker control through its
actual join, and no other ticks. The excluded ticks are 8–11, 132,
232–233 and 332–339. There is no claim of independence from earlier
work or of equivalent work on a second engine.

Read cells give **all / Running / Waiting / Ready / Standby / other**.
Only complete thread queries inside the indicated interval count.
Lane 0 is main. A timer uses integer microseconds. A zero can represent
a short timed call or a wrapper that lost the claim.

### Reclaiming the pool task

These are all main task semaphore calls of at least 500 µs. The worker
column covers its release-to-done span. Overlap is the intersection
with the main wait. Post is the mark immediately **before** posting
the waiter semaphore. This measurement includes the post itself.

<!-- ownership:waits -->
| Tick | Job | Name | Owner | Wrapper | Timer | Body | Release to done | Wait | Overlap | Post to return | Main reads | Worker reads |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 19 | 400 | ResolveCCDContacts | 0 | 5 | 0 | 22.3 | 1851.5 | 1813.6 | 1804.1 | 9.4 | 76 / 1 / 75 / 0 / 0 / 0 | 77 / 75 / 0 / 0 / 2 / 0 |
| 60 | 2101 | DetermineActiveConstraints | 2 | 2 | 7 | 6.5 | 695.3 | 544.2 | 538 | 6.1 | 22 / 0 / 22 / 0 / 0 / 0 | 29 / 29 / 0 / 0 / 0 / 0 |
| 314 | 12851 | SolvePositionConstraints | 1 | 1 | 3 | 2.7 | 3055.7 | 2968.4 | 2953.6 | 14.2 | 124 / 2 / 122 / 0 / 0 / 0 | 127 / 126 / 0 / 0 / 1 / 0 |
| 490 | 20486 | DetermineActiveConstraints | 1 | 1 | 0 | 0.1 | 2228.8 | 2143.8 | 2138.2 | 5.5 | 90 / 1 / 88 / 0 / 1 / 0 | 92 / 92 / 0 / 0 / 0 / 0 |
| 617 | 26047 | SolvePositionConstraints | 2 | 2 | 2 | 2.1 | 647.6 | 601.9 | 587.1 | 14.7 | 25 / 0 / 24 / 0 / 1 / 0 | 27 / 27 / 0 / 0 / 0 / 0 |
<!-- /ownership -->

C314 orders the events particularly clearly. Relative to service
entry, worker 1 executes job 12851 from 2,928.9 to 2,931.6, signals
by 2,932 and releases the reference by 2,932.9. Main calls the
semaphore at 3,035. The worker records completion of task 12854 at
5,988.6 and the notification mark at 5,989.2. Main returns at 6,003.4.
Only 14.2 µs lies between that last mark and wait return.

The [worker completion path](https://github.com/godotengine/godot/blob/4.7.2-stable/core/object/worker_thread_pool.cpp#L141-L155)
between the wrapper and completion includes reacquiring the task mutex.
The worker was sampled Running 126 times out of 127 in the wider interval.
There are no interior mutex timestamps or instruction samples. Assigning
the whole interval to contention, execution or a scheduler stall would
overstate the evidence.

### Claimed job bodies and the barrier

Every body lasting at least 1 ms is below. The per-name value is the
whole profiler entry associated with that tick, potentially including
other wrappers and late publications.

<!-- ownership:bodies -->
| Tick | Job | Name | Owner | Wrapper | Body | Timer | Name this flush | Owner reads | Main reads |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 209 | 8398 | FindCollisions | 6 | 6 | 1950.1 | 1952 | 2140 | 81 / 81 / 0 / 0 / 0 / 0 | 81 / 8 / 73 / 0 / 0 / 0 |
| 253 | 10244 | FinalizeIslands | 0 | 6 | 1930.6 | 0 | 0 | 80 / 80 / 0 / 0 / 0 / 0 | 80 / 80 / 0 / 0 / 0 / 0 |
| 407 | 16863 | FindCollisions | 0 | 5 | 3363.3 | 0 | 88 | 137 / 137 / 0 / 0 / 0 / 0 | 137 / 137 / 0 / 0 / 0 / 0 |
| 606 | 25532 | FindCollisions | 6 | 6 | 2636.7 | 2639 | 2741 | 108 / 108 / 0 / 0 / 0 / 0 | 108 / 3 / 104 / 0 / 1 / 0 |
| 641 | 27085 | SolveVelocityConstraints | 11 | 11 | 1300.7 | 1301 | 1307 | 55 / 55 / 0 / 0 / 0 / 0 | 54 / 0 / 53 / 1 / 0 / 0 |
| 691 | 29200 | DetermineActiveConstraints | 8 | 8 | 2687 | 2689 | 2690 | 112 / 112 / 0 / 0 / 0 / 0 | 112 / 1 / 111 / 0 / 0 / 0 |
| 833 | 35284 | FindCollisions | 0 | 12 | 2371.2 | 0 | 466 | 99 / 98 / 0 / 0 / 1 / 0 | 99 / 98 / 0 / 0 / 1 / 0 |
| 863 | 36654 | SolveVelocityConstraints | 0 | 6 | 1448.8 | 0 | 90 | 60 / 60 / 0 / 0 / 0 / 0 | 60 / 60 / 0 / 0 / 0 / 0 |
| 877 | 37282 | UpdateBroadPhasePrepare | 0 | 8 | 1784.7 | 0 | 0 | 74 / 73 / 0 / 0 / 1 / 0 | 74 / 73 / 0 / 0 / 1 / 0 |
| 971 | 41396 | DetermineActiveConstraints | 0 | 5 | 2224 | 0 | 0 | 92 / 2 / 90 / 0 / 0 / 0 | 92 / 2 / 90 / 0 / 0 / 0 |
<!-- /ownership -->

On C407, main executes job 16863 from 1,728.1 to 5,091.4. Worker 5
enters the wrapper at 1,732.8 and already marks the pool task done at
1,736.6. Main is sampled Running 137 times in the claimed interval.
A completed duplicate task does not imply completion of the job body.

Every individual barrier semaphore call of at least 1 ms follows.
With body is its overlap with the **union** of worker bodies. Job
identifies the single largest overlap. Signals count recorded job
signal returns in the call. After last is the time to main return
from the last such mark. These signals have no unique permit-to-wait
mapping. Other permits or previously available permits are possible.

<!-- ownership:calls -->
| Tick | Permits | Acquire | With body | Job | Largest intersection | Signals | After last | Main reads |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 209 | 1 | 1784.3 | 1778.9 | 8398 | 1756.1 | 7 | 5.1 | 74 / 1 / 73 / 0 / 0 / 0 |
| 606 | 1 | 2567.9 | 2543 | 25532 | 2507.3 | 5 | 0.1 | 104 / 0 / 104 / 0 / 0 / 0 |
| 641 | 1 | 1278.3 | 1275.9 | 27085 | 1273.5 | 2 | 1.6 | 53 / 0 / 53 / 0 / 0 / 0 |
| 691 | 1 | 2713.8 | 2708 | 29200 | 2669.6 | 20 | 1.9 | 113 / 0 / 111 / 0 / 2 / 0 |
| 703 | 1 | 1289.1 | 103.5 | 29697 | 44.7 | 38 | 1177 | 53 / 0 / 0 / 0 / 53 / 0 |
| 813 | 1 | 2794.9 | 207.6 | 34391 | 115.4 | 20 | 2578.9 | 0 / 0 / 0 / 0 / 0 / 0 |
<!-- /ownership -->

On C606 the main lookup is Waiting on all 104 interior readings of
the long call. Worker 6 is Running on all 108 readings inside job
25532. The 2,507.3 µs common interval localizes the dependency to
concurrent work. The exact permit consumed and CPU service remain
unknown. C691 shows a similar overlap for a different job type.

### Nested submission and backlog

For all submissions taking at least 500 µs to reach queue insertion,
find the enclosing job on the actual submitter. The
[submission path](https://github.com/godotengine/godot/blob/4.7.2-stable/core/object/worker_thread_pool.cpp#L233-L262)
includes task management and synchronization. The interval ends just
after insertion. The subsequent time to return is separate.

<!-- ownership:submissions -->
| Tick | Job | Task | Name | Submitter | Owner | Enclosing job | Enclosing body | Body | Before insertion | Then to return | Submitter reads |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 218 | 8750 | 8751 | BuildIslandsFromConstraints | 0 | 4 | 8753 | DetermineActiveConstraints | 681.5 | 677.4 | 1.4 | 29 / 1 / 0 / 0 / 28 / 0 |
| 253 | 10256 | 10256 | SolveVelocityConstraints | 0 | 9 | 10244 | FinalizeIslands | 1930.6 | 1911.8 | 0.9 | 80 / 80 / 0 / 0 / 0 / 0 |
| 294 | 11973 | 11973 | SolveVelocityConstraints | 0 | 4 | 11966 | FinalizeIslands | 739.4 | 721 | 1.4 | 30 / 0 / 30 / 0 / 0 / 0 |
| 824 | 34885 | 34886 | BuildIslandsFromConstraints | 0 | 6 | 34889 | DetermineActiveConstraints | 693 | 683.7 | 0.8 | 28 / 0 / 0 / 0 / 28 / 0 |
| 906 | 38573 | 38575 | BuildIslandsFromConstraints | 0 | 12 | 38577 | DetermineActiveConstraints | 642.3 | 637.7 | 1.3 | 0 / 0 / 0 / 0 / 0 / 0 |
| 971 | 41392 | 41394 | BuildIslandsFromConstraints | 0 | 7 | 41396 | DetermineActiveConstraints | 2224 | 2191.1 | 14.4 | 91 / 1 / 90 / 0 / 0 / 0 |
<!-- /ownership -->

At C971, 90 of 91 main observations are Waiting while submitting job
41392 inside job 41396. At C253 all 80 are Running during a similarly
long submission. Neither is the duration of solving the submitted
job. Do not add a nested submission again to its enclosing body.

Here are all birth ticks outside the controls with at least one pool
completion in a later tick. This is a narrower criterion than passing
the 3D return within the same tick.

<!-- ownership:carried -->
| Born | Still open | Main wins | Last task by job | Max queue | Max dispatch to wrapper | Done by | Joined by | 3D wall |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 50 | 1 | 1 | 1708 | 3.9 | 1941.3 | 51 | 51 | 155.4 |
| 360 | 43 | 43 | 14873 | 3787.7 | 3.1 | 361 | 361 | 183.7 |
| 381 | 1 | 1 | 15762 | 6.9 | 697.4 | 382 | 382 | 289.8 |
| 553 | 1 | 1 | 23261 | 0.7 | 3769.2 | 555 | 555 | 115.8 |
<!-- /ownership -->

At C360 all 43 bodies were won by main, 3D ended in 183.7 µs and the
last pool completion came in C361. C553's outstanding task lasted to
555. Keep the original ticket until both completion and reclamation
can be verified. No delayed pool record justifies moving due gameplay
work past its deadline.

<details><summary>All intervals and ownership by job name</summary>

Counts are per event. Nonempty and zero-duration records both enter
these distributions. Percentiles use nearest rank. Intervals for
jobs follow their birth cohort. A wait or join contributes to the
main step in which it actually ran. Wrapper to lock request includes
the attempt to execute. The unlock bracket sits outside the interval
from lock entry to the pre-unlock mark. Signal brackets the Jolt
completion notification. Sums by name describe work on different
lanes and may overlap in wall time.

<!-- ownership:intervals -->
| Interval | N | ≥100 µs | p50 / p95 / p99 / max | Birth tick | Job | Name | Worker | Winner |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| post to queue | 42164 | 42 | 0.2 / 4.4 / 12.8 / 2191.1 | Outside971 | 41392 | BuildIslandsFromConstraints | 7 | 7 |
| in queue | 42164 | 196 | 4.8 / 27.4 / 52.5 / 3787.7 | Outside360 | 14832 | UpdateBroadPhasePrepare | 4 | 0 |
| dequeue to wrapper | 42164 | 45 | 0.4 / 6.9 / 23.8 / 3769.2 | Outside553 | 23261 | PreIntegrateVelocity | 7 | 0 |
| wrapper to lock request | 42164 | 275 | 0.4 / 31.3 / 88.4 / 2690.7 | Outside691 | 29200 | DetermineActiveConstraints | 8 | 8 |
| lock acquire | 42164 | 7 | 0.1 / 0.3 / 0.6 / 124.7 | Outside271 | 11017 | PostIntegrateVelocity | 2 | 0 |
| lock held | 42164 | 2 | 0.1 / 0.3 / 0.9 / 123.7 | Outside271 | 11015 | PreIntegrateVelocity | 12 | 0 |
| unlock | 42164 | 0 | 0 / 0.1 / 0.2 / 31.6 | Outside576 | 24236 | ContactRemovedCallbacks | 5 | 5 |
| release ref | 42164 | 1 | 0 / 0.1 / 0.2 / 142.7 | Outside74 | 2712 | SolvePositionConstraints | 7 | 7 |
| release to done | 42164 | 56 | 0.1 / 7.6 / 25.6 / 3055.7 | Outside314 | 12851 | SolvePositionConstraints | 1 | 1 |
| worker body | 25881 | 262 | 0.5 / 48 / 100.5 / 2687 | Outside691 | 29200 | DetermineActiveConstraints | 8 | 8 |
| signal | 41130 | 13 | 0.1 / 0.7 / 1.8 / 500.2 | Outside455 | 18999 | SolvePositionConstraints | 10 | 10 |
| quick join | 41939 | 5 | 0.1 / 0.3 / 1.4 / 384.8 | Outside607 | 25574 | UpdateBroadPhaseFinalize | 8 | 8 |
| main body | 16283 | 122 | 0.3 / 33.8 / 91.4 / 3363.3 | Outside407 | 16863 | FindCollisions | 5 | 0 |
| acquire | 5428 | 95 | 0.1 / 64.8 / 137 / 2794.9 | Outside813 | – | Barrier | – | 0 |
| join semaphore | 225 | 13 | 2.9 / 113.9 / 1813.6 / 2968.4 | Outside314 | 12851 | SolvePositionConstraints | 1 | 1 |
| after notify | 225 | 3 | 0.5 / 27.6 / 126 / 140.3 | Outside161 | 6356 | SolveVelocityConstraints | 1 | 1 |
<!-- /ownership -->

<!-- ownership:names -->
| Name | Jobs | Main | Pool | Posted | Duplicate wrappers | Main body sum | Pool body sum | Max body | Timer sum | Duplicate timer sum |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| FindCollisions | 2467 | 886 | 1581 | 2467 | 886 | 37424.9 | 79340.1 | 3363.3 | 81356 | 59 |
| SolveVelocityConstraints | 11724 | 3604 | 8120 | 11724 | 3604 | 16313.2 | 30969.7 | 1448.8 | 33679 | 197 |
| SolvePositionConstraints | 11724 | 4482 | 7242 | 11724 | 4482 | 5956.5 | 32017.5 | 583.9 | 35144 | 254 |
| FinalizeIslands | 977 | 442 | 535 | 977 | 442 | 15033 | 15637.9 | 1930.6 | 16091 | 30 |
| UpdateBroadPhasePrepare | 977 | 372 | 605 | 977 | 372 | 8512.5 | 18336.9 | 1784.7 | 18842 | 100 |
| DetermineActiveConstraints | 3532 | 1891 | 1641 | 3532 | 1891 | 13226.4 | 12620.7 | 2687 | 13951 | 300 |
| ResolveCCDContacts | 977 | 730 | 247 | 977 | 730 | 13396.6 | 3927.4 | 655.9 | 4190 | 55 |
| ApplyGravity | 977 | 176 | 801 | 977 | 176 | 1483.1 | 2875.3 | 363 | 3471 | 39 |
| PostIntegrateVelocity | 977 | 617 | 360 | 977 | 617 | 2200.9 | 1394.4 | 127.4 | 1524 | 33 |
| BodySetIslandIndex | 977 | 472 | 505 | 977 | 472 | 611.7 | 2911.8 | 441.9 | 3238 | 22 |
| IntegrateVelocity | 977 | 555 | 422 | 977 | 555 | 1876.4 | 1421.8 | 130 | 1987 | 26 |
| BuildIslandsFromConstraints | 977 | 326 | 651 | 977 | 326 | 577.4 | 2630.5 | 150.2 | 2938 | 21 |
| ContactRemovedCallbacks | 977 | 150 | 827 | 977 | 150 | 502.1 | 2384.3 | 112 | 2648 | 5 |
| SetupVelocityConstraints | 993 | 241 | 752 | 993 | 241 | 474.5 | 2290.1 | 95.6 | 2612 | 10 |
| PreIntegrateVelocity | 977 | 521 | 456 | 977 | 521 | 1543.1 | 1105.8 | 144.6 | 1225 | 28 |
| UpdateBroadPhaseFinalize | 977 | 412 | 565 | 977 | 412 | 160.1 | 291.8 | 31.6 | 575 | 28 |
| SoftBodyPrepare | 977 | 406 | 571 | 977 | 406 | 148 | 219.9 | 4.2 | 390 | 14 |
<!-- /ownership -->

</details>

## Scheduler evidence and blind spots

The additional observer queried **only its own process** on this
Windows 10 x64 build (19045). It held limited query handles to main
and the twelve pool participants. There was no elevation or machine
wide event trace. The optional [native thread query](https://learn.microsoft.com/en-us/windows/win32/api/winternl/nf-winternl-ntqueryinformationthread)
can change between Windows versions. The collector resolved it at
runtime and checked [information class 40](https://ntdoc.m417z.com/threadinfoclass),
the 80-byte result, status, process and thread identities and monotone
switch counts. The decoder preserves [thread states](https://ntdoc.m417z.com/kthread_state)
and raw [wait reasons](https://ntdoc.m417z.com/kwait_reason) only
while Waiting. Treat them as observations of this build.

The target interval between sweep starts was 120 µs in the early
part of a tick and 24 µs from late nodes to the process signal.
Known-work trials use the fast rate. The sampler uses one additional
thread, including a busy wait between sweeps. It can affect the
very schedule being measured. No comparison pair ran to quantify
that cost. A Running lookup gives no instruction, cycle rate, CPU
service duration or guarantee that the thread kept running.

### Waiting and execution within the same call

<!-- ownership:simultaneous -->
| Run | Armed | Sweeps | No sweep | Censored | Main waiting | Same body | Running | Ready | Standby | Waiting |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Outside | 981 | 77175 | 8 | 0 | 2246 | 2092 | 2037 | 2 | 45 | 7 |
<!-- /ownership -->

Of 2,246 observations of main Waiting inside a barrier semaphore
call, 2,092 have a worker observation from the same sweep with **both**
query intervals wholly inside that call and that worker's claimed
body. Of these 2,037 include a Running worker. Multiple workers can
supply different states in one sweep. Columns can overlap. Eight
selected steps had no complete sweep.

### From Waiting to Ready to execution

Count only adjacent observations inside a single wait. Require Waiting,
then at least one Ready lookup at the same switch count, then Running
with exactly one increment or the caller's own measured return. Each
lookup must take at most 24 µs. Adjacent starts and the final gap to
a return must be at most 48 µs. The table gives the longest observed
Ready separation for each call class. Times are relative to actor
service entry. Envelope runs from the start of the Waiting query to
the end of the Running query or the actual return.

<!-- ownership:wakes -->
| Run | Wait | Calls | Sequences | Tick | Wall | Reason | Waiting start | First Ready end | Last Ready start | Next | Source | Ready reads | Separation | Envelope |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Outside | acquire | 5428 | 94 | 818 | 157.3 | 6 | 1792 | 1816.2 | 1936 | 1949 | Return | 6 | 119.8 | 157 |
| Outside | join semaphore | 225 | 0 | – | – | – | – | – | – | – | – | – | – | – |
<!-- /ownership -->

In C818 six Ready readings have 119.8 µs between the end of the first
and the start of the last, inside a 157.3 µs call. The count of 94
is sequences, not an estimate of all wakeups. No task semaphore wait
met this sequence rule. Short transitions may be invisible.

The following table covers every call of at least 1 ms and shorter
calls with repeated Ready observations at least 100 µs apart. In and
Out are main timestamps. Signal is the last observed Jolt signal end
inside an acquire, or the pre-post marker of the exact task on a
join. Later state counts require the whole lookup to follow the mark
and precede return. Switch change spans the flanking queries and can
include events outside the call. A dash means no usable endpoint.

<!-- ownership:edges -->
| Tick | Call | Previous end | In | Job | Signal | Out | Next start | Switch change | Interior | Later Ready | Later Standby |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 19 | join semaphore | 1459.6 | 1477.3 | 400 | 3281.5 | 3290.9 | – | – | 76 | 0 | 0 |
| 209 | acquire | 2626.8 | 2634.8 | 8373 | 4414 | 4419.1 | 4428.8 | 1 | 74 | 0 | 0 |
| 314 | join semaphore | 3017.9 | 3035 | 12851 | 5989.2 | 6003.4 | 6021.1 | 1 | 124 | 0 | 0 |
| 458 | acquire | 1859.6 | 1866.5 | 19134 | 2002.7 | 2034 | 2051.4 | 2 | 7 | 2 | 0 |
| 490 | join semaphore | 1480.1 | 1500.7 | 20486 | 3639 | 3644.5 | 3664 | 2 | 90 | 0 | 1 |
| 600 | acquire | 2360.7 | 2365.9 | 25279 | 2529.2 | 2552.2 | 2552.3 | 1 | 7 | 0 | 0 |
| 601 | acquire | 2337.8 | 2342.6 | 25312 | 2460.6 | 2488.3 | 2505.2 | 1 | 6 | 1 | 0 |
| 606 | acquire | 2116.2 | 2122.6 | 25546 | 4690.4 | 4690.5 | 4733.4 | 2 | 104 | 0 | 0 |
| 616 | acquire | 1805.9 | 1812.6 | 25983 | 1824.4 | 1944.8 | 1962.9 | 2 | 5 | 5 | 0 |
| 641 | acquire | 1854.1 | 1857.5 | 27096 | 3134.2 | 3135.8 | 3149.7 | 3 | 53 | 0 | 0 |
| 691 | acquire | 1482.1 | 1498.3 | 29204 | 4210.2 | 4212.1 | 4225.4 | 2 | 113 | 0 | 0 |
| 703 | acquire | 1904.2 | 1908.8 | 29737 | 2020.9 | 3197.9 | 3200 | 2 | 53 | 0 | 49 |
| 813 | acquire | 3288.3 | 3891.5 | 34417 | 4107.5 | 6686.4 | 6725.3 | 4 | 0 | 0 | 0 |
| 818 | acquire | 1768.2 | 1791.7 | 34646 | 1928.6 | 1949 | 1960 | 2 | 7 | 1 | 0 |
| 874 | acquire | 4320.7 | 4338 | 37188 | 4471.8 | 4474.4 | 4488.3 | 2 | 6 | 0 | 0 |
| 911 | acquire | 1748.6 | 1769.7 | 38829 | 1886.3 | 1930.6 | 1944.2 | 2 | 7 | 2 | 0 |
| 1002 | acquire | 1656.9 | 1675.4 | 42761 | 1699.7 | 1809.2 | 1824.6 | 2 | 6 | 5 | 0 |
<!-- /ownership -->

C703 has 53 Standby readings including 49 after the last signal.
Standby is distinct from Ready and Waiting. On C813 the last preceding
read ended at 3,288.3 and the next started at 6,725.3. All 2,794.9 µs
of the call fall in that gap. Four dispatch count changes across the
flanking readings cannot determine what happened inside the call.

<details><summary>Coverage and repeated observations</summary>

N counts positive-width brackets, so 4,753 of 5,428 acquires enter
this table. Seen requires one complete query. Coverage for calls
of at least 100 µs requires two. The main acquire coverage is 84/95
and task semaphore coverage 13/13. A job that crosses a tick can
supply separate pieces only within observed windows. No joining
of unobserved gaps. Nested categories reuse the same observations.

Repeated readings must agree on state, reason and switch count.
Each query is at most 24 µs wide and each adjacent pair starts
within 48 µs. Longest reports separation from first end to last
start. It never credits continuous residence. The second table
shows the longest qualifying Waiting and Ready separation per
category at 100 µs or more, and the same check for Running within
a worker body or a timing lock request.

<!-- ownership:coverage -->
| Run | Span | N | Seen | ≥100 µs covered | Reads | Running | Waiting | Ready | Standby | Other | Longest Waiting / Ready / Running |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Outside | project | 981 | 964 | 957/977 | 53515 | 53267 | 0 | 223 | 19 | 6 | – / 747.7 / 5800.3 |
| Outside | scene | 981 | 924 | 916/977 | 11264 | 11238 | 0 | 22 | 4 | 0 | – / 71.3 / 2904.7 |
| Outside | disposal | 981 | 523 | 6/6 | 605 | 602 | 0 | 1 | 2 | 0 | – / – / 479.7 |
| Outside | window | 981 | 923 | 914/973 | 11365 | 7164 | 2839 | 766 | 560 | 36 | 2907.2 / 143.5 / 2327.8 |
| Outside | step_3d | 981 | 923 | 907/967 | 10868 | 6667 | 2839 | 766 | 560 | 36 | 2907.2 / 143.5 / 2327.8 |
| Outside | tail | 980 | 14 | 0/0 | 14 | 14 | 0 | 0 | 0 | 0 | – / – / – |
| Outside | transition | 979 | 7 | 0/0 | 7 | 7 | 0 | 0 | 0 | 0 | – / – / – |
| Outside | entry | 614 | 0 | 0/0 | 0 | 0 | 0 | 0 | 0 | 0 | – / – / – |
| Outside | process | 981 | 164 | 3/7 | 272 | 272 | 0 | 0 | 0 | 0 | – / – / 1775.7 |
| Outside | post-step | 981 | 221 | 2/3 | 371 | 348 | 0 | 0 | 17 | 6 | – / – / 1559.8 |
| Outside | step_2d | 978 | 4 | 2/2 | 50 | 50 | 0 | 0 | 0 | 0 | – / – / 1007.8 |
| Outside | acquire | 4753 | 1597 | 84/95 | 3453 | 203 | 2246 | 580 | 410 | 14 | 2647.3 / 143.5 / 23.6 |
| Outside | quick join | 39989 | 93 | 2/5 | 115 | 107 | 0 | 1 | 5 | 2 | – / – / 359.7 |
| Outside | worker body | 24667 | 3931 | 228/262 | 7566 | 7428 | 17 | 41 | 57 | 23 | 117.6 / 47.7 / 2532.9 |
| Outside | main body | 13397 | 2335 | 107/122 | 4366 | 3963 | 179 | 118 | 96 | 10 | 2135.9 / 71.8 / 2279.7 |
| Outside | lock held | 34858 | 50 | 0/1 | 50 | 47 | 0 | 2 | 1 | 0 | – / – / – |
| Outside | release to done | 33101 | 2156 | 49/56 | 3038 | 2768 | 148 | 77 | 42 | 3 | 695.6 / 81.7 / 3003.4 |
| Outside | lock acquire | 27439 | 32 | 0/1 | 33 | 30 | 0 | 3 | 0 | 0 | – / 22.6 / – |
| Outside | join semaphore | 225 | 75 | 13/13 | 485 | 42 | 413 | 4 | 26 | 0 | 2907.2 / – / 23.7 |
| Outside | after notify | 225 | 28 | 1/3 | 37 | 5 | 3 | 3 | 26 | 0 | – / – / – |
<!-- /ownership -->

<!-- ownership:states -->
| Run | Tick | Span | Lane | Job | State | Reason | N | First end | Last start | Separation |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Outside | 361 | project | 0 | – | Ready | – | 31 | 6005.6 | 6753.3 | 747.7 |
| Outside | 314 | window | 0 | – | Waiting | 37 | 122 | 3065.9 | 5973.1 | 2907.2 |
| Outside | 600 | window | 0 | – | Ready | – | 7 | 2384.7 | 2528.2 | 143.5 |
| Outside | 314 | step_3d | 0 | – | Waiting | 37 | 122 | 3065.9 | 5973.1 | 2907.2 |
| Outside | 600 | step_3d | 0 | – | Ready | – | 7 | 2384.7 | 2528.2 | 143.5 |
| Outside | 691 | acquire | 0 | – | Waiting | 6 | 111 | 1506.1 | 4153.4 | 2647.3 |
| Outside | 600 | acquire | 0 | – | Ready | – | 7 | 2384.7 | 2528.2 | 143.5 |
| Outside | 861 | worker body | 6 | 36558 | Waiting | 37 | 6 | 2575.4 | 2693 | 117.6 |
| Outside | 606 | worker body | 6 | 25532 | Running | – | 106 | 2071.3 | 4604.2 | 2532.9 |
| Outside | 971 | main body | 0 | 41396 | Waiting | 37 | 90 | 2138 | 4273.9 | 2135.9 |
| Outside | 294 | release to done | 2 | 11957 | Waiting | 37 | 30 | 1710.1 | 2405.7 | 695.6 |
| Outside | 314 | join semaphore | 0 | 12851 | Waiting | 37 | 122 | 3065.9 | 5973.1 | 2907.2 |
<!-- /ownership -->

</details>

## Scene completion and server boundaries

The following rows select the maximum of each named span outside
the controls. They identify different ticks. C374's late node peak
comes before the recorded deferred flush and deletion queue. C664
peaks during transform notifications. C814 has 2,673.4 µs after a
347.4 µs Jolt update. C797 has a 1,016.5 µs 2D call despite zero in
the narrower 2D profiler. This is time between call boundaries,
without evidence that a specific algorithm used that much CPU.

<!-- ownership:peaks -->
| Span | Tick | Position | Wall | Full | Main reads |
| --- | --- | --- | --- | --- | --- |
| late | 374 | fixed/359 fit | 2682.7 | 6125.4 | 112 / 112 / 0 / 0 / 0 / 0 |
| deferred | 45 | fixed/30 pose | 44.2 | 2813.6 | 2 / 2 / 0 / 0 / 0 / 0 |
| transforms | 664 | loaded/9 tick | 1920.9 | 3643 | 80 / 80 / 0 / 0 / 0 / 0 |
| dispose | 690 | cleanup/2 discard | 596.5 | 1990.8 | 25 / 24 / 0 / 1 / 0 / 0 |
| PostSolve | 814 | ordinary/109 poll | 2673.4 | 6296.3 | 110 / 109 / 0 / 0 / 1 / 0 |
| step_2d | 797 | ordinary/92 poll | 1016.5 | 3345.7 | 43 / 43 / 0 / 0 / 0 / 0 |
| transition | 513 | fixed/498 gap | 1.7 | 2620.7 | 0 / 0 / 0 / 0 / 0 / 0 |
| entry | 617 | settle/26 tick | 0.5 | 3035.1 | 0 / 0 / 0 / 0 / 0 / 0 |
<!-- /ownership -->

The disposal sentinels allow a narrower check. Interior items count
only individually bracketed deletions strictly between the two sentinel
reads. The queue includes sentinels and other costs. Sentinel cycles and
switches describe the meter interval on the row with the largest interior
sum. A lifecycle action can also cost time elsewhere. Keep a separate
budget for cancellation and retirement.

<!-- ownership:disposal -->
| Run | Action | Steps | Interior items | Interior wall p50 / p95 / max | Tick | Queue | Sentinel cycles | Switches | Max late | Max deferred |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Outside | hold | 1 | 0 | 0 / 0 / 0 | 689 | 14.5 | 19555 | 0 | 108.5 | 2.8 |
| Outside | reject_early | 1 | 1 | 19.9 / 19.9 / 19.9 | 701 | 37.4 | 73410 | 0 | 127 | 2.8 |
| Outside | discard | 2 | 2 | 284.9 / 576 / 576 | 690 | 596.5 | 1447792 | 2 | 101.7 | 2.1 |
| Outside | retire | 1 | 1 | 399.1 / 399.1 / 399.1 | 697 | 421.9 | 1026057 | 0 | 140.2 | 3.2 |
| Outside | tick | 11 | 0 | 0 / 0 / 0 | 688 | 20.8 | 28411 | 0 | 133.2 | 4 |
<!-- /ownership -->

<details><summary>Step and nested elapsed distributions</summary>

All 981 positions enter each percentile, including zeroes. A step is
`project + scene + window`. The next eight entries after window
partition scene, the following twelve partition window. PreSolve,
Solve, PostSolve, Reclaim and other_3d partition the 3D step. Solve
splits into outside_barrier and Barrier, which itself contains assist,
Acquire and barrier_other. Main job bodies are nested in assist. Quick
joins and task semaphore waits live within Reclaim. Sync is the
disjoint union of Acquire and the main task semaphore calls.

The last four rows partition Acquire by overlap in priority order.
First use claimed worker bodies. Next use still-queued work up to
dequeue or claim, then the interval from body end through signal end
on workers. Keep the rest unassigned. Lock and worker unions are
diagnostic overlaps for jobs born here and can extend outside the step.
Never add them to the enclosing wall. Maxima and percentiles are
independently selected and cannot be summed.

<!-- ownership:stages -->
| Wall span | Nonzero | p50 / p95 / p99 / max | Tick |
| --- | --- | --- | --- |
| full | 981 | 2169 / 4669.7 / 6310.6 / 12931.2 | 361 |
| prefix | 981 | 51.5 / 83.2 / 297.4 / 3642.6 | 697 |
| wider | 981 | 2225.6 / 4767.9 / 6462.7 / 13039 | 361 |
| project | 981 | 1576.7 / 3732.3 / 5484.5 / 11927.3 | 361 |
| scene | 981 | 270.6 / 413.8 / 824 / 2914 | 374 |
| window | 981 | 255.6 / 639 / 2307.2 / 3626.3 | 407 |
| late | 981 | 105.3 / 163 / 271.3 / 2682.7 | 374 |
| deferred | 981 | 2.5 / 5.6 / 17.3 / 44.2 | 45 |
| timers | 981 | 5.6 / 9 / 14.8 / 182 | 816 |
| transforms | 981 | 131 / 189.6 / 289.6 / 1920.9 | 664 |
| dispose | 981 | 13.3 / 23.1 / 44.9 / 596.5 | 690 |
| callbacks | 980 | 0.6 / 1.2 / 1.4 / 2.1 | 362 |
| navigation | 981 | 1.4 / 2.4 / 2.9 / 3.5 | 361 |
| nav_flush | 981 | 8.7 / 12.9 / 18.5 / 555.6 | 598 |
| before_3d | 981 | 2.3 / 3.5 / 5.2 / 11 | 598 |
| step_3d | 981 | 236.4 / 584.6 / 2280.8 / 3586.1 | 407 |
| end_sync_2d | 980 | 0.6 / 1.2 / 1.6 / 6.1 | 76 |
| step_2d | 978 | 0.3 / 0.5 / 0.6 / 1016.5 | 797 |
| flush | 953 | 0.2 / 0.4 / 0.6 / 4.7 | 372 |
| iteration | 978 | 0.3 / 0.6 / 0.8 / 5 | 533 |
| physics_read | 691 | 0.1 / 0.1 / 0.2 / 0.6 | 617 |
| transition | 979 | 0.3 / 0.6 / 0.8 / 1.7 | 513 |
| process_read | 603 | 0.1 / 0.1 / 0.1 / 0.6 | 617 |
| entry | 614 | 0.1 / 0.1 / 0.2 / 0.5 | 617 |
| process | 981 | 6.1 / 12 / 16.8 / 1783.4 | 277 |
| signal | 981 | 6.8 / 15.3 / 21.6 / 666.1 | 178 |
| PreSolve | 981 | 3.7 / 15.5 / 25.1 / 39 | 810 |
| Solve | 981 | 207.1 / 483.5 / 1696.3 / 3561.1 | 407 |
| PostSolve | 981 | 3 / 17.8 / 25.1 / 2673.4 | 814 |
| Reclaim | 979 | 9.1 / 43.9 / 240.9 / 2987.5 | 314 |
| other_3d | 981 | 0.8 / 1.3 / 1.7 / 6 | 695 |
| outside_barrier | 981 | 25.1 / 42.6 / 94 / 753.2 | 990 |
| Barrier | 977 | 179 / 440.8 / 1664.4 / 3534.7 | 407 |
| assist | 975 | 99.5 / 241.3 / 815.8 / 3420.6 | 407 |
| main_body | 975 | 96 / 238.9 / 788 / 3416.2 | 407 |
| Acquire | 943 | 63 / 247.9 / 795.1 / 2923.3 | 813 |
| barrier_other | 977 | 4.4 / 7.8 / 12.5 / 108.1 | 283 |
| joins | 975 | 6.7 / 40.6 / 238.7 / 2982.5 | 314 |
| quick | 975 | 6.5 / 14 / 25.2 / 391.9 | 607 |
| waits | 157 | 0 / 25.2 / 154.2 / 2968.4 | 314 |
| post_notify | 157 | 0 / 3.6 / 35.6 / 147.9 | 161 |
| sync | 963 | 67.7 / 283.5 / 1188.5 / 3204.8 | 314 |
| worker_union | 969 | 112.2 / 330.4 / 741.8 / 2846.8 | 606 |
| lock_envelope | 977 | 3.6 / 5.8 / 9 / 127.1 | 271 |
| lock_held | 977 | 5.5 / 8.7 / 12.6 / 129.2 | 271 |
| lock_acquire_overlap | 789 | 0.7 / 3 / 3.9 / 36.5 | 873 |
| acquire_body | 806 | 50.3 / 225.1 / 644.1 / 2720.8 | 691 |
| acquire_queue | 718 | 3.2 / 10.6 / 14.2 / 29.5 | 606 |
| acquire_signal | 643 | 0.1 / 1.9 / 5.8 / 147.6 | 20 |
| acquire_rest | 923 | 2.9 / 21 / 53.9 / 2580.9 | 813 |
<!-- /ownership -->

</details>

## Can the complete step fit

Count a miss only for **more than 3,000 µs** on a single step.
Compute each test from that step's own intervals with integer arithmetic
in eighths of a 100 ns counter tick. Free means remove the specified
interval once, holding all other times fixed. Eighth assumes the entire
project portion takes one eighth of its observed wall. Wider includes
the prefix. The scene and window columns test those spans in isolation.

<!-- ownership:debt -->
| Set | N | Actual | Wider | Free sync | Free 3D | Free project | Free window | Scene | Window | Eighth | Eighth free sync | Eighth free 3D | Eighth free window | Eighth wider |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| C | 996 | 188 | 201 | 154 | 129 | 9 | 125 | 0 | 6 | 12 | 6 | 1 | 1 | 16 |
| Outside | 981 | 183 | 196 | 150 | 126 | 8 | 122 | 0 | 5 | 11 | 6 | 1 | 1 | 15 |
<!-- /ownership -->

These are optimistic arithmetic checks. They assume no new coordination
cost and no change in collisions or scheduling. They do not measure a
possible speedup. With project time divided by eight, **11** outside
steps miss. Even removing sync on top leaves **six**. Removing all of
3D on top of that actor assumption still leaves **one**. At C374,
even eliminating the entire closing window leaves
`3053.9 / 8 + 2914 = 3295.7375 µs`.

### All misses with the project portion divided by eight

The largest single scene or window component is selected per row.
Margin is 3,000 minus the revised cost. The last two columns each
start from the same eighth assumption and apply only the named removal.

<!-- ownership:misses -->
| Tick | Position | Full | Project | Scene | Window | Largest | Wall | Eighth margin | Free sync margin | Free 3D margin |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 278 | fixed/263 fit | 6357.9 | 3802 | 2400 | 155.9 | late | 2182.9 | -31.1500 | 5.5500 | 106.2500 |
| 314 | fixed/299 gap | 6048.3 | 2142.7 | 401.2 | 3504.4 | step_3d | 3462.8 | -1173.4375 | 2031.3625 | 2289.3625 |
| 374 | fixed/359 fit | 6125.4 | 3053.9 | 2914 | 157.5 | late | 2682.7 | -453.2375 | -453.2375 | -314.0375 |
| 407 | fixed/392 gap | 5310.3 | 1442.3 | 241.7 | 3626.3 | step_3d | 3586.1 | -1048.2875 | -938.2875 | 2537.8125 |
| 606 | settle/15 tick | 4948 | 1555.5 | 280.8 | 3111.7 | step_3d | 3066 | -586.9375 | 2165.0625 | 2479.0625 |
| 691 | cleanup/3 tick | 4281.9 | 1195.5 | 239.1 | 2847.3 | step_3d | 2817 | -235.8375 | 2490.8625 | 2581.1625 |
| 779 | ordinary/74 fit | 6083.4 | 3253.1 | 2401.5 | 428.8 | late | 2172.9 | -236.9375 | -174.9375 | 172.3625 |
| 813 | ordinary/108 publish | 6773.8 | 3190 | 376 | 3207.8 | step_3d | 3173.6 | -982.5500 | 1940.7500 | 2191.0500 |
| 814 | ordinary/109 poll | 6296.3 | 2914.8 | 302 | 3079.5 | step_3d | 3041.7 | -745.8500 | -571.0500 | 2295.8500 |
| 833 | ordinary/128 configure | 5685 | 2775.3 | 292 | 2617.7 | step_3d | 2587.1 | -256.6125 | -180.2125 | 2330.4875 |
| 863 | ordinary/158 configure | 5505 | 2484.3 | 313.9 | 2706.8 | step_3d | 2662.2 | -331.2375 | -153.6375 | 2330.9625 |
<!-- /ownership -->

These are the corresponding same-step server measurements. Switches
and main cycles bracket the full window. Pool cycles use the surrounding
thread scans. With worker body is the union inside Acquire. The
subcolumns overlap and do not form another cost total.

<!-- ownership:physics -->
| Tick | 3D | Update | Main bodies | Acquire | With worker body | Reclaim | Join waits | Post | 2D | Transition | Switches | Main cycles | Pool cycles |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 278 | 137.4 | 126.4 | 56.9 | 36.7 | 26.2 | 6.5 | 0 | 0.9 | 0.4 | 0.5 | 3 | 311858 | 1579583 |
| 314 | 3462.8 | 446.1 | 146.1 | 236.4 | 220.2 | 2987.5 | 2968.4 | 22.1 | 0.4 | 0.7 | 7 | 863338 | 5042813 |
| 374 | 139.2 | 124.3 | 89.1 | 0 | 0 | 10 | 0 | 1 | 0.4 | 0.6 | 0 | 393512 | 1856434 |
| 407 | 3586.1 | 3561.1 | 3416.2 | 110 | 101.7 | 9.7 | 0 | 10.7 | 0.4 | 0.6 | 5 | 665265 | 1768878 |
| 606 | 3066 | 3027.9 | 178.1 | 2752 | 2716.7 | 10.4 | 0 | 22.1 | 0.5 | 0.8 | 10 | 743182 | 2009682 |
| 691 | 2817 | 2801.9 | 47.5 | 2726.7 | 2720.8 | 12 | 0 | 0.4 | 0.2 | 0.2 | 3 | 310081 | 1879055 |
| 779 | 409.3 | 362.2 | 265.5 | 62 | 56.1 | 7.7 | 0 | 16.7 | 0.4 | 0.4 | 7 | 881318 | 2626487 |
| 813 | 3173.6 | 3119.2 | 145.6 | 2923.3 | 331.3 | 11.9 | 0 | 34 | 0.4 | 0.5 | 4 | 745584 | 5410065 |
| 814 | 3041.7 | 347.4 | 137.2 | 174.8 | 169.9 | 13.3 | 0 | 2673.4 | 0.4 | 0.6 | 5 | 680566 | 2936642 |
| 833 | 2587.1 | 2566.2 | 2450.7 | 76.4 | 69.9 | 7.4 | 0 | 7.9 | 0.5 | 0.5 | 5 | 609035 | 3456579 |
| 863 | 2662.2 | 1696.3 | 1479.3 | 177.6 | 171.7 | 12.8 | 0 | 944.6 | 0.5 | 0.7 | 6 | 652532 | 2684581 |
<!-- /ownership -->

## Return condition

**End this investigation here.** One private build and one calibration
were used. No paired observations, second attempt, new gameplay benchmark
or promotion. The old [three overruns](RUNTIME_SIMULATION_DESIGN.md#return-to-the-three-original-overruns)
remain open. Settlement 1990 needs activation through first contacts.
Settlement 2360 needs its server dependency and handoff. Apartments
3010 needs pending cancellation separated from scene work and actual
retirement. Keep settlement 2170 and apartments 2530 in scope as well.
None of those ticks was rerun here.

Retain the [ordered step design](RUNTIME_SIMULATION_DESIGN.md). The
following constraints narrow any future proposal. They do not authorize
a new build or imply that a candidate exists.

1. **Verify equivalence first.** Localize the first differing actor
   block to a tick, body and state field using ordered input, contact,
   animation and publication records. Require matching outcomes and
   measured work on the intended engine. A shared revision is insufficient.
2. **Track the winning body separately from the pool task.** Store
   bounded tickets with generation, due tick, dependencies, winner,
   completion and remaining references. Publish results in the required
   order. Prove a safe retirement boundary for every task and retain
   storage until all accesses finish. Account for the oldest pending
   task, queue capacity, overflow, reclamation and catch-up on the
   actual tick. A duplicate wrapper can finish before or after its body.
   Skipping a join or recycling storage early is unsafe.
3. **Account for submission, waiting and instrumentation.** Separate
   queue insertion, worker wake, claim, dependency signal, return,
   reference release, completion and notification. Test whether
   redundant submissions can be avoided without losing progress.
   Optional counters should accumulate per lane with a bounded merge.
   Require an observer cost check and job-lifetime controls that span
   ticks. A subsequent evidence plan needs a known wake witness and
   explicit gaps, or precise switch/ready events with verified coverage.
   No assumed savings from spinlock removal or worker-count tuning.
4. **Budget the whole path.** Preserve ordered actor and collision work,
   late nodes, transform notifications, cancellation, destruction,
   server pre/post work, 2D, handoff and every due step. No transfer of
   work into an uncharged frame. Require stable clocks and a concrete
   cost bound for the [existing whole-step gate](RUNTIME_SIMULATION_DESIGN.md#what-would-justify-the-last-attempt)
   before attempt two. Both reference routes still need every step
   within 3 ms, unchanged outcomes and the existing regression checks.

## Follow-up on actor identity and control coverage

The [bounded follow-up](RUNTIME_ACTOR_DIVERGENCE.md) reproduced the
first differing position before motion, then a different rotation basis
from the same yaw. Counting complete reads across each task's delay
recovers control 2. Control 3 still fails in both traces. The historical
tables above retain the original birth-tick decision. No observation
pair or M2 comparison followed.

## Reproduction

From `TerraForest`, run the [offline verifier](../tools/analyze_engine_job_clock.py)
with the [binary decoder](../tools/engine_job_records.py). These commands
read retained evidence. They never start the game or alter machine
settings. The full check requires the local receipts and retained chunks
including the older controls. The unit tests use constructed records.

```powershell
py -3 -B tools/analyze_engine_job_clock.py check
py -3 -B tools/analyze_engine_job_clock.py inspect C --tick 314 --job 12851 --reads
py -3 -B tools/analyze_engine_job_clock.py inspect C --tick 407 --job 16863
py -3 -B tools/analyze_engine_job_clock.py inspect C --tick 971 --reads
py -3 -B tools/analyze_engine_job_clock.py inspect C --tick -1
py -3 -B tools/analyze_engine_job_clock.py lock --reads
py -3 -B tools/test_analyze_engine_job_clock.py
```

`inspect` uses **100 ns ticks**, with zero at the first service read.
A negative timestamp precedes that read. A job can extend beyond
the selected step. Omit the job filter to see other relevant tickets.
Ticks −1 through −3 are the known controls, zero at spin entry.
`lock` follows eight ticks from the third injected delay's start.
For a scheduler lookup subtract width from end to get start.
`report` emits the 29 tables. `check` verifies every table, the
input and output checks, the clock constraints and the rejection.
A successful check reproduces the stop decision.

### Private build and retention

* External [4.7.2-stable source](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable),
  archive SHA-256 `a18ce0ccec3ecc40b0dd6c4f5132ca934e9fb7c2979717940ff32aee1eb35481`.
  [Godot MIT and component terms](https://godotengine.org/license/),
  [existing scope](LICENSE_INVENTORY.md). External [SCons 4.11.1](https://pypi.org/project/SCons/4.11.1/)
  (MIT) and [llvm-mingw 20261215](https://github.com/mstorsjo/llvm-mingw/releases/tag/20261215)
  (x86-64 UCRT, individual upstream licenses). No third-party code,
  compiler, linked runtime or modified executable enters the project.
  New original analysis code is 0BSD. This report is CC0-1.0.
* One isolated Windows x64 editor build with speed optimization,
  static C++ runtime, no LTO or debug symbols, console subsystem,
  D3D12 off and three compile jobs. The build resumed after adding
  the missing standard library include in the private xatlas source.
  The marker record pins eight probed engine sources, two local
  observer files and that include adjustment. The retained build
  record contains the exact commands, input hashes and receipts.
  Executable SHA-256 `afa23c260f382d8d0d3592a990f65d707011316bd616256544d584a3a0adf6a9`.
* The existing protected fixture ran with `--fixed-calibration`,
  `--fixed-jobs`, `--server-brackets` and `--engine-job-clock=C`.
  The receipt pins the complete launch and fixed inputs. Raw trace
  SHA-256 `2ec9f7ce44553e4d419c40a91e7c3b2efb7528aed2f746648106fb6368a6b84c`.
  The 19,933,068 bytes are retained under the receipt's
  [ownership manifest](../reports/checks/20261216T105903128301Z/ownership.archive.json).
* The maintainer allowed **one** temporary 4 GiB external workspace.
  The regular storage limits did not change. The raw trace reservation
  was 90 MiB within that allowance, with 7 MiB planned for check output.
  After exit, retain the [build and gate records](../reports/retained_artifacts/m2-engine-ownership-20261216.archive.json)
  and the trace using [receipt-owned storage](DEVELOPMENT_RETENTION.md).
  The isolated tree was checked twice against its inventory and removed
  (27,735 files, 1,895,583,234 bytes). No executable remains from this
  build. The local collection sources stay disabled and uncommitted.
  Reproducing the analysis needs no build or fresh capture.
