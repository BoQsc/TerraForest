<!-- SPDX-License-Identifier: CC0-1.0 -->
# What went over budget in Wild Forest

14 December 2026 · [Runtime architecture plan](RUNTIME_FRAME_PLAN.md)

This is a read-only reanalysis of **five existing recordings**. The player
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

Original AI-assisted analysis of TerraForest recordings for the 61 FPS
planning request. Prose and derived tables are CC0-1.0. The Python example
is 0BSD. Source recordings retain their existing terms.
