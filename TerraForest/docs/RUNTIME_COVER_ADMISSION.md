<!-- SPDX-License-Identifier: CC0-1.0 -->
# What changes when ground cover streams?

15 December 2026 · [World architecture choices](RUNTIME_WORLD_REVIEW.md#next-proofs-in-order) · [Earlier longest frames](RUNTIME_SPRINT_POSITIONS.md#do-the-cover-batches-become-expensive-together)

**Keep the page-order experiment local.** Repeated selection is
expensive on specific frames. The native owners already keep their
groups, layouts and resident IDs in spatial key order. All candidates
fit in both observed sprints. Test a linear walk of those ordered
records and sort only the waiting uploads. Retain the exact old
allocator when admission order can affect coverage.

## Follow changes for a complete sprint

Two isolated 30-second Wild Forest sprints used save `7ea99014b9fe`,
source `8df2366541ba`, debug structures `795bba4964f1`, Forward+ at
1920 × 1080 and 1× render scale. The nine ordinary batches ran without
the earlier reuse switch. Neither run published streamed occluders.
No change to the original world. These are diagnostic intervals, with
observer cost, variable clocks and private memory warnings.

| Full-quality movement | [Saved settlement](../reports/checks/20261215T110401200347Z/run.json) | [Apartment street](../reports/checks/20261215T110651033768Z/run.json) |
|---|---:|---:|
| Frames | 1,879 | 3,276 |
| Mean / slowest 60 FPS | 62.55 / 40.03 | 109.05 / 61.03 |
| Above 10 ms / above 1⁄61 s | 1,771 / 553 | 1,307 / 82 |
| Frames with 7–9 selectors / late | 173 / 169 | 187 / 32 |
| Frames with 1–6 selectors / late | 46 / 24 | 29 / 2 |
| Frames with no selections / late | 1,660 / 360 | 3,060 / 48 |
| Mean combined callback ms at 7–9 / none | 1.956 / 0.100 | 1.841 / 0.073 |
| Still above 10 ms / above 1⁄61 s if all nine callbacks were free | 1,769 / 433 | 1,256 / 64 |

In both runs the nine callbacks together averaged less than 0.3 ms
across the whole sprint. On frames with at least seven selections they
averaged more than 1.8 ms. Hold the rest of each interval fixed for the
free-callback calculation. This cannot predict future draw, physics or
queue timing. Reducing the bursts cannot close the [steady frame gap](RUNTIME_PIPELINE_REPLAY.md).

| Ordinary native work | Saved | Apartments |
|---|---:|---:|
| Selection calls | 1,521 | 1,606 |
| At least 4 m since last selection | 377 | 442 |
| Group entries / within range and unlocked | 130,491 / 107,466 | 138,247 / 107,600 |
| Candidate pages / denied by budgets | 332,288 / 0 | 308,273 / 0 |
| Selection with no eviction or new waiting page | 709 | 793 |
| Selection with no monitored output write on that owner in the frame | 621 | 723 |
| Uploads / evictions across all frames | 1,934 / 1,929 | 2,148 / 2,148 |
| Transform bytes uploaded | 4,958,336 | 5,450,368 |
| Reconstructed detail records / checked cached records | 283,287 / 917,105 | 299,010 / 1,228,549 |
| Detail mesh switches / shadow writes during selection | 2,275 / 1,413 | 2,339 / 1,154 |
| Peak waiting pages / waiting and retired at end | 43 / 0 | 48 / 0 |

Counts of records are visits, including repeats. Motion exceeded the
four-metre threshold on only about a quarter of selections. Positions
alone cannot identify why a batch was dirty. The two routes retained
82% and 78% of visited groups respectively. A shared coarse bound would
still have to examine most of them. Defer that extra spatial index.
The no-write check excludes uploads, evictions, detail mesh switches
and changes to existing shadow settings on the same batch during the
frame. It does not exclude other engine work, prove a page can safely
be skipped or count what the device rendered.

## Preserve order only where it matters

The [partition builder](../addons/structures/native/static_render_layout.cpp)
emits increasing subcell and page keys within a group.
[Selection](../addons/structures/native/static_streaming.cpp) starts
from a sorted group map. For a candidate group the logical charge is
the ceiling of its total instances divided by page capacity. Bytes
are instance count times stride. Both are nonnegative and monotonic.
If the sum for **all** groups fits both limits, every prefix also fits,
including in the original nearest-first traversal. No partial-page
exception is required. The order can still affect which upload appears
next, so keep that order exactly.

Walk candidate groups, partition layouts and resident IDs together.
Only new or changed-size pages enter a distance-sorted list with group
and page tie breaks. Keep visible keys ordered and retire missing pages
in the usual order. On any pressure, discard the scratch result before
touching live state. Run the existing allocator including its retained
prefix policy. Use the existing owner for attachments, collision, picking,
shadows and teardown. No extra permanent spatial index.

The check mode computes both plans before application. Compare the
ordered membership, number of candidates, exact bytes and logical page
charge, plus **every waiting key in upload order**. Leave the original
plan in control. The apply mode uses the new order. The previous
[detail reuse experiment](RUNTIME_FRAME_TRIALS.md#can-ground-cover-reuse-existing-page-data)
is independently selectable. A matching list before upload may still
require a full rebuild after one new page arrives.

## How much can coordinating publications recover?

The [terrain process callback](../addons/volumetric_terrain/terrain_stream.gd)
receives results, stages publication and later runs its LOD schedule,
cut and eviction in order. Count those three elapsed timers plus the
nine separate native cover callbacks. Verify the sum fits the process
callback interval in every sample. Exclude nested timers such as
individual collision attachments and ground-cover publication. This
captures part of the work at the scene boundary. Other stages, physics
callbacks and results consumed later remain in the interval.

Hold every interval and step in place. Subtract the named timers once
per frame and find the slowest rolling 60 again for **each** scenario.
Values are slowest 60 FPS and count still missing 61. The last row
removes the entire recorded process callback interval instead, including
work outside terrain and cover.

| Assumed free work | Saved FPS / misses | Apartments FPS / misses |
|---|---:|---:|
| None | 40.03 / 553 | 61.03 / 82 |
| Nine cover callbacks | 40.82 / 433 | 62.53 / 64 |
| Three terrain timers | 41.48 / 467 | 62.13 / 72 |
| Both sets | 42.33 / 343 | 63.69 / 57 |
| Every process callback | 46.18 / 206 | 72.13 / 31 |

Treat the four groups as cover, receipt, staging and scheduling.
On 61 saved frames at least two groups each reached 1 ms. Of those,
58 were late. At the apartments 7 of 28 such frames were late. Most
misses occurred elsewhere. Simultaneous selection usually did involve
some real work. At least one of the four observed writes occurred on
168 of 173 saved and 174 of 187 apartment frames with seven or more
selectors.

On these timelines even free work in both measured systems adds only
2.30 and 2.66 FPS to the slowest windows. Both routes would still
have late frames. A shared optional deadline can limit individual
spikes. Measure its [actual cost](FRAME_HEADROOM.md#comparing-system-cost).
Do not book the difference as available time. Real savings could
also affect subsequent ticks or draws. The next comparison needs to
measure those effects and the steady cost of submitting the same
geometry in several passes.

## How much slow work belongs to terrain scheduling?

The [terrain owner](../addons/volumetric_terrain/terrain_stream.gd)
normally schedules every 0.10 s in play. Its request stage includes
native planning, cancellation of stale mesh jobs and submission of
new jobs. Coverage and eviction follow. It is unsafe to attribute
the whole request stage to traversal or to count the nested stages
again. A 3.226 ms request stage on one long [settlement frame](../reports/checks/20261215T150058137066Z/run.json)
motivated a check of the complete cover traces.
Use positive scheduling durations to count events. The last column
counts events on single-step frames exceeding 10 ms **before** draw,
divided by all such frames.

| Observed route | All frames | Scheduled | At least 1 ms | Median / p95 / max µs when scheduled | On slow single steps |
|---|---:|---:|---:|---:|---:|
| [Settlement](../reports/checks/20261215T110401200347Z/run.json) | 1,879 | 277 | 61 | 744 / 1,311 / 2,234 | 26 / 97 |
| [Apartments](../reports/checks/20261215T110651033768Z/run.json) | 3,276 | 288 | 53 | 749.5 / 1,251 / 1,791 | 13 / 38 |
| [Settlement with cover trial](../reports/checks/20261215T115603599143Z/run.json) | 1,799 | 276 | 64 | 753 / 1,362 / 2,144 | 31 / 111 |
| [Apartments with cover trial](../reports/checks/20261215T114018168881Z/run.json) | 2,910 | 284 | 72 | 780.5 / 1,394 / 1,948 | 15 / 81 |

Only the 24 longest frames per route have the three nested timers.
Six of the first settlement's 24 had scheduling. Requests accounted
for 6.343 of 8.796 scheduled ms there. Six of 24 at the apartments
had it, with 6.712 of 7.407 ms in requests. These selected frames
cannot estimate the usual split. Of the 327 slow single steps in
all four records, 242 had no measured schedule. Separate the three
request operations if changing the terrain planner. For the wider
frame problem, first account for actual costs in the remaining
process callbacks on frames with and without scheduling. The
[follow-up](RUNTIME_PROCESS_OWNERS.md#what-accounts-for-the-slow-steps)
measures that split and identifies a second burst when cached
placements return to the active batches.

## Same-frame proof and limits

The [ordinary comparison](../reports/checks/20261215T111250783049Z/run.json)
and [comparison against reuse](../reports/checks/20261215T111403559594Z/run.json)
alternate which of two native owners receives the trial. Each window
uses 24 focus changes and two fields of view. Values are medians of
eight window means in µs. Wins compare the two owners in each window.
Compare within one row and one reference only.

| Pages | Reference | Total reference → combined | Wins | Selection reference → combined | Wins |
|---|---|---:|---:|---:|---:|
| 256 | Ordinary | 216.10 → 78.08 | 8 | 88.92 → 57.10 | 8 |
| 512 | Ordinary | 422.71 → 116.42 | 8 | 163.48 → 92.83 | 8 |
| 1,024 | Ordinary | 893.46 → 209.42 | 8 | 340.12 → 179.48 | 8 |
| 256 | Earlier reuse | 105.12 → 71.94 | 4 | 85.38 → 52.69 | 5 |
| 512 | Earlier reuse | 162.94 → 114.69 | 4 | 140.17 → 92.17 | 7 |
| 1,024 | Earlier reuse | 305.10 → 205.96 | 8 | 276.23 → 176.96 | 8 |

The combined treatment fits all three stable sets. Every timed
selection matched transforms, bounds, counts, mesh identity and shadow
mode. Switching owner order matters. Only the largest size won every
window against the earlier trial. Quoting the largest ordinary gain
as the incremental value of ordered admission would overstate it.

The [fixture](../tests/static_lod_cache.gd) also compared edits,
shadow policy, parent changes, mass eviction, pooled nodes and refill.
Child order differed on 44 of 55 refill frames at both larger sizes
in each run. Page contents by location and final authoritative packet
matched. Preserve this distinction for image review. Separate 65-frame
cases used simultaneous ordinary, check and apply owners with tied
distances and two-instance pages. They covered full admission, two
logical pages and a 320-byte ceiling, one upload per frame, a radius
change, moves and removal. All compared contents, deferred counts,
pending counts, upload bytes, evictions and snapshots agreed. The
[first test](../reports/checks/20261215T111204242078Z/run.json) failed
to parse because a fixture vector lacked a declared type. No comparisons
ran on that attempt.

## Live order checks

At the [saved settlement](../reports/checks/20261215T111518194747Z/run.json),
source `216fc70868bf` and debug structures `68abdaf8d984`, every one
of 1,577 selections agreed over 344,647 candidates. None required
fallback. Across 1,693 frames pending work peaked at 41 pages and
drained by the end. This is a correctness observation. The run did
extra work to compare both plans, GPU clocks were 780–990 MHz versus
2,130–2,535 MHz in the earlier control and 1,021 intervals missed 61.

Reject the first two apartment attempts. The [first](../reports/checks/20261215T111826600451Z/run.json)
overlapped changes to the Godot process helpers. The [repeat](../reports/checks/20261215T112235083312Z/run.json)
overlapped a project script check and a change to the generation
coordinator. The [third attempt](../reports/checks/20261215T113726377113Z/run.json)
with stable inputs agreed on all 1,600 selections and all 308,003
candidates. None required fallback. It ended with no waiting pages
and two retired pages. Its 3,324 intervals included 60 misses at
61 FPS, of which 54 also missed 60 FPS. Use the tighter threshold
throughout.

### Applying both local changes

The [apartment trial](../reports/checks/20261215T114018168881Z/run.json)
used the same source fingerprint `2e518f99a32d` as the third check.
Both had GPU clock ranges of 1,950–2,535 MHz. These are separate
diagnostics. Check mode computes both plans and cannot serve as a
timing control. The original observation used another build. Do not
attribute the following differences to a single change.

The candidate admitted 308,079 pages across 1,603 selections without
fallback. Of 736 pre-upload matches, 232 still triggered a rebuild
after selection. Pending work peaked at 50 pages. Waiting and retired
counts both reached zero. Uploads and bytes matched the third check
at 2,147 and 5,450,304. On 186 frames with seven or more selectors,
the nine callbacks averaged 1.491 ms, including 0.722 ms in selection.
The earlier control had 187 such frames at 1.841 and 0.906 ms.

Across all 2,910 intervals the mean was 96.87 FPS and the slowest
60 ran at 52.79 FPS. There were 1,532 intervals above 10 ms and
173 misses at 61 FPS. Of the 24 longest frames, only four selected
any cover. Frame 2,649 lasted 89.399 ms, with one tick, no cover
selection, 25 µs across the nine callbacks and 22 µs in the three
terrain timers. A further 74.339 ms elapsed between the end of
process callbacks and the start of drawing. Thread cycles in that
span were 2.06 million against a median 0.48 million, while elapsed
time rose from 0.197 ms. Determine which thread ran or waited then.
Cycles and delayed GPU samples cannot identify who caused the stall.

Reject the [first settlement apply run](../reports/checks/20261215T114607166883Z/run.json).
The Godot process helper changed during capture.
The [repeat](../reports/checks/20261215T115603599143Z/run.json)
with stable inputs `8080025ae65e` and GPU clocks of 2,160–2,535 MHz
admitted all 343,032 candidate visits over 1,571 selections. Of 719
matches, 269 rebuilt later in the same frame. The waiting list peaked
at 42 pages and both waiting and retired work drained. The 179 busy
frames with seven or more selections averaged 1.462 ms across the
nine callbacks, including 0.701 ms of selection.

Of 1,799 frames, 1,760 exceeded 10 ms and 774 missed 61 FPS.
The mean reached 59.79 FPS and the slowest 60 reached 47.20 FPS.
The longest interval was 40.902 ms, including two ticks, 15.660 ms
in physics callbacks and 15.435 ms drawing. Fifteen of the longest
24 frames selected cover, but **569 late frames had no selections**.
Both trials crossed the private memory warning at 4.49 and 4.35 GiB
respectively. Keep the two changes local. Require matched full-quality
pairs, stable clocks, memory checks, interaction and moving image review
before considering adoption. Child order remains a specific review item.
The [moving image and picking checks](RUNTIME_COVER_FIDELITY.md)
matched with common fade times on 207 pages. The [larger refill checks](RUNTIME_COVER_FIDELITY.md#does-changing-pooled-child-order-affect-the-image)
also matched all images including 1,056 reordered pairs. Live-time
checks failed even in the smaller unchanged control.
The separate [town lettering check](../reports/checks/20261215T120056406116Z/run.json)
passed all 28 assertions. Sign preparation and occlusion policy did not change.

## Reproduce

From `TerraForest`, reuse the main checkout and a matching debug
build. The native recorder and selector, GDScript fixture, walking
switches and DLL are local experiments. The offline reader also works
on the archived captures without these changes. Before rebuilding a
changed signature, use the [existing build and storage procedure](RUNTIME_PAGE_TRIALS.md#reproduce).
Use isolated rendering. Wait until build and other capture slots are
free. The walking launcher reserves its ordinary 2 MiB per run. A
bounded in-memory array of at most 8,192 rows of 42 signed 32-bit
fields has a 384 KiB compressed limit before base64 encoding, with no
images, saved worlds or separate files.

```powershell
$fixture = @('tools/run_godot_check.py','static_lod_cache','--isolated-render','--timeout','150','--require','STATIC_LOD_CACHE failures=0','--','--cover-reselect','--ordered-admission')
py -3 -B @fixture
py -3 -B @fixture --against-reuse
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from maintain_homestead_captures import maintain; maintain(apply=True,only_family='static_lod_cache')"
$walk = @('tools/run_walking_lab.py','--source','Wild_Forest','--seconds','30','--pacing','uncapped','--sprint-jump','--sample-clocks','--wait-idle')
foreach ($route in 'saved','flats') {
    $location = @('--start',$route)
    if ($route -eq 'flats') { $location += '--building-front' }
    py -3 -B @walk @location --cover-trace
    py -3 -B @walk @location --cover-order check
    py -3 -B @walk @location --cover-trace --cover-order apply --cover-reselect
}
py -3 -B tools/analyze_cover_trace.py reports/checks/20261215T110401200347Z
```

Exit 2 from the walking lab records a valid diagnostic without
capacity qualification. Exit 1 requires investigating the receipt.
The [offline reader](../tools/analyze_cover_trace.py) requires a valid
uncapped diagnostic, reconciled steps and elapsed time, exactly one
callback per owner per interval and a matching payload checksum. It
compares each frame ID and the combined native timers against the
independently retained per-batch readings on the 24 longest frames.
The `schedule` section cross-checks the outer timer on each of those
frames and requires its three nested timers to fit within it.
`stable` measures no evictions in selection and no uploads queued by
it. `prepared` counts retired pages at callback entry. The five
separate scene timers are existing named stages. They may overlap.
Never add them to native callback timings.

New original probes and offline tools use 0BSD. Original AI-assisted
analysis of TerraForest code and measurements. No imported assets,
source, libraries or changes to inherited terms.
