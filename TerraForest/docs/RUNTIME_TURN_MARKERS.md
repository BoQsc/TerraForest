<!-- SPDX-License-Identifier: CC0-1.0 -->
# Which frame is the host waiting for?

15 December 2026 · [Runtime plan](RUNTIME_FRAME_PLAN.md) · [Earlier camera controls](../issues/runtime-performance/WALKING_LAB.md#repeated-turns-and-straight-travel)

**Measure completion of earlier GPU work alongside the current
draw.** In all twelve settlement turns the previous device frame
tracked changes in the host interval more closely than the current
device frame. The relationship was strongest after the last CPU
render marker. It identifies where to instrument the next run.
It cannot identify a wait, its owner or a safe queue depth.

Both sides still have substantial work. All 5,676 matched host
intervals and all 5,676 corresponding GPU spans exceeded 10 ms in
these instrumented turns. Excluding the entire interval after the
last CPU marker would leave 5,402 host intervals above 10 ms.
Reducing CPU waiting alone cannot establish the needed headroom.

## What was measured

Three uncapped, full-quality 1920 × 1080 Forward+ diagnostics used
the same save `05d88273c8ee` and four eight-second turns in alternating
directions. Movement before the turns is outside this calculation.
Keep the [original clock, recorder, worker and memory caveats](../issues/runtime-performance/WALKING_LAB.md#verification-with-the-ordinary-renderer).
The middle run used a temporary worker setting. Run C exercised
shadow controls only after the movement and turns. Do not rank
implementations by FPS across these runs.

| Run | Host intervals | Matched | Host late among matches | GPU over 1/61 s | Both over | Unmatched final interval |
|---|---:|---:|---:|---:|---:|---:|
| [A, ordinary workers](../reports/checks/20261214T133602132144Z/run.json) | 1,851 | 1,850 | 928 | 510 | 488 | 15.803 ms |
| [B, eight workers](../reports/checks/20261214T134133387426Z/run.json) | 1,847 | 1,846 | 1,054 | 519 | 495 | **18.079 ms** |
| [C, ordinary workers](../reports/checks/20261214T140541113094Z/run.json) | 1,981 | 1,980 | 786 | 341 | 321 | 16.346 ms |

The final asynchronous query was missing on each run. Include B's final
miss in the total of **2,769 misses across 5,679 turn frames**. Keep
the three separate from estimates that need device matches.

Match unique, consecutive process and device IDs. Require the device
markers' host timestamps to fit inside the draw. On late frames,
the independently recorded late-frame list must agree on frame and
device IDs, both host bounds and device duration. All matched frames
had the last directional split followed by four local light sections.
The GPU clock is independent. Never subtract a device duration from
host time or add them as sequential work.

## Limits of targeting one section

Mean elapsed host milliseconds. Each row partitions a complete interval.
The final two columns show how many matched intervals would still miss
61 if just the indicated section took zero time, keeping everything
else fixed. The light sections cover only the named CPU markers.
Other shadow work can appear elsewhere, including on the GPU.

| Run | Until draw | To first marker | Split to first light | Four lights | Other inside markers | After markers | Free lights, late | Free after markers, late |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 6.863 | 0.010 | 0.287 | 0.586 | 5.696 | 3.872 | 792 | 211 |
| B | 6.900 | 0.010 | 0.301 | 0.625 | 5.625 | 3.876 | 846 | 180 |
| C | 6.425 | 0.009 | 0.321 | 0.561 | 5.462 | 3.394 | 586 | 86 |

All 5,676 would still exceed 10 ms with free local light sections.
On the 2,768 matched late frames, the largest interval **between
two host markers** followed the depth prepass marker 1,951 times
and the opaque marker 713 times. The directional/spot and point
shadow markers preceded 70 and 31 such intervals. Two followed scene
setup and one followed the last directional split. This is a ranking
of marker gaps inside the measured section. It excludes the tail,
and the names cannot attribute every operation between markers.
The [earlier shadow controls](../issues/runtime-performance/WALKING_LAB.md#local-shadow-costs)
still justify investigating the device cost of repeated casters.

## Check adjacent changes

Compare consecutive host frames that each contain exactly one physics
step. Keep both host frames and all candidate device pairs within the
same turn. For host frame i compute the interval change from i−1.
Repeat for the measured GPU duration ending at i+1, i, i−1 and i−2.
Measure the median absolute difference between the host and device
changes. Use the same pairs for all offsets and include a prediction of
zero change. The future offset is a diagnostic control only.

| Run | Pairs | No change, µs | Next, µs | Current, µs | Previous, µs | Two back, µs | Previous vs tail change, r | Previous vs inside change, r |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 1,308 | 863.0 | 1,153.9 | 1,362.9 | **719.0** | 1,121.2 | 0.473 | −0.059 |
| B | 1,376 | 845.5 | 1,032.7 | 1,320.2 | **558.0** | 1,168.6 | 0.452 | −0.024 |
| C | 1,616 | 650.0 | 767.5 | 832.2 | **517.7** | 787.4 | 0.372 | −0.051 |

All twelve individual turns favored the previous frame by median
error. The Pearson correlation between the change in the previous
device duration and the change in the host tail ranged from 0.182
to 0.567. Taking differences reduces the influence of a slowly
changing view. Workload changes, clocks, sampling overhead and
scheduling still affect both streams. Adjacent pairs overlap.
This is an exploratory observation on recorded turns.

## First decision for the renderer

The [follow-up on a different save](RUNTIME_DRAW_COSTS.md) measured
the prior submission's fence wait, presentation and pass recording.
It found no local-light sections on the turns. Keep the four-light
case here as a separate return test.

1. On the baseline collect the host thread, work submitted, queue
   depth, fence target and return, acquire and present waits and
   actual device completion. Match the current, prior and next
   submission IDs. Record clock and scheduling changes. Attribute
   only observed waits. Compare recording off and on.
2. Keep the same world and quality settings. For depth, opaque,
   local shadows and sun, count structure surfaces, transform and
   material changes, lights and actual submissions per pass. Check
   whether unchanged membership is submitted repeatedly.
3. If waits track earlier device work, first reduce redundant device
   work at its source. If active CPU cycles instead concentrate in
   repeated submission, compare compatible batches preserving bounds,
   transforms, shadow flags, stable identities and individual picking.
   If a driver or scheduler delay dominates, reproduce that wait before
   changing the world representation. Reject extra buffering that makes
   player input or authoritative state older.
4. Repeat on new, unprofiled and instrumented settlement and apartment
   routes. The separate [74.339 ms apartment gap](RUNTIME_COVER_ADMISSION.md#applying-both-local-changes)
   occurred **before** drawing. Keep it separate from the tail here.

## Reproduce

From `TerraForest`, run the [reader](../tools/analyze_turn_markers.py)
on the three retained captures. It validates the compressed frame
stream in memory. Expected hash prefixes are `b49e8e151733`,
`033ba685c2f3` and `b34d427ccb60`.

```powershell
foreach ($id in '133602132144','134133387426','140541113094') {
    py -3 -B tools/analyze_turn_markers.py "reports/checks/20261214T${id}Z"
}
Set-Location tools
py -3 -B -m unittest test_analyze_turn_markers test_analyze_frame_budget
```

Original AI-assisted analysis of TerraForest measurements. No imported
materials. The offline tool and tests are 0BSD. No game settings changed.
