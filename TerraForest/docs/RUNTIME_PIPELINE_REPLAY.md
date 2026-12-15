<!-- SPDX-License-Identifier: CC0-1.0 -->
# Can simulation and drawing overlap enough to matter?

15 December 2026 · [Runtime design](RUNTIME_FRAME_PLAN.md) · [Measured simulation](RUNTIME_TICK_TRIALS.md) · [Measured drawing](RUNTIME_PAGE_TRIALS.md)

**A split at the physics boundary is insufficient.** The denser saved
route needs lower draw cost and less work per draw on the scene thread.
Use one bounded handoff between native preparation and scene application.
Require the age of inputs and game state to stay within their own budgets
as well as measuring frame rate. A longer queue could smooth completion
times while making the game respond later.

## Two different questions

First hold unit costs and the simulation clock fixed. Use every observed
tick and every draw in the [four 60 Hz runs](RUNTIME_TICK_TRIALS.md#what-must-fit-between-physics-ticks).
At a target of 100 draws a second, charge 0.6 of the mean tick to each
draw for the throughput calculation. Let D be average draw time, U all
other non-step work per draw and S that tick charge. All values are ms.

| Route | D | U | S | Serial D + U + S | Saving or overlap needed for 100 | Margin if only ticks overlap | Margin if all preparation overlaps |
|---|---:|---:|---:|---:|---:|---:|---:|
| Saved, basic | 8.459 | 2.681 | 2.832 | 13.971 | 3.971 | −1.139 | 1.542 |
| Saved, detailed | 8.182 | 2.612 | 2.750 | 13.545 | 3.545 | −0.795 | 1.818 |
| Apartments, basic | 4.776 | 1.986 | 2.299 | 9.061 | 0 | 3.239 | 5.224 |
| Apartments, detailed | 4.885 | 2.033 | 2.289 | 9.206 | 0 | 3.083 | 5.115 |

For the last two columns, compute `10 - U - max(D, S)` and
`10 - max(D, U + S)`. Values are rounded independently. The final
column is the most extra serialized work affordable on average in this
idealized two-stage design. It includes all transfer and contention
penalties. Even perfect overlap cannot make a 20 ms draw finish in 10 ms.
Measure the real single-step and catch-up frames separately.

Second, test a scheduling policy against all original packets without
resampling, dropping, smoothing or changing their order. A packet holds
the measured work for one recorded draw, including its actual number of
steps. A faster replay would advance those steps faster too. Its rate
measures **packets per second under a fixed work trace**, without a live
60 Hz feedback loop. It cannot certify 100 FPS or predict input latency.

## One packet in preparation, one drawing

For packet i let P be recorded time before draw, D its draw duration and
X the part of P that can execute concurrently with the prior draw.
S is the preparation start time. Allow no queue of completed packets.
The producer can begin when the preceding draw starts. T is a serialized
handoff cost. Start at time zero. Count initial fill and final drain.

```text
draw_start[i] = max(S[i] + X[i], end[i-1]) + (P[i] - X[i]) + T
end[i]        = draw_start[i] + D[i]
interval[i]   = end[i] - end[i-1]
age[i]        = end[i] - S[i]
```

* **Serial** starts after the previous draw finishes, with X and T zero.
  Reconcile elapsed time and misses against the original route analysis.
* **Early** overlaps the interval up to the process signal. The subsequent
  game updates and scene work still serialize with rendering. This generous
  case includes waits and engine work that may be impossible to move.
* **Full** overlaps the entire preparation interval. This is a deliberately
  optimistic reference for the value of a producer and consumer.
* **Delayed** uses full overlap but delays preparation to obtain fresher
  input. At the prior draw start, wait at most the positive difference
  between the last *completed* draw duration (i−2) and the last preparation
  duration (i−1). Missing history contributes zero. A wrong estimate can
  idle the renderer. No information about the in-flight draw is used.

Age starts at the hypothetical sample and ends at draw completion.
Hardware input polling, device execution, display presentation, queue
depth below the engine and screen response are unmeasured. The recorded
intervals already include some waiting. Reordering work changes those
waits and may add contention. The zero-cost replay isolates scheduling.

| Unprofiled recording | Mode | Mean / slowest 60 packets/s | Over 10 ms / reserve / 61 period | Interval p95 / max ms | Age p95 ms |
|---|---|---:|---:|---:|---:|
| [Saved](../reports/checks/20261214T155001616082Z/run.json) | Serial | 64.68 / 51.07 | 1,823 / 1,616 / 585 | 22.226 / 40.281 | 22.226 |
| Saved | Early | 89.34 / 74.52 | 1,256 / 301 / 73 | 15.664 / 27.620 | 26.376 |
| Saved | Full | 110.43 / 88.22 | 348 / 74 / 18 | 12.678 / 25.755 | 23.041 |
| Saved | Delayed | 100.97 / 84.32 | 713 / 186 / 37 | 14.260 / 25.755 | 22.519 |
| [Apartments](../reports/checks/20261214T153904352199Z/run.json) | Serial | 112.89 / 70.03 | 1,200 / 218 / 64 | 13.584 / 66.124 | 13.584 |
| Apartments | Early | 149.11 / 105.12 | 131 / 32 / 7 | 9.605 / 65.942 | 15.225 |
| Apartments | Full | 180.97 / 115.81 | 72 / 13 / 4 | 8.581 / 62.757 | 13.970 |
| Apartments | Delayed | 144.94 / 105.39 | 367 / 42 / 8 | 11.071 / 62.757 | 13.790 |

On the 1,943 saved intervals, full overlap reduces completion misses to
18 but increases packet ages over 1/61 second from 585 to 1,313.
Delaying the start reduces that count to 727, still above serial. Even
the full case leaves 253 draws whose draw section alone exceeded 10 ms
and four over the 61 period. The original apartment draw section alone
exceeded 10 ms 21 times and the 61 period twice. Keep original timings,
including the 62.757 ms stall. Do not select either overlap policy for
play on this result.

### Cost sensitivity and a second save

Add 250 µs per packet as a **hypothesis** for the handoff. This does
not represent measured copying cost. In the first two recordings the
full rates fall to 107.47 and 173.14, with 22 and 6 misses. Delayed rates
fall to 98.48 and 139.87, with 40 and 10 misses. The saved delayed
schedule now misses even the average 100 target.

A second pair with a different save and diagnostic observers reproduced
the direction. The [saved run](../reports/checks/20261215T092858232314Z/run.json)
went from 62.01 serial to 88.55 early and 108.10 full at zero handoff.
The [apartment run](../reports/checks/20261215T093122634644Z/run.json)
went from 97.58 to 134.66 and 160.27. Full still missed 20 and 13
intervals at 61. At 250 µs it missed 22 and 13. Compare policies only
within each recording. Keep the clock and memory warnings with the
[route evidence](RUNTIME_PAGE_TRIALS.md#moving-work-and-acceptance).

## What to build

The [camera replay](RUNTIME_CAMERA_REPLAY.md) tested the cost of
consuming sparse changes before adding a worker. That particular
producer failed the test. Even subtracting the entire measured update
interval left the saved replay 78 µs slower per draw on average.
Use this check on proposed producers before implementing a handoff.
Keep the following constraints for the next candidate.

1. **Keep the safe renderer.** The [separate-thread shutdown failure](../issues/runtime-performance/ENGINE_RENDER_THREAD_REPRO.md)
   remains open. Do not move SceneTree calls, Jolt bodies, live resources
   or display operations to arbitrary workers. The simulation owns its
   ordered tick and all authoritative queries.
2. **Publish immutable inputs for native preparation.** For work shared
   by several passes, use stable page IDs, bounds, block revisions and
   candidate camera volume. Update records only on mutation. Let one
   worker consume the latest prepared snapshot while the main thread
   finishes the current draw. For optional output, discard an expired
   result and use ordinary rendering that frame. Never drop authoritative
   steps or ordered interaction events.
3. **Bound application on the scene thread.** Test the cost of checking
   generation numbers and applying just changed pass membership.
   Sample the current camera again before applying results. Uncertain
   pages retain ordinary drawing. A new mask may never delay an input,
   pick, edit or first appearance. Measure publication, synchronous
   fallback and the next two draws. Reject work that misses its useful
   lifetime or reduces p95 completion time by increasing input age.
4. **Validate the actual boundary.** Time-stamp input, authoritative
   tick, snapshot, worker start and finish, application, post-draw and
   actual presentation where available. Replay identical reversals,
   teleports, edits and wake events. Preserve the existing
   [comparison and qualification gates](RUNTIME_FRAME_PLAN.md#execution-and-acceptance)
   including content pressure, interaction and moving pixel checks.

## Reproduce

The [offline replay](../tools/replay_frame_pipeline.py) reads validated
uncapped receipts including archived data. No additional build or world.

```powershell
$pair = @('reports/checks/20261214T155001616082Z','reports/checks/20261214T153904352199Z')
py -3 -B tools/replay_frame_pipeline.py @pair
py -3 -B tools/replay_frame_pipeline.py --handoff-us 250 @pair
py -3 -B tools/replay_frame_pipeline.py --json reports/checks/20261214T161802667382Z | ConvertFrom-Json | ForEach-Object { $_.fixed_rate_demand }
```

Original AI-assisted analysis of TerraForest code and local checks.
No external assets or dependencies.
