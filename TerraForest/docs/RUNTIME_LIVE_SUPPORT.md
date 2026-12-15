<!-- SPDX-License-Identifier: CC0-1.0 -->
# Can the planner trust a previous physics answer?

15 December 2026 · Native ground queries · **Keep gameplay unchanged**

**Give collision owners responsibility for reporting when a body
leaves the world.** The navigator can retain a body in its list of
planning exclusions after the owner has stopped publishing it.
A retired handle alone cannot tell a reader when that happened or
which volume might have changed. The [first replay](RUNTIME_SUPPORT_REPLAY.md)
measured how much repeated work a short edit history might remove.
This test asks whether the owner and the physics engine support that
assumption at the instant of use.

## What the two controls establish

The [headless fixture](../tests/navigation_support_cache.gd) passed
40 checks in each of two private runs. Both produced the same ordered
keys, answers and decisions across 44,200 requests, including negative
answers. The 17-point regional detour digest still begins `a2027c0e1e2a`.
The observer compared 10,216 existing hits and 12,342 possible extra
hits with fresh physics. Every answer matched. No publisher was attached
in this part, so the observer withheld all extra hits.

A second scene uses 65 actual static bodies under translated and
rotated parents. Each body has two convex shapes. It reorders a
64-body exclusion list, swaps its first and sixty-fifth members, tests
an intentionally displaced declaration and restores it. It then
advances the native hinge through 24 poses across opening and closing,
retires a body and replaces it at the same placement with a different
physics handle. It deliberately leaves a gap before refreshing the
list. The path travels on a separate floor. This tests *disjoint*
geometry. The first scene separately includes the floor in its own
exclusion policy and verifies that the route is blocked and restored.

| Compound publisher control | First | Second |
|---|---:|---:|
| Complete passes / observed passes | 28 / 30 | 29 / 31 |
| Body observations missing / outside declared bounds | 1 / 1 | 1 / 1 |
| Convex shapes / transformed points | 3,838 / 30,704 | 3,966 / 31,728 |
| Joins / departures | 66 / 2 | 66 / 2 |
| Requests / current hits / extra matches | 3,600 / 120 / 3,360 | 3,600 / 120 / 3,360 |
| Withheld / remaining extra matches | 480 / 2,880 | 480 / 2,880 |
| Wrong answers / hulls outside current publisher volume | 0 / 0 | 0 / 0 |

The number of scheduler passes can vary. The request sequence, decisions
and answers matched across processes. The test detected the misplaced
box and the missing body. No hull escaped its owner's current box.

**Negative control.** Lower the floor by 16 cm with a warm cache.
Skip the required notification for one local plan. The current table
and proposed history agreed with each other on all 120 stale hits.
Fresh physics disagreed on **all 120**, starting at the first request.
After publishing the missing bounds, the next plan cast all 120 rays
and each of the six steps landed at the new height within 1 mm.
This demonstrates why a second lookup over recorded answers alone
cannot establish correctness.

The first two attempts (`212241028696`, `212534117372`) detected stale
hits but failed the waypoint check. The ordinary `route_points` API
returns regional paths only. Local comparisons using it could compare
two empty arrays. The headless debug reader now requires the origin
and six local waypoints. The regional result was independently unchanged.
Attempt `212753052306` failed to parse a variable declared inside a
conditional. The two passing receipts below include the scope fix.
Keep these attempts out of all timing comparisons.

