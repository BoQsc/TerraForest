<!-- SPDX-License-Identifier: CC0-1.0 -->
# How long do page decisions last during a sprint?

15 December 2026 · [Runtime architecture](RUNTIME_FRAME_PLAN.md#3-reduce-work-created-by-a-moving-view) · [Frozen tests](RUNTIME_PAGE_TRIALS.md#native-whole-page-check)

**Keep the faster query local. Stop work on a worker dedicated to this
camera test.** At the settlement, remembering a wall per page reduced a
721 µs median lookup to 55 µs. With changes actually applied to the
renderer, a frame took 184 µs **longer** on average. At the apartments
the renderer removed only 20 draws over 192 poses. An implementation
would also need to track real edits, page lifetime and secondary views.

## Controls and scope

The [saved settlement](../reports/checks/20261215T101337609708Z/run.json)
and [apartment street](../reports/checks/20261215T101624402066Z/run.json)
used runtime `1b8de3a6084c`, save `7ea99014b9fe` and an RTX 4050 Laptop
GPU. These were 30-second Wild Forest sprints at 1080p, 1× Forward+,
uncapped. Both retained every gameplay interval, ordinary physics,
interaction owners, shadows and draw distance. The recording sampled
the camera transform after each draw. Changes to passes began **only
after** movement. Streamed occlusion stayed off.

| Route | Distance m | Frames | Mean / slowest 60 FPS | Over 10 ms / reserve / 61 period | p95 / p99 / max ms | GPU MHz | Private / GPU GiB |
|---|---:|---:|---:|---:|---:|---:|---:|
| Saved | 308.82 | 1,840 | 61.23 / 49.78 | 1,801 / 1,721 / 696 | 21.936 / 26.323 / 31.482 | 2,220–2,535 | 4.39 / 1.65 |
| Apartments | 308.65 | 3,049 | 101.55 / 75.79 | 1,584 / 426 / 80 | 15.170 / 18.820 / 38.961 | 2,025–2,520 | 4.42 / 1.65 |

The launchers verified stable input identities. Preserve the memory
warnings. Clock spreads exceeded 10% and a source search overlapped part
of the apartment diagnostic. These are diagnostic results. Neither is
a promotion pair or evidence of physical display timing.

## The new query

Use the last 192 recorded camera poses on **one final resident revision**.
Disable game processing and freeze the simulation clock. Keep all eligible
world model pages with their original meshes and transforms. The saved
and apartment paths covered 34.02 and 18.11 m. The replay eye differed
from the recorded position by at most 0.173 mm. With eyes recorded to the
nearest millimetre the [shared 15 cm box](RUNTIME_PAGE_TRIALS.md#would-the-result-last-long-enough)
needed 184 and 54 refreshes. Neither recording had a box lasting seven
draws. This replay cannot establish the historical resident geometry
during travel, collision equivalence or hidden surfaces in other views.

* Store only a plane location per page. Reproject the full padded bounds
  from the current eye box. Check every required full cube and its
  publication again. An expired result immediately loses its authority.
* Search for new results in cyclic order among unproven pages. Keep
  unproven pages visible. Apply only changes to colour submission.
  Every page keeps its shadow role. No new occluders or worker threads.
* Run three policies against an independent full native search at every
  pose. One starts with a full search and never discovers new pages.
  Two start empty with 16 or 64 new searches per draw. Rotate their
  evaluation order. Compare all bits of the full search to the script
  implementation at every 32nd pose.

The [synthetic test](../reports/checks/20261215T100818069090Z/run.json)
passed 29 checks, including immediate restoration on wall removal, a
partial replacement, a camera crossing, a changed page bound, an oblique
wall outside the local memo, invalid state and zero discovery budget.
Across the two replays all 111,744 full page decisions were checked
against each policy for unsafe omissions. There were none. The 3,492
script comparisons agreed with the full native query. This establishes
consistency with the tested rule only.

## Query cost and retained work

Count a page once per pose where the geometric test proves coverage.
This measures potential omissions. A page may be outside the camera
or generate multiple submissions. Time the queries on prepared bounds
without drawing. One-time bounds preparation was 526 / 189 µs after
enumerating and sorting the final nodes. It excludes that enumeration.

| Route | Policy | Page omissions / potential | Share | Rechecks / expired | Entered / restored | Query median / p95 / max µs |
|---|---|---:|---:|---:|---:|---:|
| Saved, 442 pages | Full every pose | 5,889 / 5,889 | 100% | — | — | 721 / 858 / 1,324 |
| Saved | Initial only | 174 / 5,889 | 2.95% | 174 / 2 | 2 / 2 | 12 / 16 / 725 |
| Saved | 16 | 4,443 / 5,889 | 75.45% | 4,346 / 19 | 116 / 19 | 55 / 76 / 482 |
| Saved | 64 | 5,526 / 5,889 | 93.84% | 5,426 / 32 | 129 / 29 | 142 / 176 / 534 |
| Apartments, 140 pages | Full every pose | 197 / 197 | 100% | — | — | 287 / 319 / 482 |
| Apartments | Initial only | 0 / 197 | 0% | 0 / 0 | 0 / 0 | 12 / 14 / 278 |
| Apartments | 16 | 161 / 197 | 81.73% | 161 / 5 | 5 / 5 | 47 / 56 / 230 |
| Apartments | 64 | 189 / 197 | 95.94% | 189 / 6 | 6 / 6 | 141.5 / 169 / 836 |

An expired hint can be replaced during the same draw. Restores count
only pages returning to visible during the sequence. Reset the remaining
97 saved pages after the 16-search window. The largest saved update had
14 changes. Count limits bound discovery attempts, not elapsed time.

## Draw the moving view

A renders normally. B starts empty and searches up to 16 new pages per
draw. Check the actual hints against the independently prevalidated trace.
Restore the original flags after each sequence. Warm the first pose for
24 draws. First run A B B A with full 1080p RGB8 readbacks every 16th
pose. All 12 hashes per route matched across the four repetitions.
The final reference, counts, camera, page bounds and revision recovered.
No human moving-image review or live edit qualification is implied.

The [first attempt](../reports/checks/20261215T101029461131Z/run.json)
rejected all image windows before timing because it required four bytes
per pixel. Preserve it as invalid. The corrected run verifies the format,
dimensions, full byte count and raw hash. The viewport returned
6,220,800 bytes per RGB8 image.

Time A B B A B A A B separately, 192 poses each, no readbacks. Each
policy repeats its exact sequence of reported draw counts. The engine
can report counts and GPU durations late. Never infer the cost of a
particular object from the counter on one frame. The B interval includes
the live query, checking its output and changing the scene. The world
remains frozen. Do not compare these frame rates with gameplay.

| Route | Mode | Mean draws | Update median / p95 µs | Mean / median ms | p95 / p99 / max ms | Over 10 ms / late at 61 |
|---|---|---:|---:|---:|---:|---:|
| Saved | A | 5,132.01 | — | 8.282 / 8.099 | 10.014 / 12.006 / 13.432 | 39 / 0 |
| Saved | B | 5,096.65 | 104 / 141 | 8.466 / 8.234 | 10.559 / 12.324 / 14.891 | 60 / 0 |
| Apartments | A | 2,533.86 | — | 6.246 / 6.029 | 7.580 / 8.530 / 18.547 | 2 / 1 |
| Apartments | B | 2,533.76 | 87 / 129 | 6.240 / 6.019 | 7.536 / 8.608 / 20.078 | 1 / 1 |

Saved mean differences A minus B in consecutive pairs were −690, −138,
+60 and +31 µs. Apartment differences were −24, +172, +16 and −139 µs.
Even subtracting all of B's measured update time leaves its saved mean at
8.360 ms, 78 µs slower than A. This holds later work fixed. A real handoff
would still require integration and invalidation. In the last 32 saved
poses B removed 99.09 draws per pose on average and took 510, 289, 91
and 210 µs longer in the four comparisons. Sampling only the final
stationary pose would have led to the wrong priority.

**Decision.** Leave this version opt-in and uncommitted. Keep the
whole-page query for other measurements. Revisit only when a consumer
can reuse the same data across more expensive passes and can demonstrate
a net saving with restoration included. Preserve all shadow casters.
Charge the new design for any changed record between preparation and
draw. The [pipeline deficit](RUNTIME_PIPELINE_REPLAY.md) remains open.

## Reproduce

Use the [local build and storage procedure](RUNTIME_PAGE_TRIALS.md#reproduce).
The incremental structures debug library hash begins `f74aed240421`.
The [offline checker](../tools/analyze_page_trace.py) works on retained
receipts including archived data. Run from TerraForest.

```powershell
py -3 -B tools/run_godot_check.py static_placements --headless --timeout 120 --require PAGE_BEAM_CHECKS -- --page-beam-proof
$walk = @('--source','Wild_Forest','--seconds','30','--pacing','uncapped','--sprint-jump','--sample-clocks','--wait-idle','--page-trace')
py -3 -B tools/run_walking_lab.py @walk --start saved
py -3 -B tools/run_walking_lab.py @walk --start flats --building-front
foreach ($id in '20261215T101337609708Z','20261215T101624402066Z') {
    py -3 -B tools/analyze_frame_budget.py "reports/checks/$id" | ConvertFrom-Json | ForEach-Object { $_.page_trace }
}
```

A valid diagnostic exits 2 without a capacity pass. An invalid run exits
1. The [archived project compilation](../reports/project_script_compilation/9047f1afce9ef30c805c59a9c9d0bd542d7358d77c47c9f49291652b15b76ec2/summary.archive.json)
checked 1,946 scripts with unchanged inputs. All 28 [town sign checks](../reports/checks/20261215T102002159108Z/run.json)
passed. The [project checks](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
remain mandatory for promotion. New original diagnostic code uses 0BSD.
Original AI-assisted analysis of local project code and measurements.
No new assets or external dependencies.
