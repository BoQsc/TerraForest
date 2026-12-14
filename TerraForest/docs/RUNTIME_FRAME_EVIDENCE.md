<!-- SPDX-License-Identifier: CC0-1.0 -->
# What went over budget in Wild Forest

14 December 2026 · [Runtime architecture plan](RUNTIME_FRAME_PLAN.md)

## Testing the 100 FPS design

**The apartment street sustained over 100 FPS on average and still missed
61 FPS on 34 frames. The settlement needs a lower steady cost as well.**
The two routes call for different first experiments.

These are new runs in the main checkout at `8782cc13` with local work
present. Use the measured source identity for each run. The accepted
recordings used the existing Wild Forest save, read-only, on the
[i5-12450H and RTX 4050 Laptop](HARDWARE_BASELINE.md). They ran the
Godot 4.7.2 Steam debug build at 1920 × 1080, 1× Forward+, on an
isolated 60 Hz desktop. The experimental lamp and canopy switches
were off. The local structures
binary was present. No build, export, settings change or world copy was
needed. This is a workload study without a candidate speedup claim.

### Uncapped sprints

Both six-leg sprints passed coverage, unmodified source, save and runtime
isolation checks with streamed occlusion off. Runtime source SHA-256
prefix `a80bfe993b08`, save `05d88273c8ee`. Raw timing prefixes
`fb50f47cae06` and `77e72b7f94e2`. Each row includes every interval.

| Route and receipt | Metres / frames | Mean / slowest 60 FPS | p95 / p99 / worst ms | Over 10 ms / reserve / 61 FPS | Longest run over 10 ms / 61 FPS |
|---|---:|---:|---:|---:|---:|
| [Settlement](../reports/checks/20261214T145213112413Z/run.json) | 122.57 / 2,300 | 76.58 / 59.89 | 17.876 / 22.313 / 30.955 | 1,840 / 1,204 / 219 | 49 / 9 |
| [Apartment frontage](../reports/checks/20261214T145422933420Z/run.json) | 308.62 / 3,468 | 115.52 / 86.21 | 13.214 / 16.101 / 28.195 | 1,110 / 182 / 34 | 12 / 3 |

**Neither route has a proven content allowance.** The settlement median
of 13.197 ms already exceeds the 13.1148 ms reserve threshold. The
apartment median of 9.108 ms fits the 10 ms design budget, but its p95
exceeds the reserve by 0.099 ms. At worst, the routes exceeded the
absolute 61 FPS deadline by 14.562 and 11.802 ms respectively.

Start with settlement process frames **2803–2862** (mean player X/Z
1108.37, 1116.66) and apartment frames **5410–5469** (1230.62, 527.80).
These identify the slowest rolling 60 in each recording. For a new run,
match position, camera and direction from the trace. Frame IDs change.

Simulation averaged 60.07 and 60.06 Hz. Private commit peaked at 4.28 and
4.34 GiB, both above warning. Dedicated GPU memory peaked at 1.65 GiB.
GPU clocks ranged from 2,310 to 2,520 MHz and 1,995 to 2,490 MHz. The
second range exceeds the 10% comparison limit. The two workloads differ.

| Host interval test | Settlement | Apartments |
|---|---:|---:|
| Mean before pre-draw / drawing, ms | 5.287 / 7.771 | 3.834 / 4.822 |
| Slowest 60 before pre-draw / drawing, mean ms | 7.570 / 9.128 | 5.636 / 5.964 |
| Both parts exceed 5 ms on the same frame | 1,747 | 438 |
| Total within 10 ms despite one part exceeding 5 ms | 460 | 508 |
| Draw interval alone exceeds 10 ms | 115 | 11 |
| Over 10 ms / 61 FPS after subtracting process start to pre-draw | 1,792 / 73 | 192 / 5 |

The subtraction holds the first and last sections fixed. It is a bound
on the arithmetic of the recording. Changing process work could also
affect later drawing. **A scheduler operating only in that middle interval
cannot be the entire plan.** The settlement's slowest window needs
6.698 ms per frame back to average 100 FPS. Trace submission, waits and
fixed ticks there first. On the apartment route 17 misses occurred in
107 crossing-window frames and another 17 in 3,361 other frames. Trace
publication and retirement at crossings while keeping the rest of the
street as the control.