The [fixed physical replay](RUNTIME_SUPPORT_REPLAY.md#fixed-work-with-real-physics)
still makes 21,386 calls instead of 33,228 for 43,442 requests in
an unchanged space with deliberate distant notifications. In six
adjacent pairs the 16-edit history reduced total thread cycles by
33.73% and wall time by 30.68%. All six beat their own same-process
direct control gap on both metrics. Coarse CPU time fell by 31.82%
in aggregate but only two pairs beat their control gap. These are
measurements of the existing fixed **geometry** trial. The trial
does not measure live policy changes, a faster search or frame savings.

## Streaming exposes an ownership gap

Both 30-second uncapped sprint-and-jump diagnostics used the same
source inventory (`f9d6e6b18593`), save (`7ea99014b9fe`), debug
world runtime (`1cac365fbd2b`) and engine (`12310c74bdda`).
The walking harness digest begins `908e6dc2dd8b`. Both ran at native
1920 × 1080 on the RTX 4050 Laptop GPU with occlusion off, on an
isolated desktop. All four checks loaded the same engine and native
runtime. The walks each had one publisher of eligible breakable bodies.

| Observations | Saved settlement | Apartment front |
|---|---:|---:|
| Consecutive physics ticks | 2,613–4,419 | 1,779–3,583 |
| Passes with complete observed membership / total | 1,708 / 1,807 | 1,471 / 1,805 |
| Policy entries across all passes | 37,219 | 67,499 |
| Current bodies found / missing | 37,070 / 149 | 63,444 / 4,055 |
| Joins / departures between successive observed sets | 32 / 11 | 679 / 615 |
| Transformed hull points checked | 296,560 | 507,552 |
| Policy publications / other edits | 12 / 0 | 57 / 0 |
| Planning support requests | 230,964 | 116,970 |
| Current casts / existing hits rechecked | 149,107 / 81,857 | 105,582 / 11,388 |
| Possible additional hits with scoped history | 38,631 (25.91%) | 13,480 (12.77%) |
| Withheld for incomplete observation history | 29,886 (77.36% of extra) | 4,607 (34.18% of extra) |
| Remaining extra matches / current casts | 8,745 (5.86%) | 8,873 (8.40%) |
| Fresh answer mismatches on current / proposed hits | 0 / 0 | 0 / 0 |
| Previously unseen columns / new vertical intervals | 82,651 / 3,393 | 86,761 / 1,330 |

The observed gaps span 99 and 334 planning passes. Counts of missing
entries include repeated observations of a single missing body.
A missing entry means its handle could not be resolved among the
current published bodies. It does **not** prove a collision was missed
or identify the precise time of retirement. No tested current body had
a wrong owner, missing shape, changed declaration or out-of-bounds hull.
No consecutive observations linked a handle to two identities.
Neither sequence rules out unobserved changes between checks.

The [residency update](../addons/world_runtime/navigation_residency.gd)
normally refreshes the [selected list](../addons/structures/door_interaction.gd)
on a 250 ms cadence. Service changes can publish earlier. Meanwhile
[collision streaming](../addons/structures/native/static_collision.cpp)
can free a body and erase its mapping. The [navigator](../addons/world_runtime/native/actor_interactions.cpp)
retains its last list until the next publication. This separation is
consistent with the gaps. To distinguish an actual retirement from
a missed or delayed publication, record the owner transition *when
it happens*. Never inspect an expired physics handle.

### What the live observer counts

* Keep the current direct cache, planner, motion checks, ordering,
  scheduling limits and exclusions. Simulate the alternate lookup
  in an independent table. Retain up to 16 intervening edits. Test
  the changed bounds against the full ray interval, including touching
  faces and 1 mm slack. Unbounded changes, missing history or overlap
  force a miss. The conservative replay that rejects every policy
  change again recovers **zero** casts on both routes.
* A current miss already issued a fresh engine cast. For a current hit
  issue one additional cast with the original query settings, restoring
  its endpoints. Compare hit or miss, exact height and normal. Record
  discrepancies without changing either cache's answer or the path.
  All 347,934 requests had a physical reference. The scoped replay also
  matched the live observer's hit and history-check counts.
* Before each pass, resolve the selected handles only through current
  owners. Check space, object, static mode, collision layer and the
  configured convex compounds. Use the server's [shape data and local
  transforms](https://docs.godotengine.org/en/stable/classes/class_physicsserver3d.html#class-physicsserver3d-method-shape-get-data)
  with its body transform. Test all eight vertices of each hull against
  the declared and current publisher volumes with 1 mm slack. This
  checks vertices. Jolt contact margins, swept shapes and collision
  identity remain separate requirements.
* Withhold an extra match if the observation is incomplete, or its
  previous revision is at or before the latest incomplete revision.
  This conservative rule can reject unrelated matches. The remaining
  subset is a diagnostic count. It cannot certify all collision
  providers, and it does not simulate a different query order after
  a mismatch. Neither strategy skipped any physical work in the walks.

## Consequences for the frame budget

| Diagnostic | Saved settlement | Apartment front |
|---|---:|---:|
| GPU MHz min / median / max, 28 samples each | 2,175 / 2,407.5 / 2,535 | 2,070 / 2,317.5 / 2,520 |
| Private / dedicated GPU peak MiB | 4,418 / 1,716 | 4,424 / 1,704 |
| Owner inspection µs per pass, mean / max | 78.1 / 1,173.6 | 125.2 / 445.1 |
| Total owner inspection / extra cast time ms | 141.19 / 324.61 | 226.07 / 28.79 |
| Mean outer planning call / inner planner µs | 897.1 / 799.8 | 428.2 / 284.5 |
| Draws / mean FPS | 1,699 / 56.49 | 2,896 / 96.41 |
| Median / p95 / p99 / max ms | 16.431 / 26.788 / 33.188 / 40.626 | 10.582 / 15.847 / 19.589 / 32.922 |
| Slowest rolling 60 mean ms | 25.328 | 15.616 |
| Over 10 ms / reserve / 61 FPS | 1,666 / 1,631 / 868 | 1,714 / 511 / 116 |
| Steps over 3 ms after removing boundary timers | 1,796 | 1,791 |
| Also remove whole planning call, steps over 3 ms | 1,789 | 1,751 |
| Remaining median step ms | 3.898 | 3.647 |
| Draws over 10 ms / reserve / 61 FPS without boundary timers | 1,666 / 1,631 / 827 | 1,677 / 487 / 111 |
| Also remove whole planning call, remaining misses | 1,666 / 1,625 / 629 | 1,526 / 389 / 90 |
| Remaining mean / worst draw ms | 16.602 / 38.288 | 10.021 / 30.189 |

The inner timer includes verification casts. The outer call also
includes publisher inspection. Rebuilding membership from the
server every step would spend **16.1 and 25.5 µs per remaining extra
match** on inspection alone. Additional reference casts on existing
hits averaged 4.0 and 2.5 µs. Those rays sample a different population.
Do not subtract the two as an estimate of profit. Keep the inspector
out of shipping play. The correct comparison measures publication and
consumption together at the same completed work.

The [offline calculation](../tools/analyze_support_replay.py) uses
each draw's recorded step count, including zero and catch-up. It
subtracts the two boundary probes once and then the whole outer
planning call once per step. It holds every other interval fixed.
A real scheduler can spend freed time on queued work and change the
following draw. Observer overhead, clock differences, the debug build
and differing completed work prohibit an FPS comparison with other
runs. Both diagnostic launches returned 2. Both missed the
[frame gates](RUNTIME_FRAME_PLAN.md#frame-budget-and-content-reserve).

## Implementation order

These are dependencies for any expansion of query reuse. The
[milestones](RUNTIME_MILESTONES.md) take precedence. Test the complete
actor update with current queries first. Broader reuse remains deferred
until the collision owner can prove complete transitions.

1. **Address the larger costs first.** On the settlement walk even
   deleting all planning time would leave the *mean* draw 6.60 ms
   above 10 ms. Test [preserving unchanged view bindings](RUNTIME_PAGE_BINDINGS.md)
   through a complete update and its first consuming draw. Independently
   measure [one ordered native update](RUNTIME_ACTOR_DECISIONS.md#next-proof-on-the-full-owner)
   of the host and active bodies, including immediate gameplay reads
   and inspection on demand. Retain all simulation events, animation,
   contact order, collision readiness, and full-quality visuals.
   Do not add reductions from separate experiments.
2. **Capture collision transitions at their source.** Add a bounded
   debug record at create, update and release in the native collision
   owner. Record world generation, owner and placement identity, body
   generation, previous and current bounds, physics tick and an ordered
   revision. Capture the old identity and volume before freeing its
   handle. Publish the completed transition before the next dependent
   query. Keep logical breakability and the current 64-member selection
   rules separate from the lifetime of a particular proxy. Leave the
   250 ms interest refresh alone. Rebuilding the whole list more often
   would still leave the ordering question open.
3. **Prove the handoff before permitting reuse.** In an opt-in
   observer, join each missing member to exactly one ordered retirement
   or mark the interval unknown. Require the old and new sides of a
   move, including intermediate hinge poses. Keep simple fixed limits
   and invalidate on overflow, missing sequence, owner change, reset,
   unbounded edit or ambiguous coverage. Never infer a new generation
   from the same raw handle. Re-run the deliberate faults. Require no
   unexplained gap and no fresh-answer difference before testing an
   alternative that can affect a path. Test destruction, restore,
   ID reuse, reordered delivery, stacked supports, moving vehicles,
   seams and incomplete readiness. Compare local and regional waypoints,
   blocked states, contacts, guards and completion. Live movement always
   checks physics.
4. **Account for cost and service.** Compare current and alternate
   owner plus lookup cost at identical completed work, with direct
   repeats, allocations, process peaks and overflow tests. Then
   restore the cooperative deadline and compare oldest request age,
   first usable route, work completed, tick pressure and full frame
   intervals. Test first visits separately. Neither history strategy
   can answer a previously unseen column. If publication costs more
   than recasting, retain direct lookup. Follow the [delivery gates](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
   before enabling, committing or submitting a runtime change.

Make this a capability of the existing native collision owner.
An ordinary [content package](RUNTIME_EXTENSION_DESIGN.md#the-next-native-boundary)
declares geometry and behavior. It never maintains cache entries.
Unverified custom publishers trigger conservative invalidation.
A network session transmits authoritative edits and identities. Never
serialize physics handles, hull observations or local lookup entries.
On a new world epoch or resynchronization discard the derived state.
Keep GDScript on setup and diagnostic reporting.

## Reproduce

From `TerraForest`, read the four receipts together. Short attempt
identifiers above refer to `reports/checks/20261215T<identifier>Z`.
The [audit](../tools/analyze_support_replay.py) reads hot and archived
logs. It rejects mixed builds and incomplete capture. A disagreement
with fresh physics remains visible in the report. Always check
`agrees_with_physics`, individual discrepancies and withheld counts.

```powershell
py -3 -B tools/analyze_support_replay.py --fixtures reports/checks/20261215T212825902206Z reports/checks/20261215T212852517826Z --walks reports/checks/20261215T212925304143Z reports/checks/20261215T213214787024Z
Push-Location tools
py -3 -B -m unittest test_analyze_support_replay test_analyze_frame_budget
Pop-Location
```

The **local, disabled, uncommitted** Windows debug experiment adds
a local waypoint reader in `actor_route.hpp` to the [existing file set
and admitted build procedure](RUNTIME_SUPPORT_REPLAY.md#reproduce).
The recorded working tree is based on `a85fefa1`. Its binary and
instrumentation are required to rerun these launches. Use the
existing matching build or follow that procedure before running
the two cases serially. No branch, world copy or export is needed.

```powershell
foreach ($i in 1,2) {
    py -3 -B tools/run_godot_check.py navigation_support_cache --headless --timeout 120 --require "NAVIGATION_SUPPORT_CACHE checks=40 failures=0" -- --lab-exclusive-runtime --lab-runtime-watch --support-lab --support-scoped --support-live
    if ($LASTEXITCODE -ne 0) { exit 1 }
}
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump --diagnostic --sample-clocks --tick-detail support-live --wait-idle
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start flats --building-front --seconds 30 --pacing uncapped --sprint-jump --diagnostic --sample-clocks --wait-idle --tick-detail support-live
```

The headless checks peaked at 154.0 and 156.9 MiB private.
The observer adds a 3 MiB lookup table and 452 bytes of history
to the existing 34,308,096-byte trace allocation, plus temporary
owner lists, result dictionaries and offline replay scratch.
Engine allocation counts remain unknown. Both walks crossed the
private memory warning. At admission for the second walk the volume
had 8.61 GiB free, below the 10 GiB warning and above the 2 GiB floor.
Report, archive and scratch allowances had 135.2, 1,786.7 and 206.3 MiB
remaining. Keep [existing limits](DEVELOPMENT_RETENTION.md#live-ground-checks-2026-12-15)
and the [storage findings](RUNTIME_STORAGE.md#after-the-page-binding-checks).
No budgets changed and no saved world was created or evicted.

The [archived private script check](../reports/project_script_compilation/13f25f43df1cce708462dc1da5b88fb8e056347ef860432ffe2243c6791c4a37/summary.archive.json)
compiled 1,953 of 1,953 scripts with unchanged inputs. Three launch
policy tests passed. The wider suite ran 319 tests with one skip.
The offline audit reconciled all ten headless checks and eight walks
across the four experiment versions, including archived logs.

Original AI-assisted research, tests and analysis for TerraForest.
This document is CC0-1.0 and new source is 0BSD. The linked engine
documentation informed the checks. No external implementation,
asset, dependency or license exception was added.
