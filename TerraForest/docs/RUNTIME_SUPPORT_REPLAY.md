<!-- SPDX-License-Identifier: CC0-1.0 -->
# Can navigation keep ground checks across a world edit?

15 December 2026 · Native experiment · **Gameplay qualification open**

Keep the current exact ray table. **Let the geometry and interaction
policy along a ray determine whether its answer is still valid.**
A four-way table recovered many hits on one route and few on the
other. A short edit history reduced work
in a fixed scene. It recovered zero casts in either saved route while
all door-policy changes acted as barriers. Neither approach handles
previously unseen terrain.

Applying the existing changed bounds to scoped policy updates in
[replay](#what-if-the-door-owner-can-certify-its-bounds) recovered
**23.39% of settlement casts and 11.67% in the apartments** without
changing any recorded answer. Verify those bounds against actual
physics before using this result. The measured 33.62% time saving
below belongs to a different, fixed workload.

This study follows [the planning measurements](RUNTIME_ACTOR_DECISIONS.md#work-inside-the-navigation-pass).
It uses [the existing route code](../addons/world_runtime/native/actor_route.cpp)
and the [regional publication contract](REGIONAL_NAVIGATION.md).
Every live path, motion decision and contact still comes from the
existing implementation. The alternatives run after the timed walk.
They cannot improve the reported frame intervals.

## What changes in the design

The conservative version uses these rules.

1. Keep one authority for geometry and its publications. Publish the
   union of the old and new world-space bounds whenever the owner
   adds, moves, changes or retires collision. A missing bound, unknown
   source, provider change, exclusion change or policy change invalidates
   all older answers. A conditional-door change has this effect on
   the proposed ray history even when graph repair itself stays local.
2. Keep the existing 65,536 exact entries per navigator. The trial adds
   a 452-byte circular history of 16 publications. Each stores the
   low and high corners of the affected volume expanded by 1 mm and
   whether it blocks reuse everywhere. The history appends one
   record per change without scanning the ray table. Sixteen is an experimental bound.
3. Check current collision coverage before sampling each edge. Match
   the exact X, Y, Z and vertical endpoint. If an entry is old, inspect
   every intervening publication. Require continuous known history and
   a ray entirely outside all closed volumes. Even touching a boundary
   forces a cast. A gap of 17 edits forces a cast. Refresh the revision
   only on a successful check. Never transfer an answer between
   navigators. Keep all existing slope, tread, capsule and hazard tests.
4. Keep live guards, moving colliders, dynamic contacts and character
   integration outside this optimization. A reused ray says nothing
   about whether a body can move now. Preserve 2.5 cm maximum support
   spacing and the 750 µs cooperative deadline.

Apply this at the existing native owner. An ordinary content pack
should only describe its collision and capabilities through the
[existing content interface](RUNTIME_EXTENSION_DESIGN.md#the-next-native-boundary).
An addon with custom geometry must either participate in publication
or force a barrier. Do not expose cache maintenance to each actor or
add callbacks per sample. A networked world should replicate ordered
edits and authoritative decisions. Keep ray answers and cache hits
local, discard them on restore or resynchronization, and rebuild
from current physics and the accepted world revision.

## Fixed work with real physics

The [headless fixture](../tests/navigation_support_cache.gd) first
compares the complete cached and uncached 24 m wall detour. In the
extended local test it also repeats a short corridor, then asks for
32 local 9.5 m routes with distant edit notifications, including
one burst of 17. This deliberately creates reuse. No physical geometry
moves in this prefix. The replay makes real `intersect_ray` calls
on misses against the same floor and wall in the same physics space.
It uses the original mask of 7 with no exclusions. Each pass starts
with an empty table. It tests the exact ordered ray requests, without
rerunning the graph search or counting any time spent waiting for ticks.

| Work per pass | Current direct | Four ways | Direct with history |
|---|---:|---:|---:|
| Requested samples | 43,442 | 43,442 | 43,442 |
| Actual physics calls | 33,228 | 32,528 | 21,386 |
| Hits gained / lost | 0 / 0 | 709 / 9 | 11,842 / 0 |
| Table probes | 43,442 | 144,160 | 43,442 |
| Entry writes including revision refresh | 33,228 | 50,826 | 33,228 |
| Changed-volume checks | 0 | 0 | 12,044 |
| Answer mismatches | 0 | 0 | 0 |

All three compare the hit flag and exact height and normal components.
The first extended fixture then changes a scoped policy twice, raises the floor,
excludes it and exercises restoration, unavailable coverage and a live
guard after removal. The recorder closes after the exclusion. Its
44,071 requests contain 53 publications, 508 misses across barriers
and one repeated key crossing the lifted floor. Eight answers changed
across barriers and one at the lift. The history reused none of those.
It recovered 11,842 of the 12,280 repeats classified as disjoint.
The 17-edit gap and table replacement limit reuse. The test verifies
the same detour path and the same ordered keys, answers, decisions
and operation counts across processes. Pass counts may differ under
the real deadline.

### Timings and variability

The two direct controls precede three rounds. Each round measures
direct then four-way, followed by direct then history. Each comparison
below uses its adjacent control. CPU cycles are calling-thread cycles.
Wall time includes physics and result checking. No graph, GPU or
presentation work belongs to this measurement. Windows thread CPU
time advances in coarse increments. Retain all the pairs.

| Fixture on `95f25c4d5b9d` | Controls ms | Three direct passes ms | Three history passes ms | Fewer cycles | Lower wall time |
|---|---:|---:|---:|---:|---:|
| [A](../reports/checks/20261215T205846337877Z/run.json) | 54.31 / 57.42 | 51.84 / 56.62 / 57.55 | 38.38 / 36.88 / 36.56 | 33.92% | 32.64% |
| [B](../reports/checks/20261215T210027723260Z/run.json) | 101.08 / 71.83 | 62.19 / 58.62 / 59.59 | 39.61 / 44.93 / 40.86 | 29.91% | 30.49% |
| [C](../reports/checks/20261215T210439425677Z/run.json) | 62.58 / 78.74 | 80.55 / 71.13 / 69.68 | 47.41 / 43.85 / 44.71 | 39.15% | 38.57% |
| [D](../reports/checks/20261215T210830924008Z/run.json) | 63.13 / 63.03 | 70.38 / 98.91 / 80.02 | 58.75 / 61.34 / 49.05 | 32.35% | 32.15% |

All four passed 24 checks with script `9752b7517596`. Across 12 pairs,
history reduced cycles from 1,954.63 to 1,291.23 million (**33.94%**),
wall time from 817.06 to 542.34 ms (**33.62%**) and sampled thread
time from 781.25 to 531.25 ms. All 12 wall and cycle pairs improved.
Nine exceeded their process's control gap on both measures. B had
a large control gap and none of its gains cleared it. The private
commit peaks across processes were 146.4–147.4 MiB. These peaks
include the fixture and all modes. They cannot establish memory parity.

Four ways saved 0.25% of cycles overall, took 1.05% more elapsed time
and used 1.96% more sampled thread time than their adjacent direct
passes. Only four of 12 pairs improved wall time and just one cleared
the wall control gap. These results do not justify switching the
table. The distinction between fewer operations and lower cost matters
even in this small case.

## Why a promising result did not carry over

The controls use the same save `7ea99014b9fe`, engine `12310c74bdda`
and walking script `0b789271d154`. Each route ran for 30 seconds from
source in an isolated 1920 × 1080 Forward+ viewport at scale 1.0,
uncapped, on the RTX 4050 Laptop GPU. Actor bodies, planning and
clock probes were enabled. No streamed occlusion was requested or
published. Receipts show unchanged source during each capture.

### First look at replacement

The [initial fixture](../reports/checks/20261215T205007763543Z/run.json)
and its [repeat](../reports/checks/20261215T205031999876Z/run.json)
each passed 19 checks on debug addon `b54ecb1a5645`. The requests,
answers, cache decisions and detour path matched. The initial recorder
observed geometry bounds and graph resets. It did **not** identify
a scoped policy change separately. The apparent opportunity from
disjoint bounds in these first walks is an upper estimate, not a
safe reuse count. Preserve both captures under source `342056b9b714`.

| Initial observations | [Settlement](../reports/checks/20261215T205059998733Z/run.json) | [Apartments](../reports/checks/20261215T205257847716Z/run.json) |
|---|---:|---:|
| Requests / hits / casts | 351,698 / 142,023 / 209,675 | 145,668 / 17,421 / 128,247 |
| First XZ / new vertical interval | 104,462 / 3,983 | 99,298 / 3,110 |
| Replaced in same revision | 25,727 | 666 |
| Across disjoint / overlapping bounds | 75,503 / 0 | 25,166 / 7 |
| Four-way hits gained / lost | 22,776 / 1,260 | 665 / 0 |
| Net avoided casts | 10.26% | 0.52% |
| Median extra lookup ns per net hit | 153 | 1,457 |
| Mean FPS / frames late at 61 | 62.82 / 611 of 1,888 | 105.66 / 46 of 3,172 |
| GPU MHz min / median / max | 2,130 / 2,460 / 2,535 | 2,010 / 2,280 / 2,520 |

Four-way replacement groups four adjacent slots and puts the most
recent hit or fill first. A stale entry is replaced before the least
recent live one. The same number of bytes now costs more probes and
writes. The extra lookup time above is the median paired difference
divided by net hits. Walking replays fill misses with the recorded
answer. They measure table cost only. The cost of the live casts they
would replace remains unknown. Keep four-way as a comparison, with no increase
to the table size.

### Separating policy from geometry

[Navigation residency](../addons/world_runtime/navigation_residency.gd)
refreshes the breakable-body policy before it checks whether the
interest points changed. The [door owner](../addons/structures/door_interaction.gd)
iterates resident collision bodies with the breakable capability. It
skips open or protected doors and takes up to 64 valid bodies. A change
in proxy residency alone can change this list. An update does not
prove that a door swung, the player interacted or any route crossed it.

The [native interaction owner](../addons/world_runtime/native/actor_interactions.cpp)
already compares maps of body IDs to world-space bounds, independent
of input order. It retains removed bounds, merges changed old and
new volumes and repairs the graph locally when possible. The existing
ray table still changes generation globally. The second probe explicitly
tagged each scoped policy event. Source `83a1722dd164`, debug addon
`95f25c4d5b9d`. Both started with an empty ray table.

| Conservative policy | [Settlement](../reports/checks/20261215T210054634570Z/run.json) | [Apartments](../reports/checks/20261215T210333156611Z/run.json) |
|---|---:|---:|
| Passes / quanta / edges | 1,806 / 16,525 / 15,740 | 1,805 / 5,670 / 5,511 |
| Support requests / hits / casts | 382,448 / 158,330 / 224,118 | 131,359 / 15,544 / 115,815 |
| First XZ / new vertical interval | 111,708 / 4,509 | 93,115 / 2,244 |
| Replaced in same revision | 31,990 | 624 |
| Across policy barriers | 75,911 | 19,832 |
| All publications / scoped policy changes | 12 / 12 | 61 / 61 |
| Occupied slots at end, including stale | 54,478 | 50,228 |
| Repeated misses at gaps 1–256 / 257–4,096 | 0 / 6,015 | 2 / 4,072 |
| Next through 65,536 / beyond 65,536 | 74,124 / 27,762 | 14,589 / 1,793 |
| History checks / extra hits | 49,718 / 0 | 15,185 / 0 |
| Four-way net hits | 25,755 | 621 |
| Mean planner / support µs | 785.46 / 507.45 | 282.80 / 200.99 |
| Step median µs without boundary probes | 4,733.5 | 4,148 |
| With support time removed / steps still over 3 ms | 4,208 / 1,790 | 3,799 / 1,772 |
| With whole planning call removed / steps still over 3 ms | 3,916 / 1,784 | 3,702 / 1,761 |
| Mean FPS / frames late at 61 | 52.02 / 1,129 of 1,563 | 70.17 / 359 of 2,108 |
| GPU MHz min / median / max | 780 / 802.5 / 900 | 780 / 975 / 1,230 |

The distance bins are disjoint and measure the difference in request
index from the previous exact key, including intervening hits in the stream.
No repeated answer changed in these two walks. All reported misses
have a cause. The strictly guarded history cannot remove any of the
casts. **Do not ship it on the strength of the headless timing.**
The GPU clocks are far outside the first captures. Neither a change
in FPS nor a difference in completed work between walks measures an
effect of the candidate. A wall-limited scheduler changes how many
requests it can complete.

The 3 ms calculation subtracts nested costs at fixed work. It leaves
the movement guard and all other costs in place. It cannot predict
how the real scheduler will spend newly available time. Even
eliminating the entire planning call leaves most steps over budget.
Keep the [combined host and body work](RUNTIME_ACTOR_DECISIONS.md#next-proof-on-the-full-owner)
and [drawing budget](RUNTIME_FRAME_PLAN.md#frame-budget-and-content-reserve)
as separate requirements.

## What if the door owner can certify its bounds?

Keep the strict history as a control. A separate replay accepts the
old and new affected volume already computed by the scoped API, even
on a policy change. It still rejects any unscoped exclusion or other
global change. This is a hypothesis about the publisher. A caller
supplying a well-formed box has not proved that it contains the actual
collision body through the whole transition.

The [first check](../reports/checks/20261215T211039155897Z/run.json)
and [repeat](../reports/checks/20261215T211111882490Z/run.json) passed
27 checks each on debug addon `e7986f83097b` and script `51e64d7a99eb`.
The physical prefix retained the identical ordered request and answer
checksums and 33,228 versus 21,386 casts. All six history pairs beat
their own control gaps in cycles and elapsed time. Aggregate cycles
fell 35.41% and elapsed time 34.63%. The four-way results stayed
mixed. Four of six improved elapsed time, total wall time fell 8.76%,
but sampled thread time rose 3.57%. These are separate builds.
The shared debug addon also contains ongoing terrain work. Comparisons
use one binary within each process, never timings between builds.

The extra test changes a scoped exclusion **on the floor itself**,
then removes it. In 44,200 requests the full replay observed 55
publications including four scoped changes. Ten answers across
policy or global barriers and one at the floor lift changed. All
six scoped replays matched every live answer. They kept the 11,842
hits from the strict history and gained 500 more outside the changed
volumes. Only two of six scoped lookups improved elapsed time without
physics. The real physics prefix is unchanged and ends **before** the
policy changes. It measures the geometry case only.

The [final settlement](../reports/checks/20261215T211140195272Z/run.json)
and [apartment](../reports/checks/20261215T211320929518Z/run.json) walks
recorded source `69a5adbda6dd` on that same debug addon. Every replay
starts from the same resident state. The scoped test adds three more
alternating direct and scoped passes after the other comparisons.
The values below represent the unchanged live stream or an explicitly
labelled replay of that stream.

| Final diagnostics | Settlement | Apartments |
|---|---:|---:|
| Passes / scoped changes | 1,805 / 12 | 1,805 / 58 |
| Requests / hits / physical casts | 339,945 / 138,634 / 201,311 | 121,016 / 13,635 / 107,381 |
| First XZ / new interval / conflict | 102,804 / 3,812 / 24,180 | 88,998 / 1,589 / 494 |
| Across policy barriers | 70,515 | 16,300 |
| Four-way net hits / strict extra hits | 20,511 / 0 | 494 / 0 |
| Scoped volume checks | 93,079 | 22,756 |
| Scoped extra hits / lost / wrong answers | 47,080 / 0 / 0 | 12,532 / 0 / 0 |
| Would avoid, share of live casts | 23.39% | 11.67% |
| Paired extra table time, ms per stream | 0.237 / 1.795 / 2.044 | 0.150 / −1.125 / 1.084 |
| Median extra ns per net hit | 38.1 | 12.0 |
| Live planner / support mean µs | 790.15 / 506.95 | 288.67 / 207.40 |
| Median step µs if support were free | 4,641 | 3,902 |
| Steps still over 3 ms if whole planner were free | 1,780 | 1,762 |
| Frames / mean FPS / worst 60 mean ms | 1,367 / 45.51 / 27.5818 | 2,151 / 71.58 / 17.1483 |
| Median / p95 / p99 / max frame ms | 21.641 / 28.966 / 32.563 / 36.404 | 13.849 / 17.526 / 20.488 / 28.404 |
| Over 10 / over reserve / late 61 / late 60 | 1,367 / 1,367 / 1,283 / 1,266 | 2,107 / 1,362 / 245 / 195 |
| Private / GPU peak GiB | 4.360 / 1.650 | 4.359 / 1.651 |
| GPU MHz min / median / max | 780 / 825 / 1,020 | 795 / 1,125 / 1,410 |

The replay would answer **47,080 settlement and 12,532 apartment**
queries from the existing table. No additional hit disagreed with the
recorded result. The revised policy preserves the same number of
samples. Treat net hits as **potential calls avoided at identical work**.
The paired lookup cost includes history checks and result verification.
It omits physics on misses, so the extra time per net hit estimates the
break-even cost of an avoided call for this stream. It gives no
guarantee about the cost of the particular calls avoided. The
scheduler, walking clocks and actor positions are not fixed between
captures. All frame intervals remain diagnostic. None met the
[frame gates](RUNTIME_FRAME_PLAN.md#frame-budget-and-content-reserve).

## Limits and the next proof

The [live comparison](RUNTIME_LIVE_SUPPORT.md) now checks the
publisher and every proposed answer at the physics step. The two
new walks exposed unresolved body lifetimes on 99 and 334 passes.
Fresh casts detected all 120 stale answers in a deliberately broken
fixture where recorded replay showed no difference. The regional
detour has 17 points. Local comparisons using the regional-only
API in earlier runs could compare two empty paths. Use the new
seven-point local control for that evidence. The [remaining work](RUNTIME_LIVE_SUPPORT.md#implementation-order)
starts at the owner that creates and releases the body.

The engine treats the list of excluded bodies as part of the
[ray parameters](https://docs.godotengine.org/en/stable/classes/class_physicsrayqueryparameters3d.html).
The [result](https://docs.godotengine.org/en/stable/classes/class_physicsdirectspacestate3d.html)
also identifies the collider, among other fields. This study compares
exactly what the support solver consumes, meaning a hit or miss,
height and normal. It cannot certify collider identity, picking,
material queries or a generic physics cache. Keep live engine checks
for those consumers. [Jolt shape margins](https://docs.godotengine.org/en/stable/tutorials/physics/using_jolt_physics.html#collision-margins)
also make a shape-query result a separate question.

1. Prove the publisher. [Native collision assembly](../addons/structures/native/static_collision.cpp)
   builds compound hulls from the transformed corners of the configured
   boxes. [Navigation bounds](../addons/structures/native/static_navigation.cpp)
   transform their combined box. Check that the **published body**
   remains inside the certified volume at every physics boundary.
   Include nested transforms, page retirement, body ID reuse, swaps at
   the 64-body limit, rapid door motion, destruction, restarts and
   reordered notifications. Bind evidence to owner, generation, world,
   tick and revision. If the owner cannot establish it, discard older
   answers. Never grant this trust to arbitrary bounds from a mod.
2. In a separate opt-in test, shadow the candidate on the live physics
   tick with a fresh engine cast for every proposed reuse. Compare all
   keys, answers, blocked and unavailable states, waypoints, contacts
   and eventual completion. Include negative answers, stacked supports,
   moving vehicles and unready coverage. Keep the current answer when
   testing. An unannounced change, incomplete bounds or a mismatch
   blocks enabling the path.
3. At identical completed work, isolate the cost of checking the
   history, publishing changes and refreshing entries. Measure latency,
   thread cycles, allocations inside engine calls, cache footprint and
   process peaks. Then restore the real cooperative scheduler and track
   completed units, time to first useful route, oldest pending request
   and missed deadlines. More completed work can consume the whole
   planning allowance again.
4. For first visits, compare a native static ground query with every live
   adaptive sample. Reuse existing colliders and their ownership data.
   Preserve height, normal, ordering, ceilings, thin treads, seams and
   exclusions. Fall back immediately when overlapping contributors or
   freshness are ambiguous. Do not start a parallel authoritative map.
   Keep the [full delivery checks](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
   for both routes, integrated content, connected play and human review
   of moving images. No gameplay or visual acceptance is claimed here.

### Recording and memory

The Windows debug recorder attaches to one navigator for the measured
interval, captures the initial table and writes at most 786,432 requests
and 8,192 edit events in memory. It checks revision continuity and
reconciles request and hit counts at every planning pass. A missing
pass, an overflow, a malformed sample or a mismatch in direct replay
invalidates the check. A candidate divergence remains visible.
Initial entries older than the capture and gaps above 64 revisions
have unknown history for classification. The candidate itself requires
at most 16 changes. The observer never runs a search, sorts keys or
calls physics for its alternatives during a timed walk.

The recorder reserves 34,308,096 bytes. Sorting uses one 32-bit index
per request and occupied starting slot, released before reusing a
single 3 MiB table for all comparisons. Table clearing and restoring
the seed are outside the measured interval. The table loop has no
per-request allocation of its own. Godot result dictionaries and
internal physics allocations are not separately measured. The observer
has a cost, including in the support timer. Its own storage is not a
shipping budget. Raw samples are discarded after the replay. Checksums
cover ordered key and revision words, results and hit decisions.
Use them only to check repeatability. File and path digests use
SHA-256. See [retention](DEVELOPMENT_RETENTION.md#ground-support-replay-2026-12-15).

At admission for the final walk the shared volume had 8.58 GiB
free. The 10 GiB warning remains active above the 2 GiB floor.
The independent report, archive and scratch allowances had 135.5,
1,788.3 and 206.5 MiB left respectively. The [storage investigation](RUNTIME_STORAGE.md#after-the-page-binding-checks)
identifies the larger consumers. No limits were raised and no saved
world was created or evicted. The walking processes also crossed
the private memory warning. Peak memory and live service remain open.

## Reproduce

From `TerraForest`, read the retained receipts, including cold logs,
with the [offline audit](../tools/analyze_support_replay.py). Each
invocation keeps a single engine and navigator build. Run the fixed
cases separately from the two walks when using different binaries.

```powershell
py -3 -B tools/analyze_support_replay.py --fixtures reports/checks/20261215T205007763543Z reports/checks/20261215T205031999876Z --walks reports/checks/20261215T205059998733Z reports/checks/20261215T205257847716Z
py -3 -B tools/analyze_support_replay.py --fixtures reports/checks/20261215T205846337877Z reports/checks/20261215T210027723260Z reports/checks/20261215T210439425677Z reports/checks/20261215T210830924008Z --walks reports/checks/20261215T210054634570Z reports/checks/20261215T210333156611Z
py -3 -B tools/analyze_support_replay.py --fixtures reports/checks/20261215T211039155897Z reports/checks/20261215T211111882490Z --walks reports/checks/20261215T211140195272Z reports/checks/20261215T211320929518Z
Push-Location tools
py -3 -B -m unittest test_analyze_support_replay test_analyze_frame_budget
Pop-Location
```

The executable experiment is **local, disabled and uncommitted**.
Keep `addons/world_runtime/native/support_lab.cpp`, the debug hooks
in `actor_route.cpp`, `actor_navigator.cpp` and `actor_interactions.cpp`,
the two test scripts and the bounded launcher and retention switches
together. Use a matching debug DLL. If rebuilding, coordinate native
builds in the shared checkout and run only the target below.

```powershell
py -3 -B -c "import sys; sys.path.insert(0,'tools'); from development_storage import admit; admit(report_bytes=2*2**20,scratch_bytes=64*2**20,world_bytes=0)"
if ($LASTEXITCODE -ne 0) { exit 1 }
py -3 -B tools/build_native.py --addon world_runtime --target template_debug
if ($LASTEXITCODE -ne 0) { exit 1 }
$lab = @('navigation_support_cache','--headless','--timeout','120','--require','NAVIGATION_SUPPORT_CACHE checks=27 failures=0','--','--lab-exclusive-runtime','--lab-runtime-watch','--support-lab','--support-scoped')
foreach ($i in 1,2) {
    py -3 -B tools/run_godot_check.py @lab
    if ($LASTEXITCODE -ne 0) { exit 1 }
}
$walk = @('--source','Wild_Forest','--seconds','30','--pacing','uncapped','--sprint-jump','--diagnostic','--sample-clocks','--wait-idle','--tick-detail','support')
py -3 -B tools/run_walking_lab.py @walk --start saved
py -3 -B tools/run_walking_lab.py @walk --start flats --building-front
```

Omit `--support-scoped` and require 24 checks for the shorter fixture.
Use `--tick-detail planning` for the preceding observer without sample
capture. Walking status 2 in these receipts means valid data with a
failed performance gate. Check the receipt and frame audit each time.

The [archived private script check](../reports/project_script_compilation/f57beaac3e30b2fb1b66c14aa04d16e9a681592b6a21853d07367122686f87a7/summary.archive.json)
compiled 1,953 of 1,953 scripts with unchanged inputs. All three
launch-policy checks passed. The wider suite ran 312 tests with
one skip. The offline audit matched all eight headless receipts
and six walks, including archived evidence.

Original AI-assisted experiment, analysis and design in response to
the user's request for general native runtime headroom. New source
is 0BSD and this text is CC0-1.0. The engine documentation above is
background reading. No third-party implementation, asset, dependency
or license exception was added.
