<!-- SPDX-License-Identifier: CC0-1.0 -->
# Independent collision queries for a shared world

15 December 2026 · [Runtime architecture](RUNTIME_FRAME_PLAN.md#a-shared-interest-and-collision-readiness) · [Earlier grouping trial](RUNTIME_FRAME_TRIALS.md#can-many-consumers-share-collision-work)

**Prepare the input once at the owner that already knows which
queries are independent.** A native read of a collection's live
transform can serve many independent boxes in one synchronous call.
The current owner still needs each original box, the same coordinate
conversion and a separate readiness answer for each caller. Copying
the roster a second time can consume the saving. Across the two
continuous preparation runs, 44,614 boxes and answers matched
gameplay. The independent measurement saved about 51 µs per tick
including collection. Keep the prototype local and off. Ordinary
gameplay decided whether each actor could move.

## Where the frame goes before drawing

Reconcile the [surface comparison](RUNTIME_SURFACE_WORK.md) to
the recorder's steps and its disjoint host intervals. Include every
frame, profiler overhead, catch-up and waits. The settlement includes
the return and turns. Counts below describe the **time before drawing
alone**. A late interval exceeds 1/61 second. The three right columns
are means on the subset of frames with one tick and more than 10 ms
before drawing, in milliseconds.

| Diagnostic | Over 10 ms | Of those, one tick | Late | Of those late, multiple ticks | Physics callbacks | Process callbacks | All before draw |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Settlement](../reports/checks/20261215T142106034914Z/run.json) | 501 | 263 | 98 | 96 | 4.925 | 3.806 | 11.198 |
| [Settlement, grouped rendering](../reports/checks/20261215T142443685672Z/run.json) | 793 | 510 | 89 | 87 | 4.680 | 3.343 | 11.221 |
| [Apartments](../reports/checks/20261215T141832390526Z/run.json) | 110 | 91 | 12 | 10 | 4.654 | 4.186 | 11.360 |
| [Apartments, grouped rendering](../reports/checks/20261215T142842891582Z/run.json) | 221 | 208 | 4 | 4 | 4.189 | 4.450 | 11.438 |
| [Settlement, driver observer off](../reports/checks/20261215T131304932397Z/run.json) | 569 | 206 | 65 | 65 | 5.222 | 4.544 | 11.291 |