The draw interval was the longest section on 204 of the 219 late
settlement frames and 32 of 34 late apartment frames. The settlement
never crossed a 32 m player cell. At the apartments **11 of 12 crossings**
had a miss in the first 100 ms. None of the 12 crossing frames themselves
missed. On the next five frames the counts were 3, 6, 1, 2 and 5.
In the profiled apartment repeat, the pattern extended to the sixth
frame. Trace through the next 100 ms and any outstanding work. A main
thread draw interval can include waiting. It does not identify a GPU
bottleneck or establish that a specific upload caused the delay.

### Can a 61 FPS cap deliver stable intervals?

**Both moving routes failed.** These separate runs requested a 61 FPS
cap with VSync off. Count every post-draw interval over 1/61 second.
Also report the longer stalls to distinguish a small pacing error from
a large delay. The extra columns do not relax the deadline.

| Route and receipt | Frames | Mean / slowest 60 FPS | p95 / p99 / worst ms | Over 1/61 s / 17 ms / 20 ms | Longest run over 1/61 s |
|---|---:|---:|---:|---:|---:|
| [Settlement](../reports/checks/20261214T145628842017Z/run.json) | 1,813 | 60.30 / 52.42 | 20.279 / 25.369 / 37.662 | 895 / 513 / 104 | 21 |
| [Apartment frontage](../reports/checks/20261214T150415413696Z/run.json) | 1,827 | 60.80 / 55.69 | 20.113 / 22.596 / 35.123 | 883 / 554 / 97 | 8 |

Same save. Raw prefixes `f879e08172ae` and `55e2418f490a`.
The settlement used the uncapped source. Exclude the [first apartment
attempt](../reports/checks/20261214T145840268860Z/run.json) at
1840 × 1035. Its 1080p replacement passed validation with source
`33815e8a6018`. The only source manifest change was the structures
debug DLL (`9da1defa` to `d66f2e09`). Keep that result independent.
It cannot establish the effect of pacing against the uncapped run.

The [apartment diagnostic](../reports/checks/20261214T150112489531Z/run.json)
held the same final scene still and disabled game processing after
the sprint. It ran the modes below in order and in reverse. Each window
kept 96 frames after 32 warm-up frames. Each pair gives first / second
observations. Source `a80bfe993b08`, movement stream `5dfaf3c73d84`.

| Cap and VSync | Mean FPS | Over 1/61 s | Worst ms |
|---|---:|---:|---:|
| 60, on | 59.97 / 60.00 | 70 / 59 | 18.641 / 19.161 |
| Uncapped, on | 59.97 / 59.98 | 57 / 54 | 17.891 / 18.214 |
| 60, off | 60.02 / 59.96 | 75 / 81 | 18.392 / 18.997 |
| 61, off | 60.99 / 61.01 | 47 / 46 | 20.104 / 19.932 |
| Uncapped, off | 176.05 / 171.64 | 0 / 0 | 6.750 / 6.815 |

All 192 uncapped, unsynced intervals fit 10 ms. With the cap at 61,
93 exceeded the deadline, 20 exceeded 17 ms and one exceeded 20 ms.
An exact 61 cap leaves essentially no tolerance for wake-up variation.
Study limiter waits and presentation separately from game work. The
test cannot isolate the cause of the variation or show physical scanout.
A normal 60 Hz presentation has its own refresh deadline.

### Are terrain and water spending time together?

The apartment diagnostic retained 3,167 moving intervals, 66 over
1/61 second. Of the 1,784 single-tick intervals, 1,630 exceeded 10 ms
and 56 exceeded 1/61 second. The mean single-tick interval comprised
4.443 ms before process, 2.190 ms to pre-draw and 5.056 ms drawing.
Physics callbacks occupied 3.599 ms **inside** the first interval.
Only 24 of 1,374 zero-tick frames exceeded 10 ms. Seven of the nine
multi-tick frames missed 61. Profiling adds work. Check the single-tick
path before changing how the game handles catch-up.

