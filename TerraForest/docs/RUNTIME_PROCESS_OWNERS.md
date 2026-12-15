<!-- SPDX-License-Identifier: CC0-1.0 -->
# When one ground cell triggers nine batch checks

15 December 2026 · [Runtime plan](RUNTIME_FRAME_PLAN.md#a-shared-interest-and-collision-readiness) · [Earlier selection tests](RUNTIME_COVER_ADMISSION.md) · [Fixed-step work](RUNTIME_READINESS_PACKETS.md)

**Keep the natural placement cache. Test the cost of changing membership
after a cache hit.** On two full sprints, every ground-cover script
interval above 1 ms occurred on a retirement or a return from that cache.
The nine native batches together took more than another 1 ms on every
one of those frames. A faster way to decide *which terrain to load*
would leave much of this work intact.

The steady draw remains a separate priority. Even removing all measured
process callbacks from these timelines leaves 591 settlement and 107
apartment frames late. See the [render work](RUNTIME_SURFACE_WORK.md)
and [limits of overlapping simulation with drawing](RUNTIME_PIPELINE_REPLAY.md).

## Follow the same cells through two owners

Each column below covers a 30-second Wild Forest sprint with jumps,
uncapped, on an isolated Windows desktop with an exclusive runtime slot.
Forward+ at 1920 × 1080 and 1× render scale. The two expanded runs
match on source `d4c00440096c`, debug structures `ced9d1d8365c`,
debug world runtime `e5b616bf9694`, walking test `b2a548c4ce1b` and
save `7ea99014b9fe`. They used ordinary cover selection and retired-cell
reuse. No visual or gameplay changes were requested by the probe.

| Expanded diagnostics | [Saved settlement](../reports/checks/20261215T181324778430Z/run.json) | [Apartment street](../reports/checks/20261215T181603116656Z/run.json) |
|---|---:|---:|
| Frames / physics ticks | 1,625 / 1,804 | 2,019 / 1,807 |
| Frames with zero / one / multiple ticks | 26 / 1,395 / 204 | 263 / 1,709 / 47 |
| Retirements, frames / cells removed | 53 / 93 | 57 / 99 |
| Returns, frames / cells added | 75 / 75 | 82 / 82 |
| Frames with either change / late at 61 | 128 / 128 | 139 / 69 |
| Ground script over 1 ms on removal / return / neither | 31 / 72 / 0 | 37 / 80 / 0 |
| Seven or more batches selecting on a change | 121 / 128 | 133 / 139 |
| Selections on changes / all selections | 1,011 / 1,497 | 1,102 / 1,593 |
| Those lacking all three earlier triggers / elsewhere | 965 / 0 | 1,062 / 0 |
| Mean script + batch ms on change | 1.189 + 1.934 | 1.353 + 2.069 |
| Mean script + batch ms otherwise | 0.095 + 0.196 | 0.101 + 0.198 |

The three indicators are motion of at least four metres from the
batch's last selection, a dirty flag already set when focus was supplied,
and a radius change. Count each selected batch once even if indicators
overlap. **2,027 of 2,113** selections on change frames had none of
these indicators. The remaining 977 selections off those frames all
had at least one. This narrows the search to work after the focus update.
It does not prove that any particular selection or upload was redundant.
The batches evicted 658 and 708 pages on change frames.

**Look for reusable work inside a batch.** Among those 2,027
selections, 1,075 had neither an eviction during selection nor a page
waiting at its end, and no monitored write on the same batch during
the frame. Returns accounted for 771 and retirements for 304. Yet
only 13 of 267 change frames had no monitored write *anywhere* in
the nine batches. The four writes checked are upload, eviction, detail
mesh change and shadow change. Whole-frame reuse would miss much of
this opportunity. Absence of a write cannot authorize skipping a
visibility or collision decision. No candidate page was denied by
the budgets on these change frames, so exercise exhaustion separately.

The [script](../addons/world_ecosystem/ground_cover.gd) updates focus
before advancing retirement and scatter. It removes up to two cells,
or restores at most one natural cell after checking the input revision,
shelter, layers and authored poses. Removal touches the picker, collision,
fractures and species batches. Restoration uses the regular publication
path including exclusion checks. The [native record changes](../addons/structures/native/static_batch.cpp)
and [render membership updates](../addons/structures/native/static_streaming.cpp)
can invalidate selection even while the camera remains inside the
four-metre padding. The current [cache](FRAME_HEADROOM.md#retired-ground-cover-in-normal-play)
saves terrain requests without keeping those owners live.

## What accounts for the slow steps

Take only frames with exactly one physics tick and no measured terrain
LOD scheduling. Split by elapsed time before draw, using 10 ms as the
cut. Compare the mean process callback time on either side. Values
below are milliseconds, at most 10 ms before draw → over 10 ms.

| Interval | Settlement, 1,099 → 68 frames | Apartments, 1,352 → 119 frames |
|---|---:|---:|
| Process callbacks | 1.747 → 4.991 | 1.834 → 5.303 |
| Ground script | 0.136 → 0.618 | 0.146 → 0.658 |
| Nine native cover owners | 0.223 → 1.456 | 0.238 → 1.514 |
| Terrain, including receipt and staging | 0.205 → 1.380 | 0.154 → 1.382 |
| Native block world | 0.074 → 0.137 | 0.041 → 0.076 |
| Unattributed after all measured owners | 0.390 → 0.487 | 0.470 → 0.636 |
| Process thread cycles, millions | 4.28 → 12.23 | 4.49 → 12.87 |

The ground script, native cover and terrain together account for
**89.1% and 87.0% of the difference** in process time. These groups
were selected by elapsed time. The differences describe the samples,
not the savings available to a change. Only 28 of 68 and 42 of 119
slow frames in these groups had a retirement or return. Keep measuring
terrain receipt, staging, collision attachment and publication independently.
Across all one-tick frames, another 31 and 47 slow frames included terrain
scheduling.

Use the earlier [simultaneous work test](RUNTIME_FRAME_PLAN.md#2-test-shared-publication-without-changing-game-rules)
across **every** frame, with its inclusive threshold of at least
1 ms per owner. Terrain and native cover reached it together in 38
and 43 frames. Of these, 38 and 29 were late, 6 and 11 had measured
scheduling, and 5 and 12 had ground retirement or restoration. The
latter two conditions can overlap. No lake callback reached 1 ms.
This argues for separate tests of terrain receipt and ground changes
before adding a shared throttle. A queue cannot recover the steady draw
cost and may defer work needed for the next step.

### Keep the deadlines visible

| Full diagnostic intervals | Settlement | Apartments |
|---|---:|---:|
| Median / p95 / p99 / maximum ms | 17.568 / 24.614 / 31.384 / 40.568 | 14.539 / 19.705 / 24.142 / 41.313 |
| Slowest rolling 60 mean ms | 24.487 | 19.693 |
| Mean FPS / mean draw interval ms | 54.11 / 10.276 | 67.14 / 8.092 |
| Above 10 / 13.1148 / 16.3934 / 16.6667 ms | 1,625 / 1,625 / 1,130 / 1,040 | 2,009 / 1,477 / 480 / 418 |
| Above 10 ms / late at 61 if ground and native cover were free | 1,625 / 1,007 | 1,993 / 373 |
| Same, including free terrain callback | 1,625 / 889 | 1,984 / 299 |
| Same, with every process callback free | 1,625 / 591 | 1,793 / 107 |
| Mean recorder µs | 257 | 274 |
| Peak private commit / dedicated GPU GiB | 4.45 / 1.65 | 4.20 / 1.40 |

Subtract each disjoint interval once while holding all other times
and the tick sequence fixed. No rescheduling, new GPU measurements or
assumed improvement in later draws. The draw interval includes waits.
The recorder column excludes some observer work inside the callbacks.
Both runs warned about private memory. Neither qualifies for play.

Two earlier captures bracketed the same owners without cell counts or
the five native block phases. Of 1,844 [settlement frames](../reports/checks/20261215T180548892802Z/run.json),
112 had a ground script above 1 ms. All 112 also had more than 1 ms
of native cover work. The same held for all 118 such frames among
3,081 [apartment frames](../reports/checks/20261215T181026851502Z/run.json).
They averaged 61.32 and 102.54 FPS but missed 725 and 103 deadlines.
Source identities differed (`0d0fefcb7081` and `711230f8c1c4`).
The expanded diagnostics used different instrumentation. No pair here
estimates a change in game performance.

## Test membership changes before another selector

1. **Start from the existing reference.** Retain the current placement
   cache and the local [ordered admission and numeric reuse trials](RUNTIME_COVER_ADMISSION.md#applying-both-local-changes)
   as separate controls. Capture exact initial groups, placement IDs,
   before and after poses, bounds, view and revision events for a short
   out-and-back crossing. Include a neighbouring group shared by two
   cells. Key an edit by the identities actually touched. A 32 m placement
   cell need not own every render group to which it contributes.
2. **Prepare one native change record.** A producer supplies the region,
   old and new revision, ordered additions, removals and changed bounds.
   Stage the complete replacement in scratch storage, including affected
   partitions, reverse lookups and old owners that must retire. Keep the
   prior state on failure. On a hit reuse only unchanged numeric page data.
   Preserve filtering, ordered IDs, admission priority, fade birth times,
   shadow decisions, mesh detail and all original engine writes where
   required. Keep scene changes on the scene thread. No extra live ring.
3. **Prove when the smaller update is safe.** Compare against full
   selection on the *same* focus and state, including every still-pending
   page. Small camera motion can cross an admission boundary or reorder
   uploads even below four metres. Retain the full path whenever motion,
   an edit, shared group, exclusion, limit, changed projection, camera cut
   or missing input makes the affected set uncertain. Measure fallback
   frequency and its cost first. Reject an index whose upkeep or proof
   costs more than the work it replaces.
4. **Keep simulation authoritative.** Verify collision, picker, obstacle
   notifications and removals in their current tick and order. The
   [module interface](RUNTIME_EXTENSION_DESIGN.md) can submit typed
   edits and observe accepted revisions. Multiplayer sends accepted
   world changes and stable IDs. Each client owns its presentation
   membership. A camera return must never cause a replicated spawn.
   GDScript handles setup and UI. Batch validation, differences and
   selection stay native.
5. **Compare identical changes first.** Replay two unchanged controls
   then alternate reference and candidate. Compare all output arrays,
   queries, transitions, revisions, fallback, CPU time and cycles,
   allocations, peak bytes, queue ages and transfer work. Measure through
   the first consuming draw, including GPU time and delayed destruction.
   Exercise reversal, fast vehicles, zoom, camera cuts, occupied budgets,
   failed publication, removal and edits during a return. Then apply the
   [full comparison and review criteria](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
   to actual output. Keep the trial local while any criterion is open.

## Check the smaller block spikes separately

The [native block callback](../addons/structures/native/block_world.cpp)
averaged 80.74 and 40.04 µs. It exceeded 1 ms in 28 and 3 frames.
Its five sequential timers sum exactly to its outer timer on every
expanded frame. Residency peaked at 1,742 and 869 µs. The upload
phase peaked at 1,367 and 931 µs and passed 1 ms on 12 and zero
frames. Collision peaked at 1,077 and 1,524 µs. The upload phase
also checks the worker, looks in caches and starts work. The CPU cost
of preparing mesh arrays is only a subset. Keep residency, preparation,
engine publication and the consuming draw separable.
On [three fixed bakes](RUNTIME_BLOCK_STREAMS.md#compare-the-same-work)
bulk writes saved 47.6% of packing and checking cycles with equal
bytes. Keep that local proof. Test it on real bakes before attributing
any of the measured upload spikes to the array writer.

## Reproduce

From `TerraForest/` in this checkout, using the local, disabled
walking instrumentation and the matching debug libraries recorded above.

```powershell
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --process-owners --wait-idle
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --seconds 30 --pacing uncapped --sprint-jump --process-owners --wait-idle
py -3 -B tools/analyze_process_owners.py reports/checks/20261215T181324778430Z --summary
py -3 -B tools/analyze_process_owners.py reports/checks/20261215T181603116656Z --summary
py -3 -B tools/test_analyze_process_owners.py
```

Omit `--summary` to see every measured owner and group.
All four diagnostics returned 2 after successful engine checks because
they do not qualify for capacity. The [offline reader](../tools/analyze_process_owners.py)
also accepts the two earlier receipts and leaves their cell counts
unreported. Read the packed fields by position. In the first expanded
format the native block and model horizon fields have the same short
name in different positions. Decode the block tuple with its own prefix.

Nine pairs of scene markers bracket the script owners. The three
instrumented native owners report their own start and end. The nine
cover batches have separate native elapsed counters. Check ordered,
non-overlapping outer spans, nested stage bounds, the sum including
cover against the process interval, all 24 longest snapshots, frame
IDs, decoded length and SHA-256. Cover counters have no start stamp,
so the sum alone cannot prove ordering. Leave all unclaimed time in
the remainder. Ground size is sampled at callback entry and exit.
A retirement requires a loss of one or two cells. A restore attempt
can add zero or one. Unchanged counts alone cannot prove identical
placements. Queue depths and observed model changes are snapshots.
The [paging scheduler](../addons/structures/native/model_transfer_scheduler.cpp)
does not expose a writing count. The reader discards the zero reserved
field in the retained runs. The local recorder now uses a distinct
total jobs field and a prefix for the block phases.
Use the [storage limits](DEVELOPMENT_RETENTION.md#process-owner-traces-2026-12-15).

The [read-only inventory](RUNTIME_STORAGE.md#where-the-warnings-were-missing)
completed with zero scan errors and 9.48 GiB free, below the 10 GiB
warning and above the 2 GiB floor. Ordinary reports held 3,954.3 MiB
logical with 141.7 MiB available under their limit. The archive held
8,883.6 MiB, Git 6,065.4 MiB and generation reports 1,342.2 MiB.
Keep the limits and existing evidence. No save changes or bulk cleanup.

The [first script check](../reports/project_script_compilation/960ceddbbd5c37f5550b0d8f7aed66d41e30e35f9eda33ec5bb2cb78f433b26d/run.json)
compiled 1,951 files but rejected changing inputs. The
[repeat](../reports/project_script_compilation/2bc46b3d03f4efc5dd050187e83f0672c8d59c2cf8603bc94aae5938382e0014/summary.archive.json)
compiled all 1,951 with stable inputs and no diagnostics on the private
desktop. Use `py -3 -B tools/check_project_scripts.py` for current inputs.
All three launch-policy tests passed. A first 271-test tooling run during
other engine work missed a mocked resource monitor close and skipped one
test. The cause was not established. The exact test passed alone and the
expanded 273-test suite passed 272 with one skip because the host denied
symlink creation. No change to the resource monitor or launch gate.

Original AI-assisted study and measurements, CC0-1.0. New analysis and
test code, 0BSD. No new dependency or change to inherited terms.
