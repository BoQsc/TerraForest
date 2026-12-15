<!-- SPDX-License-Identifier: CC0-1.0 -->
# Fixed simulation and independent presentation

15 December 2026 · [Runtime design](RUNTIME_FRAME_PLAN.md) · [Earlier walking trials](RUNTIME_FRAME_TRIALS.md#is-catch-up-the-primary-problem)

**Keep a single authoritative movement step. Publish the completed state
separately.** The first experiment preserved the checked motion and world
transforms with 12, 24 and 48 bodies. It exposed a substantial cost to
copying the result through every presentation tree. A second full tree
walk each tick is too expensive to adopt on this evidence. The timing
results are mixed and all trial switches remain local.

## What must fit between physics ticks?

Four diagnostic 30-second Wild Forest sprints on 14 December used the
same save `a1756cbf76d4` and runtime `f620b0e72594`. All ran uncapped
at 1920 × 1080, 1× Forward+, with normal movement and physical jumps.
All 7,218 successive ticks reconciled to their draw intervals, including
the final gap before each process signal. The basic probe includes the
bodies in callback time. The detailed probe measures their contribution
separately. Both add instrumentation. Do not rank the probes as treatments.

| Diagnostic | Frames / late at 61 | FPS | Ticks | Mean tick ms | Busiest 60 ticks ms | Observed other ms/draw | Other ms/draw at 100, busy | Other ms/draw at 61 with reserve, busy |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| [Saved, basic](../reports/checks/20261214T162036142949Z/run.json) | 1,933 / 561 | 64.31 | 1,806 | 4.720 | 357.027 | 11.139 | 6.430 | 7.262 |
| [Saved, detailed](../reports/checks/20261214T161802667382Z/run.json) | 2,017 / 477 | 67.14 | 1,804 | 4.583 | 347.339 | 10.795 | 6.527 | 7.421 |
| [Apartments, basic](../reports/checks/20261214T162256358335Z/run.json) | 3,420 / 42 | 113.86 | 1,804 | 3.832 | 316.647 | 6.762 | 6.834 | 7.924 |
| [Apartments, detailed](../reports/checks/20261214T162513828686Z/run.json) | 3,347 / 37 | 111.44 | 1,804 | 3.815 | 276.882 | 6.917 | 7.231 | 8.576 |

Use a 60 Hz simulation clock even when draw rate changes. Define W as
the largest sum of 60 consecutive tick intervals in milliseconds. If they
must run in one second at their recorded cost, the remaining work has at
most `(1000 - W) / 100` ms per draw at 100 FPS or `(800 - W) / 61` at
61 FPS with a 20% reserve. These are necessary **average** allowances
under the stated assumption. They cannot establish any individual deadline.
Compare them with the whole-route observed mean after subtracting all
measured ticks from elapsed time, including draws with no tick. Work can
change with draw frequency. Never subtract the two columns to claim a
measured saving.

The detailed saved run averaged 8.182 ms drawing alone. Even its
whole-route mean allowance at 100 FPS was just 7.250 ms for drawing
**and everything outside ticks**. With the same physics time, all the
work outside ticks would need to fall by about 33% on average. A design
that achieves 3 ms per step still leaves only 8.2 ms per draw on average,
or 7 ms on a single-step draw under the 10 ms design ceiling.

| Single-step draws, detailed | Count | Host ms | Bodies ms | Other actors / player ms | Open / close probes ms | Other callbacks ms | Tail ms | Whole tick mean / p95 ms |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Saved | 1,725 | 1.331 | 2.043 | 0.039 / 0.208 | 0.024 / 0.090 | 0.229 | 0.609 | 4.573 / 5.989 |
| Apartments | 1,797 | 0.959 | 1.743 | 0.037 / 0.198 | 0.024 / 0.085 | 0.232 | 0.540 | 3.818 / 4.886 |

The clock starts at the physics signal. The first open offset is outside
the tick. The opening observer is inside callback time. The closing
observer follows the callback. The tail ends at the next physics or
process signal and includes engine work and waits. Server time remains
unresolved. Body counters accumulate across catch-up, so take per-body
deltas inside each draw. Keep nested readings separate. For example, on
the saved single steps 0.369 ms of guard work sits inside 0.673 ms of
intent and 0.246 ms of readiness sits inside 0.450 ms of residency.

With 5 ms drawing and 1 ms required updates, only 4 ms remain even
with no optional work. All 60 steps in each saved run's busiest window
exceeded 4 ms. If planning, population and both measured probes cost
zero, 51 basic and 60 detailed steps there would still exceed 4 ms.
The two apartment counts fell from 60 and 46 to 32 and 11. This is a
sensitivity check only. Keep live decision, population and safety work.

Peak private memory was 4.325–4.447 GiB, over warning. Dedicated GPU
memory reached 1.651 GiB. Both apartment clock ranges exceeded the 10%
limit. The saved basic probe alone recorded three steps above 10 ms,
with an 11.302 ms maximum. Preserve single-step tails and catch-up
separately when comparing future schedulers.

## Separating the body from its representation

The [stair replay](FRAME_HEADROOM.md#comparing-movement) feeds the same
native solver in six lanes for 420 ticks, including a low ceiling,
four risers, standing contact and reversal. Increase lane occupancy to
2, 4 and 8. Keep the 16-resident group limit by creating more groups
in the same physics world. One owner integrates each capsule. Compare
the exact commanded velocities and the ordered results under the same
engine and test version for each pair.

First run the standing collider alone, without instantiating the
current art. The capsule uses the same support query, layers, mask,
0.24 m radius, 1.74 m height, slope and gravity.

| Bodies | Reference / bare receipts | Moves | Peer contacts / rises | Raw result |
|---|---|---:|---:|---|
| 12 | [Full](../reports/checks/20261214T162941182641Z/run.json) / [bare](../reports/checks/20261214T162915264741Z/run.json) | 5,040 | 1,224 / 167 | Exact |
| 24 | [Full](../reports/checks/20261214T163002781148Z/run.json) / [bare](../reports/checks/20261214T163015988933Z/run.json) | 10,080 | 4,413 / 311 | Exact |
| 48 | [Full](../reports/checks/20261214T163028725462Z/run.json) / [bare](../reports/checks/20261214T163041899517Z/run.json) | 20,160 | 10,309 / 631 | Failed |

[Reference](../reports/checks/20261214T163156727833Z/run.json) and
[bare](../reports/checks/20261214T163209216895Z/run.json) per-tick
digests isolated the 48-body difference to tick 318. The Y component of
body 22's contact normal against 23 was 2.4874916e-7 versus zero.
Positions, velocities, floor normals, step decisions and floor state
matched through all 420 ticks. [Registering the shape later](../reports/checks/20261215T092035791826Z/run.json)
reproduced the same bare digest. Keep strict equality and the failure.

Next keep the ordinary body, all its children and their creation order.
Give the visual root an independent world transform. After integrating
all bodies in their original order, publish the final transform with its
authored offset if changed. Hash the world transforms of each visual
root, skeleton node and mesh instance outside the timer on both paths.
No rig, mesh, animation or controller changes. The fixtures are standing
and unanimated. This cannot prove bone animation, live AI, interactions,
server callbacks after sampling or rendered equivalence.

| Bodies and order | Original mean / p95 / max µs | Separate mean / p95 / max µs | Separate publish mean µs |
|---|---:|---:|---:|
| 12 [A](../reports/checks/20261215T092211588779Z/run.json) [B](../reports/checks/20261215T092224468768Z/run.json) | 556 / 1,088 / 2,248 | 505 / 825 / 2,246 | 119 |
| 24 [B](../reports/checks/20261215T092237079529Z/run.json) [A](../reports/checks/20261215T092249750557Z/run.json) | 1,399 / 3,074 / 4,645 | 1,107 / 1,908 / 6,111 | 260 |
| 48 [A](../reports/checks/20261215T092051551366Z/run.json) [B](../reports/checks/20261215T092108525953Z/run.json) | 3,117 / 5,922 / 7,888 | 2,625 / 4,773 / 11,989 | 630 |
| 48 [B](../reports/checks/20261215T092145621890Z/run.json) [A](../reports/checks/20261215T092158594510Z/run.json) | 2,086 / 3,355 / 5,478 | 2,331 / 3,955 / 6,168 | 537 |
| 48 [A](../reports/checks/20261215T092302526393Z/run.json) [B](../reports/checks/20261215T092315329492Z/run.json) | 2,371 / 4,119 / 6,760 | 2,011 / 3,197 / 6,219 | 521 |

Each timing sums the individual movement calls and the separate update
interval in the same tick, excluding hash work and other engine time.
A used the original hierarchy. B published once, including traversal and
changed transform writes in the reported cost. Use nearest-rank p95.
All pairs matched SHA-256 for inputs, motion with ordered contacts and
504, 1,008 or 2,016 sampled transforms per tick. The [unmodified replay
mode](../reports/checks/20261215T092328288431Z/run.json) also matched
the historical 12-body digest. Faster movement calls alone overstate the
benefit. The [native batch follow-up](RUNTIME_VIEW_BATCH.md) reduced
explicit writes during catch-up and matched the sampled contacts,
animation and images. Single-step timings were mixed. Measure the
cost of generating changes inside the simulation owner, preserving
intermediate transforms for every authoritative query and required
animation event. Interpolation, wake, save and guest agreement still
need verification before gameplay adoption.

## Reproduce

From TerraForest on this checkout with the local lab switches retained.
The offline analyzer also reads the original archived captures.

```powershell
$walk = @('--source','Wild_Forest','--seconds','30','--sprint-jump','--sample-clocks','--wait-idle','--pacing','uncapped')
foreach ($detail in 'basic','bodies') {
    py -3 -B tools/run_walking_lab.py @walk --start saved --tick-detail $detail
    py -3 -B tools/run_walking_lab.py @walk --start flats --building-front --tick-detail $detail
}
py -3 -B tools/analyze_frame_budget.py reports/checks/20261214T161802667382Z | ConvertFrom-Json | ForEach-Object { $_.tick_work.fixed_60hz }

$steps = @('zombie_pressure','--headless','--require','CROWD_STEPS checks=','--timeout','120','--','--lab-exclusive-runtime','--lab-runtime-watch','--crowd-steps')
$ref = @(
    'b6695b2e7f29805be4cffc1f9d313f892ad5133727ce3808252ce7ca6c1a49dd',
    'acbd5da3d1699ab018997b3114f5ab354cdfc2076dfb98516373f5ff25a0ea94',
    '74282423d46f4e7a29cb9d3694ecd0d38ad68b55113446b91083a2d62e8b0cff'
)
$i = 0
foreach ($n in 1,2,4) {
    $expected = "--expect-step-trace=$($ref[$i])"
    py -3 -B tools/run_godot_check.py @steps "--motor-load=$n" $expected
    py -3 -B tools/run_godot_check.py @steps "--motor-load=$n" --motor-publish $expected
    $i++
}
py -3 -B tools/run_godot_check.py @steps --motor-load=4 --motor-only --motor-frame=318 "--expect-step-trace=$($ref[2])"
```

The last command deliberately reproduces the failure. Add
`--motor-late-shape` for the ordering control. Compare `MOTOR_LOAD`
commands and result, `MOTOR_STATE` and `MOTOR_VIEW` hash and node count
from the receipt-owned console logs. Sum `motor_us` and `updates` by tick
before computing statistics. Generate a fresh reference on a different
build. Do not carry timing conclusions across source or save changes.

Original AI-assisted analysis of TerraForest code and local checks.
No external assets or dependencies. Keep [adoption criteria](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
and [storage limits](DEVELOPMENT_RETENTION.md) in force.