Across **all** 3,358 single-step settlement frames in the first
run, physics callbacks averaged 4.137 ms and process callbacks
1.652 ms. The latter grew by 2.154 ms on the slow subset. The
grouped rendering trial also increased the mean gap after process
callbacks from 0.358 to 0.961 ms over single-step frames. Selection,
application and the draw that consumes the changes still need
separate timings. A slow draw can create an extra physics step in a
later interval. These counts establish neither direction of causality
nor that reducing the simulation rate would preserve play. Keep 60 Hz.
In four [terrain and cover traces](RUNTIME_COVER_ADMISSION.md#how-much-slow-work-belongs-to-terrain-scheduling)
242 of 327 slow single steps had no measured terrain scheduling.
The [owner measurements](RUNTIME_PROCESS_OWNERS.md#what-accounts-for-the-slow-steps)
separate ground membership changes, native selection and the rest of the
terrain callback on two further sprints.

## Change the loop order at the producer

The [ordinary provider](../addons/structures/native/structure_queries.cpp)
already shares coordinate frames, skips disjoint roots and retains
positive coverage. On a hit it still checks current model transforms
because parents may move before a deferred notification. The
[previous trial](RUNTIME_FRAME_TRIALS.md#does-this-carry-over-to-movement)
found few nearby queries to union in the real sequence. A failed
union also adds retries.

The new debug-only native method takes up to 256 **independent** boxes,
checks blocks separately per box, and visits each participating model
once per batch after acquiring its roster. Read the current transform,
transform each still-relevant box when the coordinate frame changes
and test the original live and unloaded bounds. Reuse
[the exact local collider test](../addons/structures/native/static_collision.cpp)
for intersections. A failed box drops out of later tests but keeps
its position in the answer array. Never replace the boxes with their
union or relax the bounds.

Use a private query owner throughout each experiment. The existing
epoch and model scope guard membership. On a cold or changed scope,
use ordinary individual requests until one establishes the roster.
The original path also handles an uncacheable scope. Fresh transforms
are mandatory on every call. No validated transform, permission or
negative answer carries across calls. No asynchronous work, mutation,
reentrant callbacks or use of saved pointers outside the guarded
owner. Empty, oversized or mistyped packets return no answers. A
consumer must treat a missing answer as an invalid batch and use
the original provider. No policy change to the live cache.

## Compare exact answers before timing

The [private headless fixture](../reports/checks/20261215T145355229156Z/run.json)
passed 100 assertions, including 1,111 individual checks against the
uncached reference on mutation and boundary cases. Those include
unpublished, moved, retired, unloaded, restored and deleted owners,
a block edit, addon registration, edit and removal, a detached parent,
re-entry, duplicate or invalid scopes, 17 coordinate frames, singular
and skewed transforms, invalid bounds and the 256-request limit.
The 257th request, empty input and a wrong type rejected the batch.
The original authored snapshots were unchanged.

For cost, prepare arrays once outside the timed windows. Run identical
native entry points with either individual cached calls or the shared
model traversal. Both include the input conversion, block checks,
answer creation and bridge call. Each window uses a fresh owner.
Time the whole window including answer comparisons. Six pairs alternate
order in the sequence A B B A B A A B A B B A. Report the median of
the six elapsed window times for each mode divided by its tick count.
Each number below is **µs per tick, individual → shared**. Test scale
means translated copies of the input boxes with the same model count.

| 128 published model collections, 60 sampled ticks | 1×, 24 requests per tick | 2×, 48 | 4×, 96 |
|---|---:|---:|---:|
| Nearby boxes in actor order | 121.62 → 19.90 | 245.21 → 30.37 | 427.60 → 53.43 |
| Same inputs interleaved by actor | 106.02 → 18.36 | 223.41 → 28.94 | 435.10 → 46.09 |
| Last parent moved before publication | 103.11 → 27.26 | 174.85 → 33.73 | 387.11 → 67.42 |

The last row had 720 unavailable results per window at every scale.
All 362,880 answers matched in the new native windows. The shared
traversal used less time and fewer main-thread cycles in all 54
pairs. The 4× dense case counted 737,152 → 7,680 transform checks
in the fast traversal per window. These counters omit cold roster
construction. Its cost stays in the timings.

## Repeat identical work including body collection

The [deterministic comparison](../reports/checks/20261215T173228176909Z/run.json)
used the debug structures build `ced9d1d8365c` and test `33b4054a1011`.
It passed 103 assertions, including the previous cases and 1,336
additional exact boxes under rotated and translated parents, two
motion profiles, extended poses, stationary bodies, 60 and 120 Hz
and rosters of 1, 13, 64 and 256. Invalid bodies, shape mismatches,
overflow and nonfinite time returned no boxes.

Fix 32 ordered layouts of 13 bodies each, with four optional extents,
a 1/60 s step and 128 published model collections. The test generates
positions, rotations and velocities from the indices without randomness
or assets. SHA-256 of ordered original boxes and reference flags
`91411d2f4d7619b6dfa1403da149e59f02efa5e4d5335923eee960266c416005`.
No GPU pass, physics integration, waiting for publication or world save
in this comparison. Use the existing cached query once per box from
script as control. On the other side pass current bodies, one motion
profile and optional local extents to native code and submit the
result once. Include both collections and the checks against the
uncached reference data in their respective costs. Neither timed side
executes the reference again.

Each window starts with its own cold tick. Then repeat the layouts 48
times for 1,536 warm ticks. First run two controls. Their elapsed times
were 200.269 and 203.367 ms, a 3.098 ms difference. Main-thread work
differed by 7.13 million cycles. Both reported 203.125 ms CPU time,
with 15.625 ms timer increments. Alternate six pairs, reversing order
each time. All 279,734 box and answer comparisons matched, including
the two controls and cold ticks.

| Six pairs | Script and individual queries | Native collection and shared traversal |
|---|---:|---:|
| Cold µs range | 151–238 | 72–105 |
| Warm elapsed ms total | 1,259.831 | 298.176 |
| Warm main-thread CPU ms total | 1,250.000 | 281.250 |
| Warm thread cycles total | 3,092,979,338 | 734,422,369 |
| Median elapsed µs per warm tick | 137.16 | 32.09 |
| Median cycles per warm tick | 337,034 | 78,845 |
| Transform checks per window including cold | 2,557,440 | 196,736 |
| Explicit preparation and query calls across the bridge | 19,981 | 3,074 |
| Result arrays / temporary extent arrays per window | 3,074 / 0 | 3,074 / 1,537 |

Elapsed savings in pair order were 168.698, 166.098, 166.988,
152.134, 157.410 and 150.327 ms. Even the smallest exceeded the
observed control difference. CPU time fell by 156.250–171.875 ms
and cycles by 371–408 million per pair. Treat the two initial controls
as an estimate of variation on this machine. They do not establish
sensitivity to changes below a timer increment or a statistical bound.

The extra extent array has 13 entries. Each path returns the same
13 boxes and 13 flags per tick. The counts above cover explicit
containers, excluding internal resize and temporary Variant allocations.
The private process peak remained 876,519,424 bytes and the working
set peak 881,971,200 across all windows. The engine high water mark
was 768,628,429 bytes. Net engine allocation in the first shared
window was 20,564 bytes, then 596 like the paired controls. These
are process-wide high water marks and net changes. Measure allocator
traffic and peak scratch per path before adoption. Keep the extra
array visible in the cost model.

## Use actual requests without taking control

In a protected walking session, sample one tick in 30, up to 64.
At the physics signal predict a separate input list in the reverse
resident order used by the [current host](../addons/characters/runtime/zombie_world.gd).
Preserve the body position, sleeping extents, velocity and tick
duration. Compare every result immediately with the uncached
structure provider. Also compare the ordered boxes and answers with
the leading ordinary requests later on that tick. This is a check
of the observed sequence. It cannot certify that no possible edit
or game event can occur between the two points.

Keep the full stream of structure requests reaching this host on the
same sampled ticks. The [live provider chain](../demo/world.gd)
short-circuits terrain, structures, vegetation, rock collision and
water in order. Other requests can depend on earlier replies.
**Only the independent resident list is a candidate for batching.**
The whole sampled stream is a cost control. At the end of the route,
replay both workloads on the final world with the same balanced
method. Verify unchanged model collision totals across the replay.

| Sampled diagnostic | Settlement | Apartments |
|---|---:|---:|
| Uncapped, full route | [1,963 frames](../reports/checks/20261215T145518111644Z/run.json) | [3,050 frames](../reports/checks/20261215T145815024217Z/run.json) |
| Mean FPS / worst 60-frame mean ms | 65.31 / 18.8302 | 101.50 / 14.7802 |
| Over 10 ms / over 13.1148 ms / late at 61 | 1,818 / 1,752 / 463 | 1,606 / 366 / 112 |
| Median / p95 / p99 / maximum ms | 15.101 / 19.762 / 24.468 / 31.127 | 10.160 / 15.474 / 20.290 / 28.908 |
| Longest late streak at 61 / total late at 60 | 14 / 405 | 12 / 107 |
| Physics ticks / sampled | 1,806 / 61 | 1,805 / 61 |
| Live structure checks / rejected | 42,632 / 0 | 37,507 / 37 |
| Ordinary structure provider µs per tick across all calls | 259.87 | 322.34 |
| Resident boxes matching both comparisons | 769 of 769 | 738 of 738 |

Both captures used save `7ea99014b9fe`, source `397892668da2` and
the local debug structures library `94feec61f350`. Count a structure
rejection when a call reaches that provider and no following
vegetation call occurs. The timings above include the observer and
the cost of uncached checks on sampled ticks. Neither route qualifies
for capacity.

| Final world, 61 sampled ticks | Requests at 1× | 1× µs per tick | 2× | 4× |
|---|---:|---:|---:|---:|
| Settlement residents | 769 | 87.05 → 45.58 | 171.75 → 80.66 | 391.25 → 137.57 |
| Apartment residents | 738 | 82.84 → 41.11 | 151.06 → 66.00 | 319.49 → 126.41 |
| Settlement, all requests | 1,422 | 125.21 → 71.03 | 247.09 → 128.78 | 519.12 → 243.43 |
| Apartments, all requests | 1,271 | 110.55 → 59.72 | 221.88 → 109.22 | 459.88 → 226.42 |

All frozen answers matched. Time and thread cycles fell in all 72
pairs. At 1×, resident fast-path transform checks over the window fell
from 102,144 to 8,113 at the settlement and from 98,021 to 8,113 at
the apartments. All frozen requests were available. The **37 live
rejections** illustrate what a frozen replay misses. Further, the
live private shared owner used about 192 and 204 µs per sampled tick.
The long gaps between uses let its cached membership age. Measure
every tick with independent controls before budgeting that difference.

## Consecutive ticks and the cost of making a second list

Run the two native paths with separate private owners, both kept
alive for the route. Supply the same boxes in the same tick.
Alternate which path runs first in blocks of four ticks, A B B A.
Measure input collection once and each method separately. Check
the original provider results throughout. Keep the uncached reference
on the same one-in-thirty schedule and repeat the frozen comparisons.
Reconcile every tick, callback cost and observed request to its frame,
including catch-up. Do not remove observer time from route FPS.

The [initial apartment attempt](../reports/checks/20261215T150341428849Z/run.json)
finished the simulation while another task changed `project.godot`.
Its source check failed. Exclude all results from that attempt.


The [settlement control](../reports/checks/20261215T150058137066Z/run.json)
matched all 22,834 predicted bounds and structure answers to the
ordinary leading calls over 1,807 ticks. The sampled uncached oracle
checked 771. Fast transform checks fell from 3,009,258 to 240,331.
The shared traversal took 111.24 µs per tick on average, versus 148.39
for native individual checks. The list cost 39.31 µs. Charging a
**second** collection only to the shared path gives 150.55 µs. This
is a sensitivity calculation. Both measurements used the same list.

The first traversal paid much more than the second one. Compare
first to first and second to second within four-tick blocks. For
this separate order check require four matching prefixes, constant
count, no unavailable response and no bootstrap on the shared side.
Average the two observations per mode in each block. This kept 310
of 451 blocks. Three trailing ticks and all excluded blocks remain
in the totals, including the 208 ticks with bootstrap. Compare
medians in µs per tick.

| Call position | Individual | Shared | Faster blocks | Shared with duplicate collection | Faster blocks with duplicate |
|---|---:|---:|---:|---:|---:|
| First | 175 | 141 | 287 | 179 | 115 |
| Second | 101 | 65 | 293 | 103.5 | 136 |

Thus a second trip through the roster would jeopardize the result.
The next test takes the same live body references and builds both
lists independently on every tick. For the control, collect boxes in
script and pass the array to the native individual loop. For the
candidate, collect optional pose overrides in script, then calculate
motion bounds in native code and submit the shared query. Time those
four operations separately. Compare the boxes and answers every tick.
This control has fewer bridge calls than the fixed-layout control.
The two tests answer different questions.

The [first attempt with native collection](../reports/checks/20261215T173713832189Z/run.json)
failed source verification on `terrain_backend.gd` and
`terrain_stream.gd`. Exclude its timings and answers. The next
apartment run passed the source, engine and isolation checks.

## What survives live movement?

The two isolated observations used Wild Forest save `7ea99014b9fe`,
walking test `e7590a9fea2b` and debug structures `ced9d1d8365c`.
They are **within-run comparisons**. Between launches, the water
library, terrain backend, hub window, session and controller changed.
Neither run changed during measurement. Do not compare the two runs
as an intervention. No live query result altered gameplay.

| Continuous preparation diagnostic | [Settlement](../reports/checks/20261215T174835105779Z/run.json) | [Apartments](../reports/checks/20261215T174124759152Z/run.json) |
|---|---:|---:|
| Runtime source / history SHA-256 prefixes | `36d29f9658d0` / `abef1edcc73a` | `5d5406149361` / `6dd0650fad41` |
| Ticks / complete matching prefixes | 1,807 / 1,807 | 1,804 / 1,804 |
| Predicted and matched resident requests | 22,831 | 21,783 |
| Immediate uncached comparisons / mismatches | 769 / 0 | 738 / 0 |
| Unavailable resident requests | 0 | 12 |
| Ordinary structure calls / rejections | 42,720 / 0 | 37,258 / 12 |
| Ordinary structure provider, mean µs per tick | 255.22 | 272.45 |
| Shared bootstrap ticks | 218 | 391 |
| Fast transform checks, individual → shared | 3,007,529 → 240,331 | 2,843,540 → 239,932 |
| Mean collection µs, script → native with overrides | 34.49 → 27.22 | 38.31 → 30.09 |
| Mean query µs, individual → shared | 161.51 → 118.09 | 169.52 → 126.95 |
| **Mean µs per tick including collection** | **196.00 → 145.31** | **207.83 → 157.04** |
| Combined median / p95 / max µs, individual | 195 / 310 / 1,309 | 200.5 / 338 / 938 |
| Combined median / p95 / max µs, shared | 155 / 239 / 856 | 162 / 262 / 720 |
| Ticks faster in the observed order | 945 / 1,807 | 945 / 1,804 |

Only about half the direct tick pairs were faster. The second call
tended to cost less regardless of method. Compare the same call
position again using the complete four-tick blocks above. Include
each path's own collection. Medians of differences can differ from
differences of medians. These order comparisons concern adjacent
ticks with the same count. They do not freeze the world between ticks.

| Route and position | Eligible blocks | Median individual → shared µs | Median saving µs | Faster blocks |
|---|---:|---:|---:|---:|
| Settlement first | 306 / 451 | 222.75 → 175.75 | 45.5 | 277 |
| Settlement second | 306 / 451 | 139.5 → 90.5 | 47.5 | 281 |
| Apartments first | 249 / 451 | 227 → 184 | 42 | 223 |
| Apartments second | 249 / 451 | 140.5 → 96.5 | 46 | 238 |

This supports a smaller **structure-only** cost per tick for the
observed producer. The roughly 51 µs difference includes no validation
of reuse across gameplay callbacks. The original host never consumes
the list. The total below includes both test paths, independent checks,
instrumentation and all normal gameplay. Do not subtract the observed
saving from frame times to predict a new frame rate.

| Uncapped diagnostics | Initial continuous settlement | With collection, settlement | With collection, apartments |
|---|---:|---:|---:|
| Frames / mean FPS | 1,803 / 59.96 | 1,631 / 54.21 | 2,496 / 83.10 |
| Median / p95 ms | 15.824 / 23.410 | 17.029 / 27.912 | 11.950 / 19.023 |
| p99 / maximum ms | 33.737 / 55.225 | 34.725 / 43.199 | 25.334 / 45.501 |
| Worst rolling 60 mean ms | 25.8852 | 24.2392 | 20.8551 |
| Over 10 ms / longest streak | 1,727 / 264 | 1,607 / 420 | 1,775 / 96 |
| Over reserve / longest streak | 1,685 / 264 | 1,583 / 311 | 899 / 83 |
| Late at 61 / longest streak | 692 / 55 | 988 / 90 | 297 / 15 |
| Late at 60 | 621 | 910 | 273 |
| Peak private / dedicated GPU GiB | 4.36 / 1.65 | 4.40 / 1.66 | 4.03 / 1.42 |

All three exceeded the provisional 4 GiB private memory warning.
None qualifies capacity. These peaks include observer costs. No
hardware clock matching, moving image approval, client equivalence
or display pacing claim.

## Keep one owner and a scalar fallback

1. **Collect once where the roster is authoritative.** Supply the
   generation of each stable actor handle, its profile, velocity, local
   extent overrides and order. The native operation can serve another
   model or module without knowing its animation names. Validate that
   the same handle is still present before using a result. The private
   observation at the physics signal cannot provide this guarantee.
2. **Preserve all providers.** Terrain still runs first. Treat structures
   as just one provider. Check every later applicable layer and every
   dynamic contact at its original decision point. A negative answer
   applies only to its exact region. No batching of dependent contacts,
   door actions, destruction or recovery from penetration.
3. **Prove the lifetime before reuse.** The current loop can retire a
   body or call into scripts between actors. A collection epoch alone
   cannot certify transforms, ticket completion or the roster after a
   callback. Start with a read-only phase, or re-enter the current
   scalar chain for the whole unconsumed suffix on any possible change.
   Measure how many requests still qualify and how much the guards cost.
   Test same-tick parent motion, removal, new content and late terrain
   settlement between two actors. Require unchanged ordered events,
   contact results, recovery, positions and published owners.
4. **Keep local authority.** A content module declares bounds and a
   validated provider contract. It cannot grant an actor motion or
   publish a cached physical permission. For a network client replicate
   the authoritative result through the existing
   [state and event protocol](RUNTIME_NETWORK_SELECTION.md). Keep
   transient pointers and query arrays local. Revalidate on the host
   even if the client predicted the same step. No extra remote call
   or data-only script hook per box.

Neither the synthetic speedup nor the live diagnostic changes the
ordinary provider. Require [deterministic measurement](FRAME_HEADROOM.md#comparing-system-cost)
of the integrated path including fallback rates, allocations and
peaks. Then follow the [route and visual checks](RUNTIME_FRAME_PLAN.md#execution-and-acceptance)
including matched clocks, all frames, moving images, interaction
and three alternating pairs per route. Recovering a few dozen µs per
step cannot pay for multi-ms overruns. Keep the 60 Hz simulation,
current physical reach, full visibility, lighting and cover density.
Leave streamed occlusion off and town text preparation independent of
the live label limit.

## Reproduce

From `TerraForest` with the local trial still present. No export or
new save. Run one command at a time after other native and engine work
has finished. Check the [storage allowance](DEVELOPMENT_RETENTION.md#independent-collision-queries-2026-12-15)
and reuse an unchanged debug library. For a changed native source
only, admit the incremental build before starting it.

```powershell
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from development_storage import admit; admit(report_bytes=2097152,scratch_bytes=67108864,world_bytes=0)"; if ($LASTEXITCODE -eq 0) { py -3 -B tools/build_native.py --addon structures --target template_debug }
```

The packet, continuous and preparation variants are successive
diagnostics. The preparation variant enables both earlier controls.
Use the isolated desktop provided by the launcher. Keep the two
controls within the same process for every cost comparison.

```powershell
py -3 -B tools/run_godot_check.py static_placements --headless --timeout 120 --require MODEL_READY_CACHE_RESULT -- --lab-exclusive-runtime --lab-runtime-watch --readiness-cache-proof-only --readiness-sweep --lab-readiness-packet
py -3 -B tools/run_godot_check.py static_placements --headless --timeout 120 --require MODEL_READY_CACHE_RESULT -- --lab-exclusive-runtime --lab-runtime-watch --readiness-cache-proof-only --readiness-sweep --lab-readiness-packet --lab-readiness-prepare
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --readiness-packet
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --seconds 30 --pacing uncapped --sprint-jump --readiness-packet
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --readiness-continuous
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --seconds 30 --pacing uncapped --sprint-jump --readiness-continuous
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --seconds 30 --pacing uncapped --sprint-jump --readiness-prepare --wait-idle
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --readiness-prepare --wait-idle
```

The walking launcher returns 2 for a valid diagnostic that does
not qualify capacity. Reject an engine error, incomplete trace,
changed source, failed isolation or mismatched immediate oracle.
Keep later prefix differences visible. Replace example receipt
directories with the corresponding new ones. The readers work
with both ready and verified archived evidence.

```powershell
py -3 -B tools/analyze_readiness_packets.py reports/checks/20261215T173228176909Z
py -3 -B tools/analyze_readiness_packets.py reports/checks/20261215T174124759152Z
py -3 -B tools/analyze_cover_trace.py reports/checks/20261215T110401200347Z
Set-Location tools
py -3 -B -m unittest test_analyze_readiness_packets test_analyze_cover_trace
```

## Verification and storage

The [first compilation](../reports/project_script_compilation/4a9ae0ccf07db513fe0ccf6452b063c2f80694eaafc05b312a00adf6ac8a9ad0/run.json)
compiled 1,949 scripts but failed input verification. The inputs for
`terrain_backend.gd` and `water_storage_failure.gd` changed. The
[repeat](../reports/project_script_compilation/bda622658840650eebd40017195d5736dae8a58cacfbfd73565ae1094636fea4/summary.archive.json)
compiled all 1,949 on the private desktop with stable inputs and no
diagnostics. Use `py -3 -B tools/check_project_scripts.py` for the
current checkout. The broader tooling suite ran 263 tests with one
skip, including 20 passing tests for these two analysis tools.

The [read-only inventory](RUNTIME_STORAGE.md#where-the-warnings-were-missing)
reported a project read error during a concurrent build. The affected
entry was a zero-byte temporary Zig object under build scratch. The
repeat after compilation completed without errors. Free space was
8.47 GiB. Ordinary reports held 3,952 MiB logical with 144 MiB left
under their limit. The archive held 8,880 MiB, Git 6,060 MiB and
saved worlds 386 MiB. Keep using the warning and admission checks.
Do not treat an active temporary file or cold evidence as discarded
output. No budgets or player saves changed in this trial.

Original AI-assisted tests, diagnostics and analysis. New code is
0BSD and this document is CC0-1.0. No external code, art, text,
dependencies or changes to inherited terms. Existing
[licensing exceptions](LICENSE_INVENTORY.md) remain.
