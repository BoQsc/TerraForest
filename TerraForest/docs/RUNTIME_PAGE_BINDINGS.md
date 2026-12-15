<!-- SPDX-License-Identifier: CC0-1.0 -->
# Keeping unchanged pages bound during movement

15 December 2026 · [Runtime plan](RUNTIME_FRAME_PLAN.md#3-reduce-work-created-by-a-moving-view) · [Earlier camera trial](RUNTIME_VIEW_PLANNING.md#test-changes-to-existing-groups)

**Retain the native page change as a local trial.** On real page
sets, skipping the trip back to the original representation reduced
thread cycles for the binding step by 52–72%. The five movement audits
checked 34,979 source updates over 14,471 frames. They verified 360,285
page states and 545,589 group states without a mismatch, including
fallbacks before and after uploads. This is a saving within the
[experimental grouped renderer](RUNTIME_SURFACE_WORK.md#test-the-existing-grouping-system-in-motion).
Ordinary play remains the baseline for acceptance.

## What changes in the native owner

This trial concerns the optional grouped model renderer. Each source
can supply pages to several spatial groups, surface materials and
levels of detail. A **page** here is an existing MultiMesh instance
with original geometry, a parent and an independent shadow policy.
It has an ordered ID within the renderer. Simulation and persistence
continue to use their existing owners.

In the control, even one changed detail level can make every page
of that source visible as an original again. Preparing the replacement
then hides those same originals or switches them back to shadows only.
The [earlier measurements](RUNTIME_VIEW_PLANNING.md#check-the-cost-of-changing-representation)
counted visits. To find the avoidable cost, compare the actual old
and accepted page IDs and count mesh and shadow setters separately.

The trial reuses the same [native planner](../addons/structures/native/model_horizon.cpp).
Each view still tests the same planes, margin, parent transforms,
visibility and surface detail. Both paths hide the affected source's
groups before writing any buffer. The only difference under test is
how original pages change state.

| Outcome | Full restoration | Retain common pages |
|---|---|---|
| Replacement ready | Restore all old pages, then bind all accepted pages | Merge the sorted lists, restore leaving pages, then check every accepted binding once |
| Rejected source or exhausted allowance | Keep all original pages available | Restore every previously grouped page before drawing, even if some buffers were already sent |
| Update or removal of geometry | Invalidate the affected source immediately | Same existing invalidation before any ID can be reused |

For a common page with a shadow pass, the desired state keeps its
original mesh bound and draws only shadows. Otherwise the page has
no mesh bound and casts no shadow. Each common page should save
one property check of each kind and **two writes** to one of them.
Rechecking all incoming bindings preserves the existing shadow
owner's decisions. No persistent page cache or extra frame delay
is necessary. The changed path walks two already sorted lists in
linear time with constant extra storage. Audit and replay storage
are separate.

## Verify the actual state changes

For each source update, record its old membership before mutation.
After the source has either completed or fallen back, merge those
IDs with the desired ones and inspect the scene. Require the actual
mesh handle, shadow mode and parent to agree for each page in the
union. Check the source's active and hidden buckets, their visibility
and bound handles. For active buckets also check surface detail,
ordered members, instance count, source ID, picking references, bounds,
origin and mesh. Count calls where a setter was needed. Keep failures
and source deferrals distinct. A deferred source contributes its old
pages to restoration and contributes no accepted replacements.

All runs use the existing protected walking launcher. The controls
use the combined plane and scratch planner throughout. The two measured
locations are the saved settlement with four turn sweeps and the
apartment street. Neither route changes the page roster. A nonzero
revision invalidates this fixed replay. These checks cover bindings
and metadata. They cannot establish pixel identity, correct picking
under all interactions or final visible GPU output.

### Separate restoration from group visibility

In the [settlement control](../reports/checks/20261215T192503329347Z/run.json),
the renderer completed 3,158 measured frames and 3,839 ticks. It made
12,259 source decisions, checked 126,757 page states and 197,454 bucket
states and reported zero discrepancies. Of 63,968 accepted common
memberships, 15,099 needed shadows. The numbers count page appearances
across decisions. A page may appear many times. On the exact same
decisions the expected writes fall from 168,934 to **40,998**.
The unchanged pages account for 75.73% of writes, including 95.53%
during the sprint.

| Settlement intervals | Frames | Common | Enter / leave | Old pages restored on fallback | Measured writes | Avoidable |
|---|---:|---:|---:|---:|---:|---:|
| Out and back | 1,405 | 10,328 | 680 / 286 | 0 | 21,622 | 95.53% |
| Short return | 98 | 201 | 10 / 0 | 0 | 412 | 97.57% |
| Four turns | 1,655 | 53,439 | 19,818 / 3,809 | 16,395 | 146,900 | 72.76% |
| Any deferral, overlapping subset | 274 | 25,054 | 11,567 / 1,605 | 16,395 | 79,675 | 62.89% |

On the 274 frames with a fallback, the average measured update cost
1,795.07 µs. The follow-up inspection took another 786.92 µs. The
1,100.36 µs previously left after setup, planning, packing and sending
includes **472.78 µs on original page bindings** and **517.17 µs on
group visibility**. The remaining 110.41 µs includes comparisons and
instrumentation. The first interval is the only one this trial tries
to reduce. Across all frames those page and group intervals averaged
81.68 and 97.90 µs. Even a large local speedup cannot supply the entire
[missing frame budget](RUNTIME_VIEW_PLANNING.md#how-much-work-remains).

Of 64,216 active groups hidden, 53,487 had the same desired members
and levels when hidden. This is an upper bound on unchanged groups
that might stay active. It includes sources that subsequently fell
back. A later test must count only complete successes, check generation,
node and parent state, and hide every old group on failure.

## Replay the page transitions

Use the engine nodes already in the scene after measurement ends.
Keep each recorded transition's old and accepted page lists, including
an empty replacement on fallback. Freeze the final shadow policy.
The overall tag covers that sequence, source and page IDs and frozen
shadow bits. Runtime IDs have meaning within that process. The lists
themselves stay in memory.

Use the whole sequence if it contains at most 16,384 page visits.
Otherwise take the longest contiguous prefix and suffix with at most
8,192 visits each. Never split one source transition. A visit here
means one old or accepted ID in the full restoration path. This sampling
covers both ends of a long run without assuming that either represents
the entire middle.

Seed each touched source to its first recorded old set. Check the
engine state before and after each transition for both methods outside
timing. Count actual page binding checks and writes. Run two initial
controls, followed by six pairs in the order AB, BA, BA, AB, AB, BA.
Each window starts from the same seed. Check the final bindings after
each window and restore the true last view before returning to Godot.
Only page lookups, membership comparison, binding checks and applicable
setters are timed. No camera tests, group toggles, uploads, rendering,
queue drain or draw are inside this measurement. Engine work can be
deferred. Thread time has coarser resolution than cycles and elapsed time.

### Settlement samples

The control tag was `a91d72c23eba0bda`. The two preallocated
event and ID vectors reserved 4,980,736 bytes. They are diagnostic
memory, separate from the renderer allowance. Check the original
interval numbers against frame totals, allowing partial source lists
at either end.

| Fixed sample, full → retained | Early sprint | Last reverse turn |
|---|---:|---:|
| Event indices, exclusive end | 0–418 | 11,777–12,259 |
| First and last frame | 3,029–3,569 | 6,135–6,186 |
| Source decisions / deferred | 418 / 93 | 482 / 142 |
| Common page appearances | 3,792 | 2,979 |
| Page checks | 8,187 → 4,395 | 8,186 → 5,207 |
| Mesh writes | 6,607 → 481 | 6,402 → 1,678 |
| Shadow writes | 1,580 → 122 | 1,784 → 550 |
| Initial control windows, ms | 3.931 / 3.632 | 4.907 / 4.844 |
| Median ms per window | 3.887 → 1.090 | 4.635 → 2.173 |
| Six windows, total ms | 23.531 → 6.596 | 27.937 → 13.458 |
| Total million thread cycles | 58.705 → 16.477 | 69.679 → 33.597 |
| Cycle reduction | 71.93% | 51.78% |
| Smallest paired saving / control gap, ms | 2.584 / 0.299 | 1.738 / 0.063 |
| Same comparison in million cycles | 6.446 / 0.747 | 4.333 / 0.162 |

All twelve savings exceeded the initial gap on both clocks.
Thread CPU time totaled 31.25 and 46.875 ms for the full methods and
recorded zero for both retained methods. The 15.625 ms clock steps
cannot resolve individual windows. Use cycles and elapsed time.
Reported engine static memory changed by −128,184 bytes per early
window and +155,232 per late window for both methods. Those net
changes cannot establish the number of internal allocations or the
peak queued renderer work.

### Apartment sample

The [apartment control](../reports/checks/20261215T193041161554Z/run.json)
covered all 174 updates in one sequence, tag `a401c82863cf1d27`.
Ten fell back. Among 1,937 page visits, 856 memberships persisted.
The trial still checked 1,081 bindings. Mesh writes fell from 1,505
to 181 and shadow writes from 432 to 44. Initial windows took 697
and 827 µs. The full and retained methods totaled 5,005 and 1,714 µs
over six windows, or 12.505 and 4.297 million thread cycles. The
smallest saving of 520 µs and 1.297 million cycles exceeded control
gaps of 130 µs and 0.324 million cycles. Thread CPU totals were 15.625
and 0 ms at coarse resolution. Net engine static memory changed by
−52,136 bytes in each window.

That 65.64% cycle saving applies to a small operation. All original
page changes combined took only **1.74 µs per frame** on average
during apartment travel. Prioritize other causes of the apartment
misses, including [cell removal and restoration](RUNTIME_PROCESS_OWNERS.md#follow-the-same-cells-through-two-owners).

## Verify live application and fallback

The `verify` run applies the retained method under the same cooperative
deadline. The `interrupt` runs additionally alternate forced rejection
before and after the first eligible upload. Check every fifth frame
and inject a failure only when such an upload is reached. A rejection after an upload still leaves the
whole source on its originals. Other sources remain independent.
No run had a binding mismatch or a geometry revision.

| Private audit | Frames | Checked pages / buckets | Common / with shadows | Full writes for these decisions | Actual checks / writes | Mesh / shadow writes |
|---|---:|---:|---:|---:|---:|---:|
| [Settlement retained](../reports/checks/20261215T192822114024Z/run.json) | 3,598 | 112,662 / 166,943 | 83,164 / 20,121 | 190,271 | 107,107 / 23,943 | 17,902 / 6,041 |
| [Settlement interrupted](../reports/checks/20261215T193227599559Z/run.json) | 3,462 | 118,462 / 178,194 | 75,626 / 18,346 | 184,953 | 109,327 / 33,701 | 25,256 / 8,445 |
| [Apartments interrupted](../reports/checks/20261215T193447203996Z/run.json) | 2,115 | 1,262 / 1,554 | 710 / 159 | 1,902 | 1,192 / 482 | 371 / 111 |

| Run | Source decisions | Interrupted before / after | All deferrals | Later grouped again | Pending at end | Peak private / dedicated GPU GiB |
|---|---:|---:|---:|---:|---:|---:|
| Settlement full | 12,259 | 0 / 0 | 3,168 | 1,525 | 30 | 4.362 / 1.653 |
| Apartments full | 174 | 0 / 0 | 10 | 10 | 0 | 4.361 / 1.650 |
| Settlement retained | 10,933 | 0 / 0 | 965 | 597 | 10 | 4.337 / 1.653 |
| Settlement interrupted | 11,423 | 144 / 143 | 1,693 | 1,048 | 17 | 4.372 / 1.655 |
| Apartments interrupted | 190 | 12 / 11 | 32 | 32 | 0 | 4.371 / 1.653 |

Count a source as pending when it has a nonempty desired set and
falls back. Clear it on the next successful nonempty grouped result.
Repeated deferrals before that count once for recovery. A source
can also leave the view. Original rendering remains available while
pending. On the apartment street, all 32 deferrals in the interrupted
run had a later accepted result, including the 23 forced failures.
The settlement checks do not prove eventual
regrouping of every deferred source. These audits include the cost
of observing each operation and following every changed source. Use
them for work and state, not for estimating whole-game speed.

## Time the moving scene separately

Return to the lightweight 20-value history. Both methods use the
same planner. A restores all pages on a source change, B retains the
common set. Use the same saved settlement, Forward+ at 1,920 × 1,080
and scale 1, no frame cap. Sprint and jump for 30 seconds, return
and sweep four turns. Neither method runs the live audit or replay.
All intervals count, including multiple physics ticks per draw.
The runs below compare page behavior inside grouped rendering only.

| Run | Frames / ticks | Median / p95 / p99 / worst ms | Worst 60 mean ms | Over 10 / 13.1148 / 16.3934 / 16.6667 ms | Mean FPS |
|---|---:|---:|---:|---:|---:|
| [A1](../reports/checks/20261215T193633699888Z/run.json) | 3,432 / 3,840 | 17.947 / 25.908 / 29.208 / 39.177 | 26.6854 | 3,432 / 3,334 / 2,292 / 2,174 | 53.66 |
| [A2](../reports/checks/20261215T193853328343Z/run.json) | 3,352 / 3,838 | 18.558 / 28.197 / 31.656 / 47.649 | 28.3197 | 3,316 / 3,154 / 2,236 / 2,173 | 52.44 |
| [B1](../reports/checks/20261215T194114113558Z/run.json) | 3,368 / 3,839 | 18.414 / 27.035 / 31.731 / 48.362 | 27.5958 | 3,361 / 3,147 / 2,255 / 2,171 | 52.69 |
| [B2](../reports/checks/20261215T194333677235Z/run.json) | 3,282 / 3,840 | 18.810 / 27.472 / 32.791 / 51.585 | 27.9473 | 3,282 / 3,149 / 2,412 / 2,315 | 51.31 |
| [A3](../reports/checks/20261215T194554481690Z/run.json) | 3,345 / 3,838 | 18.369 / 26.516 / 30.826 / 40.588 | 26.5009 | 3,335 / 3,277 / 2,400 / 2,284 | 52.32 |

| Run | Sprint MHz, median (range) | Turn MHz, median (range) | Mean plan / remaining / update µs | Update p95 / p99 / worst µs | Over 1.5 ms / deferred frames / source deferrals | Peak private / dedicated GPU GiB |
|---|---:|---:|---:|---:|---:|---:|
| A1 | 847.5 (780–1125) | 952.5 (780–1170) | 253.11 / 199.47 / 553.91 | 1,546 / 1,958 / 2,494 | 214 / 206 / 1,692 | 4.345 / 1.650 |
| A2 | 855 (780–1050) | 870 (780–1185) | 262.54 / 200.50 / 565.44 | 1,538 / 1,950 / 2,841 | 201 / 194 / 1,673 | 4.476 / 1.653 |
| B1 | 855 (780–1065) | 862.5 (780–1095) | 259.52 / 174.51 / 542.94 | 1,483 / 1,899 / 2,719 | 162 / 156 / 1,204 | 4.376 / 1.655 |
| B2 | 802.5 (780–975) | 840 (780–990) | 263.49 / 183.50 / 559.42 | 1,536 / 2,020 / 4,398 | 194 / 182 / 1,633 | 4.367 / 1.653 |
| A3 | 817.5 (780–1050) | 870 (780–1110) | 273.51 / 206.64 / 586.37 | 1,573 / 2,035 / 2,776 | 240 / 229 / 2,191 | 4.366 / 1.655 |

| Paired section | Pairs / eligible / same counts | Shorter update / frame on right | Mean update µs | Mean draw ms | Mean interval ms | Late at 61 |
|---|---:|---:|---:|---:|---:|---:|
| A1 → A2 sprint | 666 / 161 / 129 | 318 / 222 | 403.34 → 401.06 | 10.951 → 11.949 | 19.526 → 20.751 | 591 / 643 |
| A1 → A2 return | 79 / 10 / 10 | 40 / 51 | 323.63 → 328.49 | 10.040 → 9.137 | 17.645 → 16.709 | 52 / 31 |
| A1 → A2 turns | 862 / 503 / 119 | 379 / 437 | 693.35 → 705.03 | 8.550 → 8.369 | 16.880 → 16.900 | 441 / 451 |
| A2 → B1 sprint | 614 / 137 / 110 | 312 / 345 | 400.42 → 391.75 | 11.925 → 11.638 | 20.811 → 20.521 | 598 / 589 |
| A2 → B1 return | 82 / 12 / 12 | 45 / 24 | 336.76 → 330.41 | 8.924 → 9.911 | 16.451 → 17.850 | 30 / 65 |
| A2 → B1 turns | 789 / 468 / 99 | 452 / 385 | 705.19 → 651.61 | 8.335 → 8.382 | 16.885 → 16.878 | 400 / 396 |
| A3 → B2 sprint | 743 / 168 / 133 | 390 / 301 | 399.14 → 390.49 | 10.926 → 11.260 | 19.522 → 20.076 | 613 / 669 |
| A3 → B2 return | 85 / 11 / 11 | 52 / 22 | 352.49 → 338.45 | 8.743 → 10.054 | 16.637 → 17.993 | 37 / 75 |
| A3 → B2 turns | 776 / 456 / 113 | 519 / 395 | 717.77 → 647.64 | 8.931 → 8.905 | 17.501 → 17.337 | 477 / 462 |

The remaining column excludes setup, planning, packing and sending
from the measured update. It includes membership comparisons,
restoration, group visibility, binding and bookkeeping. GPU clocks
exclude the first and last second of each section. The return is too
short for a reliable sample. Use the same [paired position rules](RUNTIME_VIEW_PLANNING.md#separate-the-sprint-and-turns).
Compare reciprocal single-tick positions within 25 cm with the same
phase, grounding and yaw within 0.01 radians. An eligible pair has
nonempty old and accepted lists on both sides. The final count also
requires equal numbers of tracked, planned and accepted pages, surface
entries, changed sources, old pages, uploads, instances and deferrals.
It cannot establish identical members. Time columns use **all** paired
positions in that row. Omit a section if no position qualifies.

**The binding saving repeats on turns. Whole-route improvement
remains unproven.** Read the first comparison as two controls, the
second as A2 followed by B1, the last as B2 followed by A3 with the
reference still on the left. The paired mean update on turns differed
by 11.68 µs between the controls. It fell 53.58 and 70.13 µs with
the change. Among pairs with equal publication counts on turns, the
update fell from 574.73 to 553.86 µs and from 575.90 to 523.43 µs.
Frames with source deferrals fell from 194 to 156 and 229 to 182.

The short return had more late frames in both comparisons. Over
the full routes B1 missed 2,255 versus 2,236 for A2. B2 missed
2,412 versus 2,400 for A3. Each B run had a worse p99 and maximum
frame interval than its corresponding control. The clock medians
were close within each pair, but the distributions differed and
both controls showed substantial timing variation. Preserve the
local change. There is no basis to enable or commit it.

### Why updating less will not reach 100 FPS on its own

Look for a current frame with exactly one physics step and three
consecutive frames in the same phase with no changed source and no
page revision. Subtract the entire measured grouped update and its
observer, holding all other spans fixed. This selection still includes
other owners' changes and may include delayed work. It does not imply
a stationary camera, identical draws or an empty GPU queue.

| Sprint | Selected frames | Mean physics callbacks ms | Mean process callbacks ms | Mean draw ms | Remaining mean ms | Draw alone above 10 ms | Remaining late at 61 |
|---|---:|---:|---:|---:|---:|---:|---:|
| A1 | 301 | 4.322 | 2.446 | 10.451 | 18.479 | 156 | 242 |
| A2 | 249 | 4.543 | 2.396 | 11.317 | 19.526 | 167 | 230 |
| B1 | 270 | 4.618 | 2.519 | 11.040 | 19.497 | 177 | 251 |
| B2 | 288 | 4.361 | 2.456 | 10.595 | 18.736 | 162 | 232 |
| A3 | 340 | 4.339 | 2.312 | 10.112 | 18.016 | 134 | 238 |

Every one of these 1,448 sprint frames still exceeded 10 ms. Drawing
alone did so on 796. The equivalent 1,522 turning frames also all
exceeded 10 ms after subtraction. Remaining means include other time
before and after process callbacks. Keep the [simulation](RUNTIME_TICK_TRIALS.md)
and [drawing](RUNTIME_DRAW_COSTS.md) investigations independent of
group publication. A real gain on an expensive transition leaves
ordinary recurring costs to be solved.

### Return to the ordinary renderer

Use the same walking script and build without grouping, the planner
probe or any other renderer trial. Keep the routine diagnostic and
one-second clock sampling to compare the same phases. The private
runs recorded no streamed occlusion policy mismatch or terrain
uploads and had empty building occlusion statistics.

| Ordinary renderer | Frames / ticks | Median / p95 / p99 / worst ms | Worst 60 mean ms | Over 10 / 13.1148 / 16.3934 / 16.6667 ms | Mean FPS |
|---|---:|---:|---:|---:|---:|
| [Settlement](../reports/checks/20261215T194817605980Z/run.json) | 3,576 / 3,839 | 17.109 / 25.835 / 29.898 / 39.801 | 26.7296 | 3,575 / 3,238 / 2,056 / 1,958 | 55.93 |
| [Apartments](../reports/checks/20261215T195036863526Z/run.json) | 2,240 / 1,805 | 13.243 / 17.702 / 21.230 / 28.992 | 18.5833 | 2,116 / 1,189 / 196 / 172 | 74.52 |

The ordinary settlement GPU medians were 825 MHz during movement
and 930 during rotation. Peak private and dedicated GPU memory
were 4.343 and 1.653 GiB. The apartments had a 1,200 MHz
median and corresponding peaks of 4.336 and 1.651 GiB.
These are real full-quality private diagnostics at the observed
clocks. They cannot establish a hardware ceiling or predict another
device's frame rate.

Use the closest preceding retained run B2 as a point of comparison.
There were 650 matched sprint positions and no qualifying turn pairs.
On the sprint the engine's mean draw-call count dropped from 4,955.67
to 4,537.33 and the draw interval from 11.545 to 11.238 ms. The full
frame grew from 19.550 to 20.144 ms. Only 254 of 650 intervals were
shorter. The ordinary route carries less instrumentation. This is
one comparison and the ordinary renderer ran second. The evidence
does not support switching.

**Prioritize the costs shared with normal play.** At the settlement,
all 1,046 single-tick sprint frames exceeded 10 ms. Of those, 946
missed 61 and drawing alone exceeded 10 ms on 745. Mean physics
callbacks cost 4.382 ms, process callbacks 2.324 ms and drawing
11.602 ms. At the apartments 1,768 of 1,774
single-tick frames exceeded 10 ms. Drawing alone exceeded 10 ms on
103. Physics callbacks, process callbacks and drawing averaged 3.699,
2.166 and 6.815 ms. The two locations need different proportions
of savings.
These spans include waits. Measure CPU work and scheduling before
moving more owners to workers. Give the next steady-state test the
same visible geometry, pass coverage, simulation ticks and input
age. Track repeated shadow, opaque and transparent submissions
independently, as in the [surface study](RUNTIME_SURFACE_WORK.md).
For the [simulation](RUNTIME_FRAME_PLAN.md#c-simulation-independent-of-character-art),
start with the actual movement and world-query costs. Preserve
movement results and the tick of each authoritative effect.

## Where the next experiment can help

**Keep unchanged groups visible through successful updates.** On
the settlement retained audit, 60,312 of the 72,302 hides involved
identical members and detail levels. At least 41,887 were enabled
again immediately on 1,647 frames with no deferrals. The upper bound
is 58,285, taking the smaller of matching hides and shows on each
frame. These are counts of operations. The exact cost of a redundant
hide and show remains unknown.

Removing entire timed spans gives the sensitivity below. Keep all
admission decisions fixed. Even the best correct implementation
must still apply real changes and check readiness.

| Settlement retained update | Over 1 ms | Over 1.5 ms | p99 µs | Worst µs |
|---|---:|---:|---:|---:|
| Measured | 329 | 147 | 1,783 | 3,603 |
| All page operations free | 248 | 25 | 1,446 | 3,603 |
| All group visibility operations free | 125 | 7 | 1,216 | 3,603 |
| Both free | 21 | 2 | 919 | 3,603 |

The slowest update, frame 2,695, changed no source. Setup took
804 µs and planning 2,162 µs. Another 637 µs remained. Keep the
[frame-wide measurements](RUNTIME_DRAW_COSTS.md) and scheduler timing
in scope. A single elapsed spike cannot distinguish CPU work from a
stall or loss of scheduling time.

1. Begin with the existing ordered native membership and generation
   checks. Prove how much of the engine work is redundant by replaying
   group activation on identical real inputs. Avoid another spatial
   index until the repeated work can justify it.
2. Keep a group active only while its entire ordered page and detail
   list, parent, transforms, bounds, geometry generation, mesh binding
   and picking metadata still match. Hide a dirty group before changing
   its buffer. Activate a source only when complete. On rejection hide
   every retained group of that source and restore all original pages
   immediately. Force failure before, during and after a multi-group
   update. Follow the first consuming draw and the next two draws.
3. Exercise edits, parent changes, shadow transitions, removal and
   reuse of IDs. Check moving presentation at full quality, real
   selection and physics, save restoration and guest reconnect. Keep
   visual membership local. An addon supplies ordinary resource IDs
   and revisions to the same owner. No art-specific code, new
   replication state or per-object GDScript callback is needed.
4. Compare with ordinary play, including the cost of grouping itself.
   Require three alternating full-quality pairs on each route with
   comparable clocks, no regression, memory headroom, integrated
   content loads and visual review under the [return criteria](FRAME_HEADROOM.md#delivery-order-and-return-criteria).
   Keep the runtime and binary uncommitted and disabled by default.

## Decision on group visibility

**Keep the last renderer trial local.** Two 15 December private
diagnostics answered the first question above. They used source
`ad020ce928f4`, save `7ea99014b9fe`, engine `12310c74bdda` and debug
structures `694fb7592226` (SHA-256 prefixes). The live path retained
page bindings but still hid and showed the groups. After each walk,
the debug reader replayed actual visibility and base-handle changes
on the surviving nodes, then restored their final state. One retired
node excludes that source's entire sampled range. The candidate skips
both transitions for an unchanged group in a successful update.

| Replay sample | Excluded updates / total | Changes before → after | Cycle reduction | Pairs beating control gap |
|---|---:|---:|---:|---:|
| [Settlement](../reports/checks/20261215T214310917707Z/run.json), early | 552 / 594 | 28 → 28 | No work avoided | 1 of 6 |
| Settlement, last turn | 0 / 1,090 | 8,191 → 4,145 | 48.98% | 6 of 6 |
| [Apartments](../reports/checks/20261215T214551150737Z/run.json) | 92 / 170 | 419 → 223 | 40.03% | 0 of 6 |

The final turn saved 49.01% wall time on those calls. At the apartments
the two controls differed by 217,002 cycles, more than the largest
paired saving of 211,627. Early settlement coverage was too sparse.
The loop excludes eligibility checks, buffer changes and drawing.
Static memory changes per timed window were +10,976, −4,312 and
+32,536 bytes respectively. Engine allocation counts and GPU savings
remain unknown. Neither walk met the frame gates.

Both walks checked every recorded update, with zero observed state
mismatches. The settlement had 10 pending sources at the end and the
apartments had none. The observer saw possible reuse on 1,695 and
124 frames. Two settlement events lacked two following draws. The
[reader](../tools/analyze_view_plan.py) reports complete three-draw
windows separately from isolated events. Successive events overlap.
These windows describe the observed control only.

**Stop here.** No live alternative, interruption under retained visibility,
moving image parity or ordinary-renderer win was established. Reopen
only if a complete update on the chosen rendering path could pay for
validation, recovery and the consuming draws. Reuse the fixed proof
instead of starting another search over group sizes.

From `TerraForest`, inspect the retained evidence with the first two
commands. The last two reproduce the diagnostic with the existing
[local build](RUNTIME_VIEW_PLANNING.md#reproduce). The experimental
`group-audit`, `group-cut` and `group-stable` modes remain unqualified.

```powershell
py -3 -B tools/analyze_view_plan.py reports/checks/20261215T214310917707Z --summary
py -3 -B tools/analyze_view_plan.py reports/checks/20261215T214551150737Z --summary
py -3 -B tools/run_walking_lab.py --source Wild_Forest --seconds 30 --pacing uncapped --sprint-jump --wait-idle --start saved --turn-sweeps --view-plan group-replay
py -3 -B tools/run_walking_lab.py --source Wild_Forest --seconds 30 --pacing uncapped --sprint-jump --wait-idle --start flats --building-front --view-plan group-replay
```

## Reproduce

From `TerraForest`, use the existing private lab with the uncommitted
structures debug build, walking script and launcher. Omit the view
plan switch and other experiments to return to ordinary play.
Rebuild only when the inputs change, following the [build and
admission procedure](RUNTIME_VIEW_PLANNING.md#reproduce). The release
addon is unchanged. The last two commands omit grouping entirely.

Capture identities share working source `44fb2d5110b6`, save
`7ea99014b9fe`, walking test `7d20cb21c7b3`, engine `12310c74bdda`
and structures debug `b062550ff9f7` (SHA-256 prefixes). The first
link attempt could not replace the debug DLL. An extra reservation
around a second attempt conflicted with the builder's existing
reservation and was stopped. Use the existing builder directly. The
successful build used its built-in reservation and compiled only the
changed structures translation unit. Check the [retention limits](DEVELOPMENT_RETENTION.md#page-bindings-2026-12-15).

```powershell
$base = @('--source','Wild_Forest','--seconds','30','--pacing','uncapped','--sprint-jump','--wait-idle')
$town = @('--start','saved','--turn-sweeps')
$street = @('--start','flats','--building-front')
py -3 -B tools/run_walking_lab.py @base @town --view-plan overlap
py -3 -B tools/run_walking_lab.py @base @street --view-plan overlap
py -3 -B tools/run_walking_lab.py @base @town --view-plan verify
py -3 -B tools/run_walking_lab.py @base @town --view-plan interrupt
py -3 -B tools/run_walking_lab.py @base @street --view-plan interrupt
py -3 -B tools/run_walking_lab.py @base @town --view-plan scratch
py -3 -B tools/run_walking_lab.py @base @town --view-plan retain
py -3 -B tools/run_walking_lab.py @base @town --diagnostic --sample-clocks
py -3 -B tools/run_walking_lab.py @base @street --diagnostic --sample-clocks
```

Use `scratch` and `retain` to compare page behavior inside grouped
rendering. They have the same lightweight history. In that history
`restored` always denotes the length of the previous set on changed
sources. It no longer equals the number of visits to restore originals
in the new path. Use the extra audit counters for reads and writes.
A valid diagnostic missing the absolute goal exits with code 2.
Use the [reader](../tools/analyze_view_plan.py) for ready and archived
captures. It [checks the extra counters](../tools/analyze_page_bindings.py)
and rejects incomplete or contradictory results.

```powershell
py -3 -B tools/analyze_view_plan.py reports/checks/20261215T192503329347Z --summary
py -3 -B tools/analyze_view_plan.py reports/checks/20261215T193853328343Z --compare reports/checks/20261215T194114113558Z --summary
py -3 -B tools/analyze_frame_budget.py --summary reports/checks/20261215T194817605980Z reports/checks/20261215T195036863526Z
py -3 -B tools/compare_sprint_positions.py reports/checks/20261215T194817605980Z reports/checks/20261215T194333677235Z
py -3 -B tools/test_analyze_page_bindings.py
```

The [script compilation](../reports/project_script_compilation/ff3899cf2809c00330f37bf50a8a151fc36b8b3006fb632833fc073bf9e1974a/summary.archive.json)
checked 1,953 managed scripts with stable inputs on the private
desktop. The [town sign test](../reports/checks/20261215T195340466556Z/run.json)
passed all 28 checks, including full-catalog lettering preparation
and reuse on the seventh title. The initial command omitted the
required completion text and was rejected before launch. The
successful headless command was

```powershell
py -3 -B tools/run_godot_check.py town_signs --require 'TOWN_SIGNS checks=' -- --lab-exclusive-runtime
```

The launch policy passed. The broader tooling suite ran 292 tests
with one skip and no failures. The offline checks reconstructed the
timed tables from the captures and reread the earlier planner
evidence. These tests do not establish gameplay or visual acceptance.

Original AI-assisted analysis of the TerraForest checkout and these
captures. Text under CC0-1.0, original code under 0BSD. No new
dependencies or external assets. Existing license exceptions remain.
