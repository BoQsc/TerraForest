<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2.5 Publication and contact selection

17 December 2026 · [Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap) ·
[Decision](RUNTIME_IMPLEMENTATION_PLAN.md#m25-decision-on-timing-and-selection) ·
[Retained evidence](DEVELOPMENT_RETENTION.md#resident-authority-2026-12-17)

**Adoption blocked.** The opt-in game now has a single rule for when a
body appears and a single rule for choosing support. Both passed the
controlled checks. The cost limits failed. M2 remains at **1 of 2**
comparisons used. Keep normal play unchanged and preserve the final
comparison. No route, rendered run or headroom claim follows from this work.

The [subsequent first-use implementation](RUNTIME_M2_FIRST_USE.md)
retains these rules, including the distinction between an empty and a
primed model. See its [paired results](RUNTIME_M2_FIRST_COSTS.md).

## What the simulation owns

The [earlier controls](RUNTIME_M2_RECOVERY.md) published at offsets 59
and 71 and retained different points in four-slot reports. Keep both
measurements. The new rules replace only these two ambiguous behaviors.
All other movement, interactions, saved data and disposal still count.

| Boundary | Owner | Required action |
|---|---|---|
| Admission | Corpse store and world | Keep the save authoritative. Reserve one generation. Leave a rejected request in the store. Start at tick zero with no visible, searchable or colliding actor. |
| Preparation | World simulation | Allow one operation per distinct eligible 60 Hz tick. Stop the count while unavailable. Recheck the actor, generation, world, space, saved fields, range and terrain. Cancel obsolete work. |
| Publication | World simulation | Hold early work hidden. On the due tick verify pose and shape bindings and activate, adopt and expose together. A late result cannot publish. Retry under a fresh generation with the same saved identity. |
| Force integration | Physics body | Use current input for immediate impacts. A saturated report cannot establish rest. |
| After a solve | Resident world | Validate every surviving member before exposing a complete ordered record. A missing, clipped, invalid or ambiguous result cannot publish a partial set. |
| Next eligible consumer | Anatomy | Require the preceding solve in the same world and generation. Preserve the island review cadence even when there is no usable record. Keep a frozen record at its old tick. Withdraw it on wake until a new solve completes. |

The schedule for an intact body is **24 configuration + 1 pose + 13
single installs + 32 hand segments + 2 extra head operations + 1
commit = 73 eligible ticks**. That is about 1.22 seconds at 60 Hz
after admission, excluding the existing search interval and pauses.
Changing a proxy recipe requires changing and testing its reservation.
The world grants time independently of draw rate and elapsed CPU time.
A catch-up draw can include two operations. Charge both to that draw.

For support, keep the existing ground, layer, ray and normal checks.
Choose the lowest qualifying collider point by world Y. Break ties by
skeleton bone index, then lexicographically by the 21 unsigned 32-bit
words of the exact contact, then by signed terrain patch coordinates for
equal contacts on different patches. The words are peer category or
bone, two shape indices and six three-component vectors. Preserve each
occurrence. Process-local handles validate lifetime and connect islands,
but cannot choose the winner. Reduce impacts and player loads over all
valid contacts. Keep all island links. Detached parts retain their own
lifetime. The change adds no network messages or save fields. The
per-tick hashes and contact details belong to the local checks.

## What changed in the game

The existing store host calls the admission and publication rules from
the world update. The resident driver installs the separate native
anatomy and bone types in the isolated build. The rest solver consumes
the completed set through a weak reference. The installed game library
stays untouched. The local switches are `--tf-world-residents`,
`--tf-collision-readiness`, `--tf-resident-recovery` and
`--tf-resident-authority` together. The first three select the previous
recovery controller B. The fourth selects D. None are defaults.

## Controlled evidence

* **Same work.** Two B and two D processes used the Steam engine, AC
  power, Legion Quiet Mode, a private desktop and the same input and build
  hashes. Each ran 160 live updates, 273 actor turns, 616 slides, death
  at 112, suspension at 130–132, wake at 133, disposal and a restore.
  The first restore was canceled. Re-admission at offset 2 put the
  73rd grant at offset **75**. All four matched the 1,328-byte native
  save, initial physical handoff, movements and ordered contacts.
* **Actual decisions.** Each run recorded 48 live and 12 restored
  observations, including six frozen records. There were 2,310 live
  and 1,189 restored point occurrences, 3,148 from fresh solves.
  The independent reader used unsorted direct observations at solves
  123, 130, 143, 150, 157 and 249. Both D runs reviewed 350 points,
  accepted 216 candidates and encountered 74 equal heights. The winners
  were bones 8, 4, 4, 16, 4 and 4. Reversing and rotating the inputs
  produced the same decisions. The static and offline tests also check
  all 120 permutations of five points with ties and duplicates.
* **Timing.** At 30, 60 and 120 draws per simulated second, the intact
  body appeared at 73. Five unavailable ticks moved it to 78,
  a missing hand to 57 and a missing head to 70. At 30 draws per
  simulated second the frame-based control took 144 or 145 ticks.
  One early finish waited until 73. A deliberate late finish remained
  hidden and a new generation published at 73. Each successful case
  matched its first 16 downstream states and contact records across
  rates within the same model history.
  The empty and primed caches produced different initial geometry
  (`ce5c9e2d` and `3270fd29`). The controls did this too. Cross-history
  equivalence is unproven.
* **Streamed world.** Two controls and two D runs matched the initial
  player, rig and death input, and both hashes at all **4,650** live
  observations. Each tick covered the player, body transforms, velocities,
  sleep, joint types, freeze state and ordered contacts. All 15 interaction
  summaries and push counts 20, 125 and 231 agreed. Across both lifetimes
  each run processed 4,640 active and 15 frozen records. Both D runs made
  662 reviews, examined 111,660 entries, admitted 12,192 support candidates
  and tested 606,721 entries for impacts on resting groups. Both resolved
  three patch ties, observed player loads and released both generations.
  The two post-restore active records have aggregate coverage here. The
  separate controlled restore above compares every downstream state.

## Failures kept as tests

* Skipping the first contact read on wake originally shifted the solver
  clock. The restored physical state first differed at offset 9. Keeping
  the clock while refusing stale input restored the reference state.
* Changing the last member's contact allowance at solve 567 originally
  stopped the world. The corrected owner publishes no points at 567,
  reports one incomplete result and resumes at 568. All nine admissions
  release. Separate challenges cover stale tokens, removal while frozen
  and active, source and pose edits, cancellation and repeated availability.
* A secondary actor differed at steps 2–159 in one original run and
  one later D run. The old route check still had a time-based cutoff.
  The controlled fixture now supplies 12, 12 and 5 validated half-metre
  segments. Supplying 12, 12, 4 and 1 reproduces the other sequence of
  **all 160** state hashes with either controller. This demonstrates a
  mechanism. The earlier traces lack per-tick counts, so the historical
  cause is unresolved. Gameplay navigation is unchanged.
* In two earlier free-running D tests, one matched all 15 historical
  interaction summaries and the other matched none, with push counts
  15, 124 and 228. Both met the safety checks. Those captures lack the
  full input and tick record. They remain unmatched. The paired fixed
  check establishes a narrower result.
* **Ordinary game.** With the switches off, the existing residency,
  collision cloud, restore and reactivation checks passed. The native
  contract replay verified 876 service slots and 12 publications. It
  still detects both historical wake differences at offset 21.

## Cost and stopping condition

Each fixed candidate missed the **750 µs** limit at offsets 26, 29, 31,
32 and 75. D2 also missed 30 and 35. These calls include animation,
shape installation, head construction and publication. **Head construction
alone took 2.089 and 2.110 ms.** The controls also missed five and seven
times. No cost reduction is established. The two candidate admissions
took 19.5405 and 18.9345 ms, and the death steps 11.2137 and 10.6371 ms.
D2 also missed 3 ms at live step 129 and publication. Separate streamed
checks had nine and ten over-budget grants. One streamed collection alone
reached 3.563 ms. The two catch-up runs peaked at 4.228 and 3.537 ms of service per
draw. These are observations of instrumented work.

Event times are milliseconds. Request measures admission to the pending
list. Live and reload times span physics to process, including their
measurement work. Publication includes inspection of the transfer.
Service is the nested host update. The grouped table sums full service
calls after admission in the intact case, including catch-up. Forest
grant times cover just the internal operation. Contact collection, rest
and head timers are nested. Never sum them again. Order differences
count raw member observations that changed order versus B1 without
adding or losing a point.

Pool cycles and CPU cover observed workers. Short intervals can register
zero Windows CPU time. Node, static byte and object changes are net.
Peak memory includes evidence buffers. Allocation churn, total physics
storage and a bound on engine completion remain unknown. Headless checks
do not measure GPU cost or qualify presentation.

<!-- resident-authority -->
| Run | Publish | Service calls 3 to publish | Hull pending | Live / saved / peak points | Over 750 µs | Max service ms | At offset |
|---|---|---|---|---|---|---|---|
| B1 | 75 | 73 | 2 | 2310 / 1189 / 43 | 5 | 2.3570 | 31 |
| B2 | 75 | 73 | 2 | 2310 / 1189 / 43 | 7 | 2.1131 | 31 |
| D1 | 75 | 73 | 2 | 2310 / 1189 / 43 | 5 | 2.1501 | 31 |
| D2 | 75 | 73 | 2 | 2310 / 1189 / 43 | 7 | 2.1787 | 31 |

| Run | Admit live | Die | Suspend | Wake | Cancel | Request | Publish | Freeze save | Wake save | Release |
|---|---|---|---|---|---|---|---|---|---|---|
| B1 | 24.8802 | 10.5696 | 0.4742 | 0.5442 | 0.0636 | 0.0745 | 2.6208 | 0.1501 | 0.5997 | 0.5009 |
| B2 | 23.8468 | 22.5276 | 0.6041 | 1.1366 | 0.0659 | 0.0818 | 3.4506 | 0.1897 | 1.4974 | 0.5785 |
| D1 | 19.5405 | 11.2137 | 0.4362 | 1.4872 | 0.0652 | 0.0833 | 2.8276 | 0.1353 | 0.4928 | 0.4794 |
| D2 | 18.9345 | 10.6371 | 0.6091 | 0.7239 | 0.0677 | 0.0889 | 3.5994 | 0.1883 | 0.6263 | 0.5086 |

| Run | Live ms | Reload ms | Within reload, host ms | Live / reload max ms | Over 3 ms, live / reload |
|---|---|---|---|---|---|
| B1 | 116.5967 | 25.9974 | 18.2450 | 24.8802 / 2.6208 | 2 / 0 |
| B2 | 148.4300 | 33.5771 | 21.3256 | 23.8468 / 3.4506 | 4 / 1 |
| D1 | 111.1461 | 26.0104 | 18.3974 | 19.5405 / 2.8276 | 2 / 0 |
| D2 | 119.9892 | 31.5526 | 21.8897 | 18.9345 / 3.5994 | 3 / 1 |

| Run | Interval | Main / worker Mcycles | Main / worker CPU ms | Net nodes / bytes / objects | Process / engine peak MiB |
|---|---|---|---|---|---|
| B1 | live | 254.353 / 215.165 | 93.750 / 78.125 | 0 / 1,789,696 / 92 | 213.23 / 142.59 |
| B1 | restore | 60.871 / 17.898 | 15.625 / 0.000 | — | — |
| B1 | service | 45.112 / 0.000 | 15.625 / 0.000 | 110 / 1,348,347 / 159 | — |
| B2 | live | 319.806 / 230.546 | 125.000 / 15.625 | 0 / 1,788,544 / 92 | 212.96 / 142.59 |
| B2 | restore | 74.892 / 24.704 | 31.250 / 0.000 | — | — |
| B2 | service | 53.097 / 0.000 | 31.250 / 0.000 | 110 / 1,348,347 / 159 | — |
| D1 | live | 248.966 / 211.184 | 109.375 / 62.500 | 0 / 1,787,568 / 92 | 212.81 / 142.59 |
| D1 | restore | 62.180 / 15.111 | 31.250 / 0.000 | — | — |
| D1 | service | 45.518 / 0.000 | 15.625 / 0.000 | 110 / 1,347,723 / 159 | — |
| D2 | live | 263.079 / 232.613 | 93.750 / 156.250 | 0 / 1,788,720 / 92 | 212.91 / 142.59 |
| D2 | restore | 74.348 / 20.970 | 31.250 / 0.000 | — | — |
| D2 | service | 54.458 / 0.000 | 15.625 / 0.000 | 110 / 1,347,723 / 159 | — |

| Run | Live order Δ | Reload order Δ | Collect µs | Max µs | Live rest µs | Saved rest µs | Max rest µs | Head build µs | Rig bytes |
|---|---|---|---|---|---|---|---|---|---|
| B1 | 0 | 0 | 1283 | 53 | 442 | 95 | 87 | 2276 | 108824 |
| B2 | 9 | 12 | 3550 | 2049 | 514 | 126 | 80 | 2040 | 108824 |
| D1 | 12 | 15 | 1216 | 54 | 373 | 75 | 53 | 2089 | 108824 |
| D2 | 12 | 15 | 1467 | 60 | 588 | 95 | 178 | 2110 | 108824 |

| Mode | Model cache | Draw Hz | Visible tick | Draws | Ticks >750 µs | Max tick µs | Draws >750 µs | Max draw µs |
|---|---|---|---|---|---|---|---|---|
| B | Empty | 30 | 145 | 73 | 8 | 3702 | 8 | 3760 |
| B | Empty | 30 | 145 | 73 | 12 | 3974 | 12 | 4032 |
| B | Primed | 30 | 144 | 73 | 10 | 2659 | 10 | 3004 |
| B | Primed | 30 | 144 | 73 | 5 | 2132 | 6 | 2164 |
| D | Empty | 30 | 73 | 37 | 8 | 3758 | 9 | 4228 |
| D | Empty | 60 | 73 | 73 | 8 | 3363 | 8 | 3363 |
| D | Empty | 120 | 73 | 73 | 8 | 3621 | 8 | 3621 |
| D | Primed | 30 | 73 | 37 | 7 | 2346 | 6 | 3537 |
| D | Primed | 60 | 73 | 73 | 7 | 4150 | 7 | 4150 |
| D | Primed | 120 | 73 | 73 | 6 | 2104 | 6 | 2104 |

| Forest | Fresh points | Max body | Max rig | Seams | Collect µs | Max µs | Grants >750 µs | Max grant µs |
|---|---|---|---|---|---|---|---|---|
| B1 | 783157 | 131 | 317 | 3 | 261959 | 1433 | 6 | 3465 |
| B2 | 783157 | 131 | 317 | 3 | 312845 | 487 | 9 | 4727 |
| D1 | 783157 | 131 | 317 | 3 | 320157 | 1593 | 9 | 4447 |
| D2 | 783157 | 131 | 317 | 3 | 333351 | 3563 | 10 | 5912 |
<!-- /resident-authority -->

**Return condition.** Keep the appointment and complete-set contract.
Before enabling or committing the game changes, establish an exact
first-use path for both cache histories. Include admission, pose-dependent
shapes, constraints, ordered registration, contact handling, catch-up,
engine completion, handoff and release. Require ≤750 µs for preparation,
≤3 ms for every complete step, unchanged downstream decisions, repeatable
streamed inputs and no unmatched costs. Follow the [last comparison
gate](RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt). No
further tuning sweep or scored run follows from these results.

## Reproduce

From `TerraForest`, the first command verifies the saved evidence offline.
The remaining commands require the local, uncommitted component and
existing development tools. They run protected, temporary checks.
Keep the installed engine, power mode and ordinary game settings.

```text
python -B tools/analyze_resident_authority.py --check
python -B tools/build_resident_world.py
python -B tools/run_resident_world_step.py authority
python -B tools/run_resident_world_step.py authority-delay
python -B tools/run_resident_world_step.py authority-forest
```

Receipts below are grouped by check, in execution order within each
group. The last four use `python -B tools/run_godot_check.py TEST`
followed by `--headless --timeout 150 --require "failures=0"` and
`-- --lab-exclusive-runtime --lab-runtime-watch`. Replace `TEST` with
`zombie_residency_lifecycle`, `zombie_collision_cloud`,
`corpse_restore_cost` or `zombie_ragdoll_reactivation`.

* Fixed B, B, D, D
  `20261217T075452165969Z` `20261217T075515384763Z` `20261217T075527851332Z` `20261217T075539721394Z`
* Empty then primed B at 30
  `20261217T075551967525Z` `20261217T075609478710Z` `20261217T075622047942Z` `20261217T075634391159Z`
* Empty D at 30, 60, 120
  `20261217T075647529512Z` `20261217T075704650608Z` `20261217T075716751562Z`
* Primed D at 30, 60, 120
  `20261217T075729439446Z` `20261217T075742118795Z` `20261217T075759626824Z`
* Delayed route B, D
  `20261217T075820616562Z` `20261217T075835137689Z`
* Forest B, B, D, D
  `20261217T074705365432Z` `20261217T074849789661Z` `20261217T075109799907Z` `20261217T075300563697Z`
* Ordinary lifecycle, cloud, restore, reactivation
  `20261217T075906273986Z` `20261217T075918553416Z` `20261217T075931731968Z` `20261217T075942463458Z`

Original CC0-1.0 planning text and measurements, AI-assisted from the
maintainer's brief and the local TerraForest implementation.
