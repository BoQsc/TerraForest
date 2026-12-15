<!-- SPDX-License-Identifier: CC0-1.0 -->
# What a camera change costs before drawing

15 December 2026 · [Runtime plan](RUNTIME_FRAME_PLAN.md#3-reduce-work-created-by-a-moving-view) · [Earlier grouped draws](RUNTIME_SURFACE_WORK.md#test-the-existing-grouping-system-in-motion)

**Keep the faster view planner as a local option.** It made the same
visibility and surface choices in 6,101 frames of the experimental
grouped renderer. It cut the thread cycles used for planning by 41%
on settlement views and 63% on the apartment street in fixed replay.
During movement the saving repeated but whole-frame results were
mixed. Even subtracting the entire measured update leaves the fastest
settlement control at 15.05 ms on average. Measure which existing
pages change representation when one group changes and keep reducing
the cost of drawing the full scene.

This study compares versions of the **opt-in grouped renderer**.
It does not establish a win over ordinary play. The [earlier switch
from individual to grouped draws](RUNTIME_SURFACE_WORK.md#test-the-existing-grouping-system-in-motion)
reduced draw calls but increased misses. Keep the ordinary path,
full visibility distances, shadow casters, collision owners, lighting
and town title preparation. Leave streamed occlusion off.

## Test one operation at a time

The [native owner](../addons/structures/native/model_horizon.cpp) sees
a perspective view, six planes and ordered pages. It checks each
parent's visibility and transform, finds the page support point on
each plane, keeps a four-metre margin, then selects the original mesh
detail for each surface. A page may need several surface entries.
Only fully prepared surfaces may replace the originals.

* **Reference** reads planes through the engine array for every plane
  tested and starts a fresh vector of level indices for every visible
  page.
* **Planes** copies the six planes once and computes the interior side
  and which coordinates form each support point. Keep the same distance
  test, rejection order and fallback on an unexpected plane count.
* **Scratch** additionally reuses a single vector for the current view.
  Clear the previous choices on each page. Retain capacity only until
  the end of the call. Recompute every visibility and detail decision.
  No stale camera cache, persistent page pointers or new spatial index.

### Check the live answers

Use the reference for publication. After the measured update compare
each alternative's ordered page membership per source, per-bucket
ordered page and detail pairs, merged bounds for nonempty buckets,
and rejection flags. Give the check the admitted keys. It neither
creates GPU geometry nor applies its own answers. This verifies the
plans under observed admission, not the creation order of new keys at
a saturated budget. Neither route changed the source page roster.
Exercise geometry edits, parent changes and budget exhaustion separately.

| Private diagnostic | [Settlement with turns](../reports/checks/20261215T184942622182Z/run.json) | [Apartment street](../reports/checks/20261215T184545929122Z/run.json) |
|---|---:|---:|
| Frames / ticks | 4,106 / 3,838 | 1,995 / 1,804 |
| Comparisons / mismatches | 8,212 / 0 | 3,990 / 0 |
| Frames with changed groups / transform uploads | 1,889 / 1,509 | 130 / 126 |
| Group buffers sent / logical transform bytes | 11,288 / 3,439,248 | 277 / 150,864 |
| Frames with deferred sources / total deferrals | 197 / 1,634 | 1 / 12 |
| Mean planning / packing / send µs | 348.79 / 2.00 / 36.64 | 264.08 / 0.20 / 3.88 |
| Mean whole update / additional observation µs | 594.27 / 541.57 | 347.55 / 355.20 |
| Peak private / dedicated GPU GiB | 4.31 / 1.65 | 4.36 / 1.65 |
| Above 10 ms / late at 61 | 3,777 / 1,420 | 1,981 / 504 |
| Still above 10 ms / late if update and observation were free | 3,691 / 774 | 1,951 / 373 |

Subtract only disjoint measured spans, leaving later frames and all
other work fixed. The last row is a sensitivity check. Even this
unrealistic subtraction leaves most frames over 10 ms. Observer work
can perturb later frames. The check runs are unsuitable for comparing
gameplay speed.

## Replay the same views

Sample a view at most every 500 ms. At route end freeze the final
parent state, page roster and prepared geometry. Recompute all recorded
views against that state. Both runs had 1,288 tracked pages and 4,349
transforms. The recorded input tag distinguishes the fixed workload
inside each process. It includes runtime object IDs and does not
identify a saved world across launches. The sampled camera arrays
exist only in memory. Keep the save hash, route, build and measured
counts with the measurements. Fresh runs create new inputs.

| Fixed work, one sweep | Settlement | Apartments |
|---|---:|---:|
| Views / input tag | 126 / `f955c6b75e34bc30` | 60 / `ae159956bf981ba3` |
| Page visits / support-plane tests | 162,288 / 552,723 | 77,280 / 182,609 |
| Visible pages / pages accepted / surface entries | 59,215 / 58,346 / 91,065 | 13,215 / 12,810 / 19,126 |
| Engine plane reads, reference → either alternative | 552,723 → 756 | 182,609 → 360 |
| Level vector capacity increases, reference → scratch | 90,395 → 476 | 19,126 → 180 |
| Sum of newly requested capacities in bytes | 515,536 → 6,664 | 104,168 → 1,680 |
| Charged bytes / allowance at replay | 68,990,528 / 100,663,296 | 65,374,720 / 100,663,296 |

The untimed pass compares all three answers at every sampled view and
counts operations. No source was rejected in replay. Time planning
alone, reusing the same warmed keys and output vectors. Repeat each
sweep three times at the settlement and five at the apartments. Start
with two reference windows. Run all six permutations of the three
methods, with each method first, second and third twice. Compare once
per permutation and check the last plan after each timed window.
Exclude the two controls from method totals.

| Timing per view or window | Settlement | Apartments |
|---|---:|---:|
| Reference controls, ms per window | 83.582 / 105.229 | 35.847 / 32.165 |
| Median µs per view, reference → planes → scratch | 229.06 → 157.75 → 130.42 | 128.41 → 69.33 → 44.29 |
| Median cycles per view, same order | 567,916 → 390,555 → 319,376 | 316,035 → 170,126 → 109,570 |
| Thread CPU ms across six windows, same order | 531.25 → 359.38 → 312.50 | 250.00 → 125.00 → 46.88 |
| Minimum reference to scratch saving / control gap, ms per window | 30.183 / 21.647 | 18.699 / 3.682 |
| Same comparison in millions of cycles | 72.81 / 51.94 | 46.81 / 9.18 |

All twelve paired savings for the combined change exceeded the
respective initial control gaps in elapsed time and cycles. The
additional effect of scratch alone was smaller than the settlement
control gap in every pair. Keep the plane-only control. Thread CPU
time advanced in coarse 15.625 ms steps. The engine's reported static
memory was unchanged across each window. Capacity growth counts are
specific to the level vector. They exclude allocator overhead, maps,
the diagnostic histories and the renderer. Replay submits no draw.

## Drive the saved route without the comparison

Use Forward+ at 1,920 × 1,080 and render scale 1.0, uncapped. The
first 30 seconds cover three outbound and inbound sprint and jump
cycles. Return to the settlement and turn four times over another
32 seconds. Keep the 60 Hz simulation. A uses the reference, B the
combined planner. Both retain inexpensive counters. The observation
column measures additional work after the update. It excludes
history insertion, recording elsewhere and instrumentation overhead.

| Run | Frames / ticks | Median / p95 / p99 / worst ms | Worst 60 mean ms | Over 10 / 13.1148 / 16.3934 / 16.6667 ms | Mean FPS |
|---|---:|---:|---:|---:|---:|
| [A1](../reports/checks/20261215T185216635958Z/run.json) | 4,084 / 3,840 | 15.474 / 23.366 / 30.267 / 41.584 | 27.3378 | 3,682 / 3,163 / 1,406 / 1,268 | 63.84 |
| [A2](../reports/checks/20261215T185538349903Z/run.json) | 3,482 / 3,839 | 16.980 / 28.649 / 36.485 / 49.577 | 30.2705 | 3,452 / 3,356 / 2,063 / 1,914 | 54.46 |
| [B1](../reports/checks/20261215T185939492583Z/run.json) | 3,554 / 3,839 | 16.890 / 27.562 / 34.198 / 59.389 | 27.4502 | 3,526 / 3,198 / 1,999 / 1,872 | 55.58 |
| [A3](../reports/checks/20261215T190327228172Z/run.json) | 3,296 / 3,839 | 18.485 / 27.080 / 33.234 / 59.375 | 28.5704 | 3,296 / 3,241 / 2,419 / 2,317 | 51.55 |
| [B2](../reports/checks/20261215T190725503010Z/run.json) | 3,155 / 3,843 | 19.368 / 29.851 / 35.338 / 53.224 | 29.9442 | 3,155 / 3,088 / 2,317 / 2,258 | 49.28 |

| Run | Mean plan / update / observation µs | Update p95 / p99 / worst µs | Over 1,500 µs | Deferred frames, sprint / turns | Source deferrals | Peak private / dedicated GPU GiB |
|---|---:|---:|---:|---:|---:|---:|
| A1 | 348.27 / 605.04 / 10.88 | 1,524 / 1,907 / 3,035 | 234 | 6 / 219 | 2,106 | 4.311 / 1.653 |
| A2 | 381.36 / 692.28 / 12.83 | 1,677 / 2,297 / 3,763 | 365 | 4 / 346 | 4,479 | 4.323 / 1.653 |
| B1 | 245.34 / 532.80 / 11.47 | 1,530 / 1,979 / 2,950 | 200 | 6 / 190 | 1,673 | 4.360 / 1.650 |
| A3 | 390.99 / 709.74 / 12.82 | 1,611 / 2,111 / 3,535 | 311 | 11 / 278 | 2,994 | 4.333 / 1.653 |
| B2 | 257.20 / 580.75 / 12.81 | 1,578 / 2,044 / 3,283 | 228 | 6 / 215 | 2,312 | 4.363 / 1.652 |

### Separate the sprint and turns

Exclude the first and last second of each continuous section when
summarizing approximate GPU clocks. The short return has no interior
sample. A single median for A2 would suggest a close match with B1,
even though the sprint medians differed by more than a factor of three.

| Run | Sprint MHz, median (min–max) | Turns MHz, median (min–max) |
|---|---:|---:|
| A1 | 2,475 (2,070–2,520) | 2,497.5 (1,875–2,520) |
| A2 | 2,482.5 (780–2,520) | 780 (780–2,130) |
| B1 | 780 (780–2,130) | 795 (780–1,020) |
| A3 | 780 (780–1,095) | 825 (780–1,050) |
| B2 | 810 (780–975) | 795 (780–945) |

Match reciprocal nearest positions within 25 cm in the same phase,
with the same grounded flag, yaw within 0.01 radians and one physics
step. Keep whole routes above. This subset drops stalls with multiple
steps. Equal counts require the same tracked pages, planned pages
and surface entries by count only. Use the live comparisons above
for identity and order. The table keeps the reference on the left
even for the reverse run.

| Subset | Pairs / equal counts | Lower plan / lower interval on right | Mean plan µs | Mean update µs | Mean draw ms | Mean interval ms | Late at 61 |
|---|---:|---:|---:|---:|---:|---:|---:|
| A1 → A2 sprint | 1,258 / 1,210 | 676 / 670 | 369.25 → 362.51 | 498.80 → 488.06 | 8.706 → 8.683 | 16.794 → 16.571 | 537 → 520 |
| A2 → B1 sprint | 950 / 909 | 905 / 211 | 361.09 → 250.47 | 486.47 → 383.26 | 8.625 → 10.250 | 16.535 → 18.569 | 393 → 727 |
| A1 → B1 turns | 745 / 488 | 700 / 284 | 337.26 → 238.66 | 746.60 → 668.85 | 7.360 → 8.097 | 15.439 → 16.229 | 237 → 305 |
| A3 → B1 sprint | 714 / 685 | 689 / 453 | 405.87 → 249.43 | 545.87 → 377.97 | 10.577 → 10.410 | 19.428 → 18.607 | 616 → 528 |
| A3 → B1 return | 75 / 75 | 71 / 27 | 369.19 → 238.79 | 458.64 → 331.39 | 9.288 → 10.052 | 16.888 → 17.818 | 44 → 57 |
| A3 → B1 turns | 774 / 501 | 743 / 572 | 371.24 → 236.00 | 852.72 → 653.85 | 8.662 → 7.941 | 17.489 → 16.071 | 483 → 302 |
| A3 → B2 sprint | 554 / 508 | 527 / 175 | 404.70 → 266.55 | 547.90 → 408.36 | 10.700 → 12.011 | 19.561 → 20.876 | 482 → 523 |
| A3 → B2 return | 62 / 62 | 60 / 5 | 358.16 → 253.03 | 444.52 → 345.98 | 9.183 → 11.305 | 16.682 → 19.520 | 35 → 60 |

There are no qualifying turn matches for A2 against B1. Keep the
distance limit. In the closer B1 then A3 comparison, planning fell
on 689 of 714 sprint pairs, well beyond the mean shift between
controls A1 and A2. B1 missed fewer deadlines on the paired sprints
and turns but more on the short return. Its full-route p95, p99 and
worst interval were slightly higher than A3. The B1 comparisons
reuse the same frames. They are not independent repeats.

**The planner saving repeated. The frame saving did not.** With
similar median clocks, the A3 then B2 sprint comparison saved
0.138 ms of planning but added 1.311 ms in the draw. Only 175 of
554 intervals became shorter. No turns qualified for this pair.
Even comparing B1 with B2 on 535 matched sprint positions, the draw
grew from 10.267 to 11.883 ms with the same implementation. Avoid
attributing that shift to the planner. The repeat also shares A3
with the preceding comparison. Count rates as well as misses.
B2 missed 73.44% of its frames compared with 73.39% for A3.
All five complete runs fail qualification.

## How much work remains

Subtract the timed grouped update and its observation on each frame,
then find the worst consecutive 60 again. This holds submission,
synchronization, future work and all other costs fixed. It cannot
predict a different renderer's speed. The draw interval includes waits.
It is not a measurement of GPU execution alone.

| Run | Remaining mean ms | Over 10 / 13.1148 / 16.3934 ms | Worst 60 frames and phase | Mean outside draw + draw = remaining ms |
|---|---:|---:|---|---:|
| A1 | 15.047 | 3,657 / 2,996 / 1,071 | 5,264–5,323 repeated turn | 12.946 + 12.897 = 25.843 |
| A2 | 17.658 | 3,433 / 3,319 / 1,746 | 5,621–5,680 repeated reverse | 15.647 + 13.005 = 28.652 |
| B1 | 17.448 | 3,506 / 3,083 / 1,756 | 3,835–3,894 third retreat | 13.207 + 13.750 = 26.957 |
| A3 | 18.677 | 3,296 / 3,170 / 2,177 | 2,381–2,440 first retreat | 16.321 + 11.425 = 27.746 |
| B2 | 19.698 | 3,155 / 3,027 / 2,172 | 2,334–2,393 first retreat | 17.242 + 12.089 = 29.331 |

Even in A1, the fastest control, drawing alone exceeded 10 ms on
309 frames and 16.3934 ms on 14. Its worst remaining window still
needs 9.45 ms less work per frame on average just to reach the
61 FPS deadline. Each side alone exceeds the entire 10 ms design
target in that window. The [driver](RUNTIME_DRAW_COSTS.md) and
[process owner](RUNTIME_PROCESS_OWNERS.md) investigations must
continue alongside the local planner improvement. Retest the
highest-cost sections in both directions. A single fixed camera
misses the shift between rotation and retreat.

## Check the cost of changing representation

On the 196 B1 frames with a deferred source, 180 missed 61. The
average 1,765.49 µs update breaks down as follows.

| Timed work on those frames | Mean µs |
|---|---:|
| Camera and parent setup | 56.76 |
| Clear lists, test pages, choose surface detail and group | 320.89 |
| Pack transforms | 14.92 |
| Create or update buffers, bounds, bookkeeping and metadata | 254.74 |
| Balance, including comparisons, invalidation and reactivation | 1,118.18 |

This balance also averaged 994.50 and 973.48 µs on deferred frames
in A1 and A2. B2 measured 1,118.10 µs across 221 deferred frames.
Timing the copy loop more finely is unlikely to explain
these frames. The balance is **unattributed**. The counters cover
requested transforms at 48 bytes each, not physical GPU traffic.
B1 sent 11,042 buffers with 3,365,904 logical bytes. On 1,422
publication frames and their next two frames, the draw averaged
9.237, 9.282 and 9.241 ms. These windows overlap and the final
offset covers 1,421 frames. Even the 1,769 frames without changed
sources averaged 9.163 ms drawing and missed 61 on 945 frames.
These associations do not identify the first GPU consumer.

### Test changes to existing groups

The [next experiment](RUNTIME_PAGE_BINDINGS.md) verified the common
page sets, tested retained bindings in motion and interrupted actual
uploads. It also bounded the number of groups hidden and shown again
with identical membership. The remaining steps include testing those
groups, geometry changes, late results and recovery.

A source supplies geometry to several buckets. One changed list or
detail level can hide all active buckets of that source. The current
owner walks every previously represented page to restore its original
mesh or shadow mode. It then prepares changed buffers, enables the
ready buckets and visits every planned page again. Exhausting the
cooperative 1,500 µs allowance leaves originals available. The limit
does not interrupt the initial scan or an engine call already in
progress. A source may have sent buffers before deferral.

B1 turns alone made 81,689 restore and 81,690 apply visits. These
are list lengths. They do not prove that the two sets overlap or that
a setter changed anything. Test that directly before designing a new
index or dividing the world into smaller pieces.

1. **Count the overlap before mutation.** Shadow the reference owner.
   Merge its ordered old and new page IDs per source, retaining
   generation and parent identity. Check the actual base mesh handle,
   shadow mode and group visibility. Count reads and successful writes
   separately for unchanged, entering, leaving and rejected members.
   Time comparison, invalidation, preparation, activation and retirement
   separately. Compare the resulting state after every transition.
2. **Change only proven differences.** If the common set is expensive,
   leave unchanged ready buckets active. Hide buckets before overwriting
   their storage. Activate a replacement only after every required
   surface, detail, transform, bound and picking reference for that source
   is ready. Restore leaving pages and apply entering pages. For a common
   page, require the expected mesh and shadow state. Preserve original
   shadow-only casters. Fall back to the full original source on a
   mismatch, edit, missing node, changed parent or partial failure.
   Keep the same memory allowance, including staged and retired data.
3. **Prove recovery.** Force rejection before and after each upload.
   Reverse the camera, move the parent, edit and remove geometry, reuse
   a slot, unload a cell and reconnect a guest. Check ordered membership,
   bindings, bounds, silhouettes, shadows, picking and real interactions.
   A stale or incomplete plan must never remove the last valid original.
   Keep simulation, saves, collision and replicated identity independent
   of this visual representation. Try a second data-only package without
   adding an asset-specific branch or a per-frame script callback.
4. **Return to ordinary play as the control.** Recheck fixed work,
   engine submissions, GPU time and queue waits. Require three alternating
   full-quality pairs on each route at comparable clocks, with the
   probes off, budgets intact and no regression in cadence, memory,
   coverage or moving presentation. Human review, integrated content
   loads and the [return criteria](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
   remain open. No runtime trial or binary is approved for commit.

## Reproduce

From `TerraForest`, use the existing, uncommitted structures debug
build and walking diagnostic. A clean checkout can analyze available
receipts. New captures require the local trial. Compare source,
engine, test, binary and save hashes before treating runs as a set.
The initial jobs used working source `e836a9d9ef5b`, save
`7ea99014b9fe`, test `6c0c0b2e774b`, engine `12310c74bdda` and
structures debug `37160443788d` (SHA-256 prefixes). Use the private
launcher and [bounded retention](DEVELOPMENT_RETENTION.md#view-planning-2026-12-15).
Only if that addon needs rebuilding, coordinate the build first and run

```powershell
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from development_storage import admit; admit(report_bytes=2097152,scratch_bytes=67108864,world_bytes=0)"; if ($LASTEXITCODE -eq 0) { py -3 -B tools/build_native.py --addon structures --target template_debug }
```

Check both routes before measuring without the second planner. The
`planes` option isolates plane reuse. Omit the view plan option and
all other renderer trials for ordinary play.

```powershell
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --view-plan check --turn-sweeps --wait-idle
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --seconds 30 --pacing uncapped --sprint-jump --view-plan check --wait-idle
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --view-plan reference --turn-sweeps --wait-idle
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --view-plan scratch --turn-sweeps --wait-idle
```

A valid diagnostic missing the absolute goal exits with code 2.
Require an unchanged source, successful private engine exit, exclusive
runtime slot, valid route and verified frame history. Analyze the
existing evidence with the [offline reader](../tools/analyze_view_plan.py).

```powershell
py -3 -B tools/analyze_view_plan.py reports/checks/20261215T184942622182Z --summary
py -3 -B tools/analyze_view_plan.py reports/checks/20261215T185538349903Z --compare reports/checks/20261215T185939492583Z --summary
py -3 -B tools/test_analyze_view_plan.py
```

The [private script check](../reports/project_script_compilation/03478971c455c2cce4d1c30ba448963ca01aba5bd25d77b18bd7fc1b47edb659/summary.archive.json)
compiled all 1,953 managed scripts with unchanged inputs. Compilation
does not exercise individual test bodies or verify visual equivalence.

Original AI-assisted project analysis and text under CC0-1.0.
Original new code under 0BSD. No new dependency or imported asset.
Existing [license exceptions](LICENSE_INVENTORY.md) are unchanged.
