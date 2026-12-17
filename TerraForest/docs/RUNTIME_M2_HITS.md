<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · Authoritative hit detection

17 December 2026 · [Collision design](RUNTIME_M2_COLLISION_DESIGN.md#implementation-order-inside-m2)
· [Roadmap](RUNTIME_MILESTONES.md#delivery-roadmap)
· [Implementation plan](RUNTIME_IMPLEMENTATION_PLAN.md#collision-ownership)

**Gate 1 passed for the tested R4 gameplay queries.** The original world
lost all 194 target hits and all six corpse selections when the source
model was hidden. The new reader kept every one. It matched the visible
reference through movement, attacks, death, suspension and restore. Ordinary
play still uses the original path. This implementation is local, opt-in and
uncommitted. M2 remains blocked on the complete step. One attempt remains.

## What owns a hit

The existing world still clips the ray at intervening solids, excludes
resident bodies, deduplicates active corpses and chooses the nearest
eligible resident in the original order. Only the world can apply damage.
The player melee, ballistic and solo corpse-search callers continue to
use that same [world picker](../addons/characters/runtime/zombie_world.gd).
The [actor](../addons/characters/runtime/zombie.gd) uses the same posed
regions for its hand and mouth attacks. No new packets, colliders,
registration, simulation clocks or changes to the solver.

| Lifetime | Implementation in the local resident path |
|---|---|
| World load | The first parked actor prepares one shared set of 17 R4 clips. `resident_hit_tracks.gd` retargets the seven jaw, thigh, shin and torso channels to numeric properties. The original skeleton, action timing, interpolation, pauses, seeks and fades stay on the same animation player. Source clips remain intact. |
| Admission | The existing validated R4 geometry supplies the original 14 regions, surface arrays, weights, morph deltas, bind transforms and triangle order. Each anatomy owns a typed motion resource and one lazy cache. The world driver supplies the same program for live actors and saved bodies. Incompatible input fails admission in the trial. |
| Ordered query | `resident_hits.hpp` reads the gameplay skeleton or released physical members with their original death-pose offsets. Reuse requires identical transforms. A changed channel invalidates its region. Check missing parts on every read. A new pose in the same tick is visible immediately. |
| Exact evaluation | Evaluate the requested regions in source order. Retain the original weight normalization, morph arithmetic and fallback transform. Use exact per-surface bounds with the original 2 mm margin and the existing triangle test. Preserve ties. Recheck world occlusion, range, action eligibility and target identity on each call. |
| Presentation and release | Animation publishes weights to available draw nodes. Neither a camera nor a draw node supplies query values. Retirement releases the cache with its anatomy. A stale hit cannot damage the next generation. |

This separates **query execution after admission**. The original R4 scene,
skeleton and CPU geometry are still required to configure physics.
Construction, severing and presentation still have model dependencies.
A server that loads no render assets, a different gameplay rig, and network
transport remain unverified. The proposed pre-skinning bound has no timing
credit. A cold ray evaluates all eligible regions of each candidate that
passes the reference distance checks.

## Gameplay evidence

Steam Godot 4.7.2, fixed 60 Hz headless, exclusive protected desktop, AC
and Legion Quiet Mode. Two unchanged controls came first. A shadow run
queried both readers on the same poses. Only the original delivered damage
there. The paired runs then exercised the real host with either the
original reader (M) or the new reader (H) selected throughout each run.
Both used the same local build, original physics, R4 and Human R11 views.

| Check per run | Result |
|---|---|
| 20 snapshots × 27 rays, plus a first ray repeated in each grid | 194 hits and 346 misses. The ordered hashes match actor generation, part, point, normal, fraction, triangle count and metadata. Winning queries reported 480,592 triangle tests. Separate aimed probes hit all 14 parts. |
| Changing the view | Two independently switched cameras, source hidden, changed visual jaw weight and all 63 draws removed. H retained the visible results. With no draws or part lookup map it advanced from bite to a two-hand attack and back, matching both visible poses. |
| Animation | 17 clips × four seeks and three transition samples. All 1,666 region vertex arrays matched byte for byte. All 119 sets of five attack results and 17 playback witnesses matched. |
| Boundaries | Equal distance selected the same later actor. Degenerate, overlong and nonfinite rays missed. Moving the hips and restoring them in a single tick changed and restored the answer. A physical slab blocked a shot. Excluding it exposed the torso. A strike failed against cover and reached the authorized door adapter. |
| Damage | One right strike landed for 12. The missing left hand stayed ineligible. One firearm hit reduced torso health from 180 to 178, including the hidden H target. Suspended and retired targets rejected damage. |
| Downstream | The same ordered actor states, registration and shape witnesses, support and contact records, two-death and pressure cases, cancellation, restored motion and save bytes. Corpse aiming returned the same identity in all six sampled states. |

The tests exercise the host picker, actual damage, contact, controller
and loot paths. They do not certify every weapon, a whole rendered
encounter, a moving door sweep or a multiplayer session.

## Measured costs

Each cell gives **elapsed milliseconds / millions of main-thread CPU
cycles** over the indicated work. Controls measure initial variability.
Compare M1 with H1 and M2 with H2 in the recorded M H H M order.
The queries run after the ordinary step sample. The other rows overlap
their parent intervals. Do not add these costs to each other or subtract
the burst savings from a simulation step.

| Work | Control 1 | Control 2 | M1 | H1 | H2 | M2 |
|---|---:|---:|---:|---:|---:|---:|
| 20 first rays | 12.126 / 30.14 | 11.110 / 27.73 | 12.367 / 30.74 | 6.892 / 17.18 | 6.488 / 16.15 | 13.401 / 33.15 |
| 540 further rays | 300.288 / 710.77 | 280.664 / 668.24 | 320.235 / 767.75 | 27.250 / 67.17 | 25.502 / 61.22 | 343.606 / 835.52 |
| 100 post-ray attack checks | 8.014 / 20.04 | 7.447 / 18.61 | 8.513 / 21.28 | 3.897 / 9.73 | 3.559 / 8.89 | 7.947 / 19.84 |
| 595 checks on changing poses | 55.597 / 135.85 | 39.384 / 93.27 | 41.026 / 101.44 | 31.310 / 77.41 | 32.497 / 80.23 | 43.477 / 107.75 |
| 510 animation steps | 11.886 / 29.56 | 10.873 / 27.00 | 10.947 / 27.28 | 11.928 / 29.47 | 13.376 / 28.97 | 12.498 / 31.07 |
| First placement of two actors | 16.134 / 40.22 | 18.887 / 43.12 | 16.493 / 41.13 | 15.408 / 38.42 | 20.042 / 46.90 | 15.399 / 38.37 |
| All eight admission intervals | 33.400 / 78.19 | 33.858 / 80.14 | 44.876 / 92.12 | 31.779 / 79.28 | 41.031 / 98.09 | 33.902 / 78.37 |
| Three world starts | 2476.805 / 5942.39 | 2415.669 / 5723.15 | 2908.465 / 6577.80 | 2744.554 / 6452.71 | 2555.512 / 6112.26 | 2513.447 / 5959.63 |
| 105 attack and removal steps | 30.805 / 71.16 | 30.771 / 64.92 | 42.359 / 100.42 | 32.914 / 75.16 | 37.864 / 87.05 | 39.896 / 82.75 |

* **First rays** averaged 0.618 and 0.670 ms in M versus 0.345 and
  0.324 ms in H. These are first reads per observed snapshot. A pose
  may still match the preceding one.
* **Repeated rays** averaged 593 and 636 µs in M versus 50 and 47 µs
  in H, a 91.5% and 92.6% elapsed reduction. The worst 27-ray batch
  took 1.783 and 2.275 ms in H. Main-thread OS CPU time for the 540
  rays was 312.500 / 31.250 / 15.625 / 343.750 ms in run order.
  Windows CPU counters advanced in coarse increments. Use the paired
  cycle counts alongside elapsed time. The measured pool cost was at
  most 0.146 million cycles for this batch.
* **Post-ray attack checks** also beat the control spread on both clocks.
  On changing poses the two savings of 9.716 and 10.980 ms were smaller
  than the 16.213 ms control spread. Playback took 0.981 and 0.878 ms
  longer across 510 advances. Its cycle differences had opposite signs.
  There is no established playback or full-step improvement.

### Memory and preparation

Each full R4 cache allocated 14 packed arrays for 12,082 positions
(144,984 payload bytes). The first snapshot built 14 regions once and
reused them 768 times across the measured and follow-up checks, including
the hidden replay. The 20 first-ray intervals had a net static memory
delta of 37,264 bytes in M and 764,424 in H. Further rays added 331,168
bytes in both. Each query group had zero net new nodes and objects.
The changing-pose attacks added 556,444 bytes in each run. These are net
engine counters and explicit array counts. They do not measure every
transient allocator call or the process heap used by native containers.

Preparing the 17 clips took 10.936–13.305 ms per world during loading in
the final H pair. Across the three measured starts H used 6,727,267 more
net static bytes and 68 more objects, with the same 564 new nodes.
The worlds are sequential. Peak static memory rose by 2.13 MiB. No GPU
pass ran in this headless comparison.

### Full step still fails

Every run retained all 302 steps. Times are milliseconds. CPU columns
give main thread / worker pool totals. Switches count main-thread
context switches. Memory gives peak Godot static usage / process working
set / sampled private commit in MiB. Headless results cannot qualify a
rendered route.

| Run | p95 | p99 | Worst | Above 3 ms | Million cycles | CPU ms | Switches | Memory |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Control 1 | 2.111 | 11.267 | 18.437 | 10 | 547.13 / 329.20 | 187.500 / 171.875 | 551 | 256.06 / 344.18 / 343.45 |
| Control 2 | 1.859 | 11.811 | 21.351 | 10 | 551.18 / 314.75 | 203.125 / 328.125 | 565 | 256.06 / 344.30 / 343.62 |
| M1 | 2.399 | 16.773 | 23.145 | 13 | 644.33 / 365.49 | 265.625 / 78.125 | 685 | 256.09 / 344.68 / 343.89 |
| H1 | 2.292 | 15.660 | 18.736 | 11 | 580.74 / 317.91 | 281.250 / 0.000 | 598 | 258.22 / 346.45 / 345.68 |
| H2 | 1.515 | 11.379 | 26.126 | 8 | 608.71 / 331.94 | 296.875 / 218.750 | 629 | 258.22 / 346.22 / 345.25 |
| M2 | 2.164 | 10.944 | 18.470 | 9 | 577.16 / 305.92 | 203.125 / 265.625 | 595 | 256.09 / 343.96 / 343.28 |

**Stop here.** Keep the reader for the [physical definition review](RUNTIME_M2_COLLISION_DESIGN.md#implementation-order-inside-m2).
Preserve the current contact and registration rules until a proposed
mechanics change has its own acceptance criteria. The 750 µs preparation
limit and complete 3 ms step remain open. No route run, promotion or
use of the final attempt follows these component results.

## Reproduction and retained history

Run from `TerraForest`. The [offline verifier](../tools/analyze_resident_hits.py)
checks protected receipts, input and binary hashes, power, observer
lifetime, byte-level gameplay witnesses and the clock tables. Its
[unit tests](../tools/test_analyze_resident_hits.py) run without captures.

```powershell
py -3 -B tools/test_analyze_resident_hits.py
py -3 -B tools/analyze_resident_hits.py
py -3 -B tools/analyze_resident_hits.py --json
```

Local gameplay reproduction requires the retained trial sources and
isolated build. No project default or installed binary changes. The
protected launcher supplies the full resident configuration and adds
`--tf-resident-hits` only for H. Use `hit-controls` on the retained
pre-change inputs to reproduce the original noise samples.

```powershell
py -3 -B tools/build_resident_world.py
py -3 -B tools/run_resident_world_step.py hit-shadow
py -3 -B tools/run_resident_world_step.py hit-pairs
py -3 -B tools/analyze_resident_hits.py --repeat SHADOW_ID M1_ID H1_ID H2_ID M2_ID
```

Replace the five IDs with the stamps printed by the two protected runs.
The local manifests under `reports/retained_artifacts/` use
`resident-hits-<stage>-20261217.archive.json` on base `8a3636e5`.
Each owns the input revision and receipt hashes. Console logs remain
available through the repository retention reader.

| Stage | Reason retained |
|---|---|
| `setup`, `parse` | Fixture type error and a helper name conflicting with a Godot built-in. Neither produced a measurement. |
| `preflight`, `occlusion`, `door` | Slab awaiting physics, target moved before the strike, then a limb could reach past the slab. The final fixture separates the strike and the fully covered shot. Excluded from the cost comparison. |
| `controls` | Two unchanged runs with the complete original checks. |
| `late` | First shadow matched gameplay. Clip compilation during first admission raised that placement to 33.498 ms. Move it to the existing parked actor at world load. |
| `dictionary` | Earlier local implementation with one shared program and a dictionary per actor. Playback cost 30.34 / 34.33 / 32.21 / 28.28 million cycles in M H H M order. Keep the evidence for the typed channel change. |
| `owner` | Typed shadow, M1, H1, H2 and M2. Local extension key `5a31a99b3d858115abf938f14fbf148ec8edb60493fbbeccae0e93c4b6a102da`. No new assets, external dependencies or license exceptions. |