In the 24 worst snapshots per recording, count script categories
occupying at least 250 µs in the same frame. Compare with the **full**
moving route's terrain staging counter. The [earlier settlement
turn](../reports/checks/20261214T142702091651Z/run.json) has a different
build, view and probe set. Use it as another workload.

| View | Terrain / water / both ≥250 µs among worst 24 | Terrain staging ≥1 ms across route | Of those, over 1/61 s |
|---|---:|---:|---:|
| Settlement turn | 8 / 5 / 0 | 22 | 21 |
| Apartment sprint | 12 / 3 / 3 | 81 | 11 |

These script categories include other tasks. They cannot establish
simultaneous optional work. No retained snapshot in either run combined
≥250 µs of terrain staging with ≥250 µs in the water category. Keep
shared scheduling in observation mode until actual ready work, exclusive
time and queue ages have been measured on every frame. Preserve the
individual staging investigation even if simultaneous work proves rare.

To reproduce, use the [two sprint commands](RUNTIME_FRAME_PLAN.md#execution-and-acceptance)
with `--wait-idle`. For the capped study replace `--pacing uncapped`
with `--pacing cap61`. For the diagnostic add
`--diagnostic --callback-profile --pacing-control` to the uncapped
apartment command. Use the retained `pacing_controls[].frame_ms` pairs,
`terrain_work.steps` and `worst_frame_details` from `read_run` in
[the analyzer](../tools/analyze_walking_performance.py). Use
`process_callbacks.categories_us` for `terrain_world.gd` and
`lake_world.gd`, and `stages_ms["staging frame"]` for terrain staging.

### Replaying optional work decisions

Could the game start one additional **250 µs** operation just before
pre-draw? This is a test size in the range of the [incremental lamp
preparation](../issues/runtime-performance/WALKING_LAB.md#live-turns-with-fixed-light-positions).
The replay uses measured time already spent and three alternative
estimates for the next draw. Use the same first 60 completed draws as
history for every rule. Keep those frames in all real cadence tests.
Grant only when time spent plus 250 µs plus the estimate fits 10 ms.
Use the actual draw only to score the decision. No work was inserted.

Each cell gives **grants / grants exceeding 10 ms / newly late frames**.
The middle count includes frames already late. The last counts only
previously on-time frames pushed past 10 ms.

| Recording | Decisions / would fit with hindsight | Fixed 5 ms | Previous 60 draws p95 | Previous 60 draws maximum |
|---|---:|---:|---:|---:|
| Settlement | 2,240 / 432 | 505 / 73 / 16 | 81 / 2 / 1 | 20 / 0 / 0 |
| Apartments | 3,408 / 2,118 | 1,973 / 64 / 30 | 1,534 / 21 / 7 | 997 / 8 / 2 |
| Earlier sprint A below | 2,388 / 601 | 644 / 43 / 17 | 132 / 2 / 1 | 24 / 0 / 0 |
| Earlier sprint B | 2,094 / 0 | 371 / 371 / 0 | 0 / 0 / 0 | 0 / 0 / 0 |
| Earlier sprint C | 2,326 / 107 | 685 / 609 / 22 | 0 / 0 / 0 | 0 / 0 / 0 |

**Reject all three as unconditional scheduling policies.** Even the recent
maximum allowed two new misses at the apartments. On C the history-based
rules would never serve this work. The replay holds later workload constant
and cannot measure queue growth, changed worker completion order or
downstream GPU cost. Use the estimates for observation first. Measure
actual eligible work, deadlines, service rate and oldest queue age before
deferring it. Keep committed work and collision readiness independent of
these predictions.

## Earlier evidence

The original study was a read-only reanalysis of **five existing recordings**. The player
session identifies symptoms. Three unprofiled sprints measure capacity.
The last run matches renderer markers to late intervals. They answer
different questions. None is a before/after comparison. Source inspection
and analysis use `bc53da58` as the reference. Each receipt identifies its
own build. Uncommitted renderer experiments remain separate.

## Can catch-up account for the slow session?

In the [Last World recording](../issues/runtime-performance/README.md#last-world-frame-pacing)
the player experienced a slowest 60 intervals of **41.85 FPS**. The
[recorder](PLAY_SPIKES.md) saved all 17,237 timestamps. Both endpoints
of 15,167 intervals were focused gameplay with the 60 FPS cap and VSync.
For pacing, group those by actual physics steps and count intervals
**over 20 ms** by their longest disjoint section. Physics callbacks
are already inside the first section.

| Steps in interval | All intervals | Over 20 ms | Before process longest | Process callbacks longest | After callbacks to pre-draw longest | Draw longest |
|---|---:|---:|---:|---:|---:|---:|
| Zero | 24 | 0 | 0 | 0 | 0 | 0 |
| One | 14,741 | 832 | 157 | 40 | 0 | 635 |
| Two or more | 402 | 368 | 100 | 1 | 0 | 267 |
| Total | 15,167 | 1,200 | 257 | 41 | 0 | 902 |

Multiple steps are a risk signal. **368 of 402** such intervals exceeded
20 ms, yet **832 of 1,200** long intervals had only one step. The extra
step can follow an earlier delay. Trace the preceding draw and all ticks
before assigning cause. The first section includes input and pacing.
Drawing includes submission and waits. The longest section need not have
caused the excess. Keep equipment changes on draws 2297 and 2321 as a
separate input replay.

## How much work must change?

All three 30-second sprints used the same saved bytes (SHA-256 prefix
`05d88273c8ee2d95`), physical movement and uncapped 1080p rendering.
These are individual reference runs with different conditions. B and C
are the original binding controls in the [mask trial](../issues/runtime-performance/WALKING_LAB.md#full-quality-movement).
GPU clock spread exceeded 10% there. A has no comparable clock series.
Never pool the three to estimate a gain.

| Route and local receipt | Frames | 32 m crossings | Slowest 60 FPS | Over 16.3934 ms | Over 13.1148 ms | Over proposed 10 ms | Worst ms |
|---|---:|---:|---:|---:|---:|---:|---:|
| [A · saved](../reports/checks/20261214T120258777261Z/run.json) | 2,448 | 0 | 69.40 | 51 | 1,107 | 1,819 | 38.981 |
| [B · saved](../reports/checks/20261214T125425316725Z/run.json) | 2,154 | 0 | 53.86 | 200 | 1,353 | 2,154 | 33.883 |
| [C · apartment frontage](../reports/checks/20261214T125921441724Z/run.json) | 2,386 | 12 | 62.13 | 85 | 871 | 2,232 | 29.996 |

The [walking recorder](../tests/walking_performance.gd) partitions elapsed
time into previous post-draw to process start, process start to pre-draw,
and pre-draw to post-draw. Group the first two as **before draw**. The last
column below counts frames where the first and third sections alone already
exceeded 1/61 second. This arithmetic holds everything else fixed. A real
change can also affect later work and waits.

| Run | Before draw p50 / p99 ms | Draw p50 / p99 ms | Draw alone over 1/61 s | Before draw alone over 1/61 s | Still over with middle section removed |
|---|---:|---:|---:|---:|---:|
| A | 5.454 / 9.220 | 7.371 / 9.644 | 4 | 0 | 14 |
| B | 5.528 / 10.145 | 8.117 / 13.871 | 3 | 0 | 56 |
| C | 5.378 / 10.926 | 6.981 / 13.143 | 1 | 1 | 13 |

Medians use the midpoint, rounded to the nearest microsecond with half
values rounded up. p99 uses nearest rank. Quantiles in different columns
can come from different frames.

* **A needs a lower steady cost and a hitch fix.** All 2,448 draw sections
  exceeded 5 ms. On 1,724 intervals both sections exceeded 5 ms. The
  38.981 ms worst frame spent 33.271 ms drawing. Even perfect scheduling
  confined to the middle section leaves misses with the other spans fixed.
* **A and B control for player cell crossings.** The player moved back and
  forth inside one 32 m cell. The camera, 16 m shadow mask, other page
  boundaries and asynchronous deliveries can still change. On C, 36 of
  85 misses landed in the first 100 ms of a 32 m crossing, leaving 49
  outside. Record actual publication events alongside position.

## Does a slow draw imply an over-budget GPU?

The [four-turn diagnostic](../reports/checks/20261214T140541113094Z/run.json)
matched all 1,373 late draws to unique completed device frames using
[host timestamp containment](../tools/analyze_walking_performance.py).
This table uses the measured device span, never a delayed viewport reading.

| Physics steps | All intervals | Late with GPU span at or below 1/61 s | Late with GPU span above 1/61 s |
|---|---:|---:|---:|
| Zero | 279 | 4 | 0 |
| One | 3,592 | 749 | 500 |
| Two or more | 121 | 35 | 85 |
| Total | 3,992 | 788 | 585 |

Both groups are large even with a single tick. Investigate host execution,
waiting and device work separately. A short device span can coexist with
queueing or waits. A long one can overlap CPU work. Profiling cost and
[780–1,470 MHz GPU clocks](../issues/runtime-performance/WALKING_LAB.md#verification-with-the-ordinary-renderer)
preclude capacity or benefit claims. Neither this run nor the capped
session establishes a fixed proportion of misses for future hardware.

## Reproduce the counts

Run the Python below from `TerraForest/tools` with `py -3 -B` using the
local receipts. No game, save access, build or output directory is needed.
The walking reader verifies ready or archived bytes in memory. If the
player recording is cold, follow [retention](DEVELOPMENT_RETENTION.md)
to restore it into a new inspection directory and point `session` there.
The player stream's SHA-256 starts with `12ba81e56785c8df`. The four
walking streams start with `c80d020b8825cabf`, `589898d3cfa0ea77`,
`de511d7a23ab848b` and `b34d427ccb604ec3`, respectively.

```python
# SPDX-License-Identifier: 0BSD
from collections import Counter
from math import ceil
from pathlib import Path
from statistics import median
from analyze_walking_performance import analyze, read_run
from play_spikes import report

session = Path('../reports/play_spikes/20261214T115428858270Z')
sections = ('before', 'callbacks', 'tail', 'render')
counts = Counter()
def count(dt, state, prev, f, labels):
    if state == 'play':
        longest = max(sections, key=lambda k: getattr(f, k))
        counts[min(2, f.steps), dt > 20000, longest] += 1

play = report(session, top=0, emit=count)
assert play['complete'] and not play['incomplete_play_phases']
for steps in range(3):
    print(steps, sum(c for (s, _, _), c in counts.items() if s == steps),
          [counts[steps, True, k] for k in sections])

for time in ('120258777261', '125425316725', '125921441724', '140541113094'):
    m, rows = read_run(Path('../reports/checks/20261214T' + time + 'Z'))
    a = analyze(m, rows)
    assert a['valid'] and m['pacing'] == 'uncapped'
    i = m['columns'].index
    fields = ('frame_ms', 'before_process_ms', 'process_to_draw_ms', 'draw_ms')
    samples = [tuple(round(r[i(k)] * 1000) for k in fields) for r in rows]
    assert all(t == b + p + d and min(b, p, d) >= 0 for t, b, p, d in samples)
    print(time, m['sha256'][:16], len(rows), a['cell_crossings']['crossings'],
          a['slowest_60']['fps'], a['cadence_ms']['max'])
    print([sum(t * 61 > n for t, b, p, d in samples)
           for n in (1000000, 800000, 610000)])
    for group in zip(*[(b+p, d, b+d) for t, b, p, d in samples]):
        print(median(group), sorted(group)[ceil(len(group)*.99)-1],
              sum(x * 61 > 1000000 for x in group), sum(x > 5000 for x in group))
    print(sum(min(b+p, d) > 5000 for t, b, p, d in samples))
    if m['diagnostic']:
        matches = m['late_render_matches']
        j = matches['columns'].index
        gpu = {s[j('process_frame')]: s[j('gpu_span_ns')] for s in matches['rows']}
        assert not matches['overflow'] and len(gpu) == a['over_61fps_budget']
        print(Counter(min(2, int(r[i('physics_steps')])) for r in rows))
        print(Counter((min(2, int(r[i('physics_steps')])), gpu[r[i('frame')]]*61 > 1e9)
                      for r in rows if r[i('frame')] in gpu))
```

Original AI-assisted analysis of TerraForest recordings for the 100 and 61 FPS
planning request. Prose and derived tables are CC0-1.0. The Python example
is 0BSD. Source recordings retain their existing terms.
