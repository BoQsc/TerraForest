<!-- SPDX-License-Identifier: CC0-1.0 -->
# M2 · One simulation and independent character views

17 December 2026 · [Architecture](RUNTIME_IMPLEMENTATION_PLAN.md#architecture-content-and-frame-rate)
· [Milestones](RUNTIME_MILESTONES.md#delivery-roadmap)

## Result

**Local display independence passed. M2 remains blocked on cost.** The
same resident can appear as Human R11 in the player camera and Zombie R4
to a distant observer. They can exchange views, share a representation or
hide it. No animation clock or physical binding changes hands. In the final
version, the first two admissions create **zero secondary draw nodes**.
The display owner creates the 48 nodes later, after the world step closes.
The measured interval includes that work. Total time moved in opposite
directions in the two pairs.

Keep the implementation disabled and local. Use the fixed M comparison
and its original collision and registration order. Preserve the remaining
scored attempt. First use, the 750 µs preparation budget, the 3 ms step, visual quality and
61 FPS all remain unqualified.

### What the game owns

| Owner | Responsibility | Lifetime |
|---|---|---|
| Resident driver | One controller, pose clock, authoritative source rig, anatomy, hit tests, registration, recovery and save data. | The original generation, even when nobody draws it. The saved actor joins presentation only after successful publication. |
| Appearance definition | Read the existing R11 meshes and skin off-tree during world setup. Resolve the 59 joint names and parents, validate the rest frames and compile 59 corrected inverse binds. Keep 23 visible mesh descriptions, excluding equipment. | One prepared definition per opted-in world. Camera changes perform no resource loading. A source-only world needs no alternate definition. |
| Presentation owner | Index cameras and actor generations. Coalesce pending draw choices per actor. Apply them after simulation completion at process entry. A real renderer also drains changes made later, before drawing. | Work only for changed actors. No per-actor update, second simulation or change to physics scheduling. |
| Observer | Select hidden, original or alternate independently by actor. Share one draw set per form across observers on the same local skeleton. | Four camera slots on bits 12–15, numbered from zero. Register consumers of different views explicitly. A camera copying the player's mask follows the player. |

The primary camera is registered by the game. With no registered views the
owner removes the source meshes from the camera masks. The original source
remains present because its pose and mesh data still determine gameplay.
A mesh replacement cannot alter which actor receives a turn. In the real
two-camera case the second view had its own viewport and transform in the
same 3D world.

For a matched joint, the alternate bind is
`inverse(source global rest) × alternate global rest × alternate bind`.
This retains the alternate bind space while consuming the source pose.
The largest measured rest reconstruction error was below 0.000001,
against a rejection threshold of 0.00001. Only mesh instances are added
under the shared skeleton. R11 has no segmented damage representation.
An incompatible rig, unprepared alternate or missing limb selects the
original segmented model with its current cuts. No duplicate caster is
requested from the alternate while the source also draws.

A choice carries world identity, a non-reused observer ID, the simulation
generation and a serial. The owner retains the requested form and accepts
only the latest outstanding ticket for that observer and generation.
Retirement removes pending and accepted work. A late ticket cannot change
a replacement that happens to have the same persistent identity. Camera
withdrawal restores the reserved mask bits without overwriting unrelated
changes. These are local choices. No display state or per-limb traffic
was added to saves or networking.

### Scope

The local scene shares the actual evaluated skeleton. It does not send
a pose stream to a second process. Kinematic interpolation between
network snapshots, independent clients and a server stripped of source
assets remain outside this check. Production visual LODs, impostors,
per-view shadows, transition quality and art approval remain open. The
next simulation decision is the [supported content workload](RUNTIME_IMPLEMENTATION_PLAN.md#how-to-judge-a-content-set).
Changing physical authoring requires a separate gameplay decision.

## Verification

* **Arena.** Two runs before runtime changes, two alternating control and
  dual pairs, single and absent views, then two alternating immediate and
  batched pairs plus single and absent views. Compare each to the earlier
  [M reference](RUNTIME_IMPLEMENTATION_PLAN.md#view-independence-in-the-game).
  Each run covers 302 complete steps in the live/reload, pressure and
  deferred worlds. A separate 105-tick strike sequence records 99 actor
  states. The right hand hit at offset 35 for 12 damage at the same point.
  The left attack was refused after hand loss.
* **Authority.** Compare 160 motion samples, 616 slides, seven source
  snapshots, 96 ordered physical records, support decisions, admission,
  death during a swap, concurrent activation, suspension, wake, load,
  pressure, removal and the 1,328 saved bytes. The original 40 source
  meshes must still agree. The additional 23 are checked separately.
  The unprocessed engine reports still vary, including between controls.
  The existing ordered gameplay packets, downstream motion and saves
  matched. A future reader of raw enumeration would require its own proof.
* **Main scene.** Five protected temporary loads of `demo/world.tscn`
  include three controls. Two runs use the player camera and a second
  camera more than 20 m from the actor. Each checks all 4,650 consecutive
  player, rig and contact records, 12 paused observations, 15 interaction
  phases, 783,157 contact points, 15 resting bodies, 14 joints, publication
  at offset 73 and the first fresh contact after wake. The three pushes
  recorded 20, 125 and 231 contacts. Earlier F, M, direct and batched
  histories match. No persistent world was written.
* **Cameras.** Two private Vulkan renders on the same Steam build.
  Each checked seven paired states and 14 image comparisons. The same
  pose produced identical RGB hashes across cameras after exchanging the
  forms. Moving or hiding the left camera's subject left the right-hand
  image unchanged. Sharing, a second pose and fallback on limb loss
  worked. A foreign world, duplicate camera and fifth observer were
  refused. Both saved grids match byte for byte.
* **Ordinary play.** With all resident switches off, the existing
  residency, collision cloud, corpse restore and ragdoll reactivation
  controls passed before and after the queue change.

The complete streamed history SHA-256 is
`0e8e111c87fb136710566cb5a8be1654f1a34f6218e27593c4fc7d5b0da6b005`.
The camera grid SHA-256 is
`57322f9d96de4bfdf40342572693661b9a433fc7a89deb5a4b84b29ecd7d70f6`.

## Measurements

No FPS comparison. The protected runner used one fixed 60 Hz simulation
tick per process interval, AC, Legion Quiet Mode, Steam 4.7.2, the same
native binding and the existing model preparation path. The exclusive
runtime slot and input and power checks passed. The first two controls
precede runtime edits. The subsequent comparisons keep inputs fixed
within each series. Different rendering work cannot establish savings.

Times are wall ms unless labeled otherwise. CPU columns list main and
sampled worker pool million cycles followed by main and pool CPU ms.
OS thread times are quantized. A zero sample cannot prove zero work.
Deltas are net nodes, Godot static bytes and live objects inside each
scope. They do not count transient allocation calls. Private commit and resident working set are sampled process peaks.
All observations include the instrumented build and the sampling overhead.

### Final handoff

The direct control reads the same definition and builds the same meshes.
Only the publication point changes. Each active two-view run creates
299 meshes and 13 holders across four worlds. The queue holds at most
one entry per actor. The largest observed batch has two actors.
All 32 direct applications ran in physics. All 19 batched applications
ran outside physics with the native step closed. Retirement canceled one
accepted change. A separate outstanding ticket was rejected on replay.

The two-actor call dropped from 112 to 64 new nodes and from 197 to 147
net objects in both pairs. This moved 48 nodes to presentation. No draw
was removed. Direct admission took 24.208 and 21.180 ms. Queued admission
took 20.309 and 20.366 ms. Main cycles moved in opposite directions.
The first complete batch took 1.435 and 1.481 ms. Its objects still cost
time and memory before the first draw.

| Run | Admit ms | Admit CPU | Admit deltas | Batches | Display ms | Display CPU | Display deltas |
|---|---|---|---|---|---|---|---|
| Direct 1 | 24.208 | 59.841 / 0.025 / 31.250 / 0.000 | 112 / 1,976,820 / 197 | 32 | 8.301 | 19.935 / 0.642 / 0.000 / 0.000 | 312 / 1,927,872 / 325 |
| Batch 1 | 20.309 | 50.498 / 0.032 / 15.625 / 0.000 | 64 / 1,694,828 / 147 | 19 | 7.867 | 18.957 / 0.135 / 0.000 / 0.000 | 312 / 1,924,288 / 325 |
| Direct 2 | 21.180 | 45.510 / 0.000 / 31.250 / 0.000 | 112 / 1,976,820 / 197 | 32 | 7.379 | 18.295 / 1.598 / 15.625 / 0.000 | 312 / 1,997,768 / 325 |
| Batch 2 | 20.366 | 50.744 / 0.000 / 15.625 / 0.000 | 64 / 1,694,828 / 147 | 19 | 8.489 | 20.715 / 0.667 / 15.625 / 0.000 | 312 / 1,924,288 / 325 |
| Single | 18.572 | 44.939 / 0.000 / 15.625 / 0.000 | 64 / 1,698,220 / 147 | 11 | 0.884 | 2.158 / 0.031 / 0.000 / 0.000 | 0 / -1,376 / 0 |
| Absent | 16.895 | 41.768 / 0.000 / 15.625 / 0.000 | 64 / 1,698,220 / 147 | 11 | 0.879 | 2.140 / 0.047 / 0.000 / 0.000 | 0 / -1,376 / 0 |

The next table includes the presentation work in the 302 complete
intervals. The separate strike world is included in display counters
above, outside the 302 steps. Never add nested intervals to the enclosing
total. The raw offsets here are relative to Direct 1.

| Run | Cold ms | Total ms | p95 ms | Max ms | Over 3 ms | Mcycles and CPU ms | Private / resident MiB | Raw live offsets | Raw reload offsets |
|---|---|---|---|---|---|---|---|---|---|
| Direct 1 | 27.976 | 323.055 | 2.292 | 27.976 | 12 | 704.491 / 440.868 / 296.875 / 187.500 | 333.5 / 337.3 | None | None |
| Batch 1 | 24.742 | 337.691 | 2.185 | 24.742 | 8 | 765.546 / 365.143 / 359.375 / 0.000 | 333.3 / 336.9 | None | 6–11 |
| Direct 2 | 22.982 | 320.521 | 2.275 | 24.878 | 12 | 696.423 / 377.283 / 281.250 / 78.125 | 344.0 / 344.6 | 134–142 | 0–5 |
| Batch 2 | 24.887 | 309.421 | 1.782 | 26.510 | 9 | 711.137 / 386.463 / 265.625 / 156.250 | 343.5 / 344.2 | None | 0–5 |
| Single | 21.373 | 275.686 | 1.460 | 21.373 | 9 | 639.083 / 410.648 / 265.625 / 187.500 | 215.6 / 219.4 | None | 6–8 |
| Absent | 20.148 | 295.132 | 1.736 | 28.491 | 10 | 662.700 / 384.733 / 234.375 / 0.000 | 220.3 / 224.7 | None | 0–5 |

**Stop here.** The two complete totals moved by +14.636 and −11.100 ms.
The batched runs still recorded eight and nine intervals over 3 ms.
This is evidence that the game can separate the two lifetimes. It does
not establish a repeatable reduction in whole-step cost or a qualifying
route. No alternative registration, simplified collisions or visual
timing credit.

### First implementation and controls

The original test exposes actor meshes directly during admission.
Both cameras see the original in each control. Dual adds R11. Single
registers only the source view. Absent registers none. The routing column counts applied changes to view membership,
visibility and fallback. Raw offsets here use Before 1 as the reference.

| Run | Receipt | Raw live offsets | Raw reload offsets | Added mesh nodes | Routing changes |
|---|---|---|---|---|---|
| Before 1 | 20261217T114421681675Z | None | None | 0 | 0 |
| Before 2 | 20261217T114432540925Z | 134–142 | 6–11 | 0 | 0 |
| Control 1 | 20261217T115820415624Z | 134–142 | 6–11 | 0 | 0 |
| Dual 1 | 20261217T115835090533Z | 134–142 | 0–11 | 299 | 30 |
| Control 2 | 20261217T115851338780Z | None | 6–11 | 0 | 0 |
| Dual 2 | 20261217T115904671416Z | 134–142 | 6–11 | 299 | 30 |
| Single | 20261217T115921960227Z | 134–142 | 0–11 | 0 | 13 |
| Absent | 20261217T115935711784Z | 133–144 | 6–11 | 0 | 13 |

| Run | Total ms | p95 ms | Max ms | Over 3 ms | Mcycles and CPU ms | Private / resident MiB |
|---|---|---|---|---|---|---|
| Before 1 | 270.931 | 1.982 | 20.047 | 9 | 595.217 / 376.608 / 234.375 / 109.375 | 217.1 / 221.2 |
| Before 2 | 295.781 | 2.179 | 29.451 | 12 | 625.240 / 352.343 / 234.375 / 359.375 | 243.1 / 256.2 |
| Control 1 | 246.413 | 1.390 | 18.447 | 9 | 554.575 / 392.031 / 234.375 / 156.250 | 213.4 / 217.3 |
| Dual 1 | 267.010 | 2.114 | 20.010 | 9 | 583.855 / 358.421 / 187.500 / 343.750 | 333.9 / 337.4 |
| Control 2 | 279.291 | 1.980 | 18.874 | 9 | 607.750 / 387.096 / 234.375 / 296.875 | 215.5 / 220.1 |
| Dual 2 | 246.835 | 1.341 | 20.961 | 11 | 551.876 / 295.410 / 171.875 / 187.500 | 335.4 / 339.0 |
| Single | 228.391 | 1.128 | 19.721 | 8 | 523.639 / 283.810 / 187.500 / 203.125 | 218.9 / 223.3 |
| Absent | 258.082 | 2.011 | 21.059 | 11 | 545.711 / 298.747 / 250.000 / 78.125 | 217.5 / 221.6 |

**Setup is separate.** Open and close cover four independent worlds,
including viewport creation and release. Loading and compiling the
second appearance cost 729–924 ms per cold arena in the dual pairs.
The game scene already used the Human resource. Its direct and
batched display setup observations were 2.390 and 2.665 ms respectively.
Do not generalize those warm results to a cold load. In the fixed arena,
the second definition raised sampled private peaks by about 120 MiB.
A camera swap never loads an asset. Source-only and absent cases loaded
no second appearance.

| Run | Open ms | Human setup per world in ms | Mcycles and CPU ms | Open deltas | Close ms | Close deltas |
|---|---|---|---|---|---|---|
| Before 1 | 322.889 | — | 748.540 / 0.000 / 328.125 / 0.000 | 772 / 14,719,259 / 3,100 | 10.340 | -631 / -11,502,363 / -2,819 |
| Before 2 | 340.266 | — | 828.414 / 0.000 / 343.750 / 0.000 | 772 / 14,719,259 / 3,100 | 10.645 | -631 / -11,502,363 / -2,819 |
| Control 1 | 297.103 | — | 722.936 / 0.000 / 296.875 / 0.000 | 772 / 14,722,367 / 3,100 | 8.616 | -631 / -11,502,587 / -2,819 |
| Dual 1 | 3541.764 | 775.0 / 924.0 / 742.1 / 775.4 | 8263.942 / 0.000 / 3375.000 / 0.000 | 772 / 344,192,545 / 3,480 | 35.960 | -631 / -340,322,611 / -3,195 |
| Control 2 | 316.810 | — | 762.772 / 0.000 / 312.500 / 0.000 | 772 / 14,722,367 / 3,100 | 9.731 | -631 / -11,502,587 / -2,819 |
| Dual 2 | 3359.991 | 792.2 / 802.1 / 735.1 / 728.5 | 8010.299 / 0.000 / 3156.250 / 0.000 | 772 / 344,192,545 / 3,480 | 38.209 | -631 / -340,322,611 / -3,195 |
| Single | 282.972 | — | 695.240 / 0.000 / 312.500 / 0.000 | 772 / 14,928,681 / 3,112 | 12.626 | -631 / -11,517,923 / -2,827 |
| Absent | 304.943 | — | 727.790 / 0.000 / 281.250 / 0.000 | 772 / 14,917,529 / 3,108 | 8.573 | -631 / -11,506,851 / -2,823 |

The cold pair and the separate strike sequence use B for before,
C for control, D for dual, S for single and A for absent. The strike
intervals run from each physics signal through the process boundary.
They include admission, hand loss, removal and reuse. These intervals
use different endpoints from the complete timeline.

| Run | Scope | Wall ms | Mcycles and CPU ms | Net nodes / bytes / objects |
|---|---|---|---|---|
| B1 | Cold pair | 16.470 | 40.839 / 0.000 / 15.625 / 0.000 | 64 / 1,693,364 / 145 |
| B1 | Strike sequence | 37.677 | 83.718 / 143.068 / 15.625 / 15.625 | -46 / 124,125 / -63 |
| B2 | Cold pair | 17.795 | 44.038 / 0.059 / 31.250 / 0.000 | 64 / 1,693,364 / 145 |
| B2 | Strike sequence | 47.592 | 102.140 / 170.522 / 46.875 / 109.375 | -46 / 124,125 / -63 |
| C1 | Cold pair | 16.124 | 40.173 / 0.000 / 0.000 / 0.000 | 64 / 1,693,364 / 145 |
| C1 | Strike sequence | 32.825 | 71.799 / 128.476 / 31.250 / 187.500 | -46 / 124,125 / -63 |
| D1 | Cold pair | 18.320 | 45.450 / 0.000 / 15.625 / 0.000 | 112 / 1,975,732 / 197 |
| D1 | Strike sequence | 42.695 | 96.264 / 145.655 / 46.875 / 78.125 | -46 / 124,465 / -63 |
| C2 | Cold pair | 16.704 | 41.642 / 0.000 / 15.625 / 0.000 | 64 / 1,693,364 / 145 |
| C2 | Strike sequence | 33.678 | 73.061 / 126.189 / 15.625 / 0.000 | -46 / 124,125 / -63 |
| D2 | Cold pair | 19.037 | 43.043 / 0.000 / 15.625 / 0.000 | 112 / 1,975,732 / 197 |
| D2 | Strike sequence | 29.432 | 67.360 / 99.758 / 31.250 / 0.000 | -46 / 124,465 / -63 |
| S | Cold pair | 16.654 | 41.555 / 0.000 / 15.625 / 0.000 | 64 / 1,700,576 / 147 |
| S | Strike sequence | 34.917 | 67.543 / 97.371 / 15.625 / 0.000 | -46 / 124,401 / -63 |
| A | Cold pair | 19.266 | 41.378 / 0.022 / 15.625 / 0.000 | 64 / 1,700,600 / 147 |
| A | Strike sequence | 31.967 | 74.936 / 115.903 / 15.625 / 15.625 | -46 / 124,401 / -63 |

### Renderer

Each image is 384 × 480. Both cameras share the same 3D world.
The grid shows player and second view at rest, after the exchange,
and during a right-hand strike. The other four states have both
frame hashes and measured pixel differences in the console.
For each state the renderer completed twelve draws. Values below
are the medians of the final four viewport CPU and GPU samples in ms.
The GPU counter reports the viewport, including background work and
delayed readback. The first render shows substantial variation, including
the hidden case. Do not infer a saving from either render.

**Direct display.**

| State | Left CPU ms | Left GPU ms | Right CPU ms | Right GPU ms |
|---|---|---|---|---|
| original | 0.215 | 0.130 | 0.084 | 0.128 |
| swap | 0.131 | 0.130 | 0.086 | 0.126 |
| moved | 0.194 | 0.119 | 0.073 | 0.127 |
| hidden | 0.099 | 0.200 | 0.066 | 2.075 |
| shared | 0.156 | 0.509 | 0.070 | 0.585 |
| attack | 0.152 | 0.572 | 0.052 | 0.654 |
| cut | 0.128 | 0.607 | 0.044 | 0.557 |

**Batched display.**

| State | Left CPU ms | Left GPU ms | Right CPU ms | Right GPU ms |
|---|---|---|---|---|
| original | 0.247 | 0.142 | 0.086 | 0.133 |
| swap | 0.190 | 0.139 | 0.147 | 0.133 |
| moved | 0.251 | 0.129 | 0.116 | 0.129 |
| hidden | 0.135 | 0.041 | 0.087 | 0.133 |
| shared | 0.189 | 0.134 | 0.082 | 0.124 |
| attack | 0.207 | 0.162 | 0.067 | 0.159 |
| cut | 0.135 | 0.164 | 0.045 | 0.150 |

Sampled dedicated GPU memory peaked at 374.3 MiB in both isolated
runs. These are small, controlled viewport checks. A world render,
shadows, presentation pacing and real transition budgets need their
own measurements.

## Retained evidence

Use `python -B tools/analyze_resident_display.py --check` from
`TerraForest` to verify the retained results offline. It needs the local
manifests, receipt tree and deduplicated chunks. It launches nothing.
The local game trial, native binding, images and captures remain outside
the commit. The project keeps its original licensing and [existing
character scope](LICENSE_INVENTORY.md#gap-002-verified-character-import-link-2026-12-08).
No models, import settings or external dependencies were added.

**Failures retained.** A first fixture failed to parse before gameplay.
The first dual run completed, but the placement reader counted 63 meshes
as source data. The corrected probe still requires the original 40 and
checks the 23 additional draws independently. The first main-scene
control was sent to the placeholder reader after a successful exit.
The forest reader recovered and verified all 4,650 records from that
receipt. It remains the first control. No valid adverse observation was
discarded.

The following files use
`reports/retained_artifacts/resident-display-<stage>-20261217.archive.json`.
Each stage retains the source used then, including the decision recorded
before that comparison. Consult [retention](DEVELOPMENT_RETENTION.md#resident-presentation-2026-12-17)
before restoring local evidence.

| Stage | Files | SHA-256 |
|---|---|---|
| fixture | 68 | `763de7b078af430775b4e154a2cfd98a044ca684e22571cf2899a66d6de438d1` |
| controls | 69 | `9fb157edaa56939575fad4dc2c59057ef06aac8022c2d76ce54b20fca821c7c4` |
| witness | 70 | `5957ab8a9e01097220aea222ca44a57d0f560a09510bffffe519186e6084e9ee` |
| binding | 70 | `0e30176fde878461b953ca09edf6a784a960d6b6731caa4b89809bd6f908db9b` |
| proof | 78 | `aa03107bca74eb95930c39b8769f6ffd15debdf60039455dd648ff884794119d` |
| scene-control | 72 | `fc6b55d4659d0648092e6ec43deb8407926121cdd74d58f67f8f9d2e083bda3d` |
| owner | 77 | `d1f2d73286969af4682b4ff570d0ab72eccea019d87f26fd2e1fd4617f4d6134` |
| presentation | 88 | `4dfd4be9578e4f4d7fc52f89798eaa968fc3caca16674c23fd87546e9d96a50f` |

The final rendered grid is
`reports/checks/20261217T121238698043Z/views.png`. The control grid is in
`reports/checks/20261217T115626067260Z/views.png`. Read the manifests for
the ordered list of receipts and console hashes.

### Local reproduction

Use the [retained M setup](RUNTIME_M2_RIG_COSTS.md#reproduce) and the
existing original simulation build. The current diagnostic launcher
requires the same Steam build, native libraries and Quiet Mode. Use the
protected runner with these scopes from `TerraForest` to repeat the final
checks. Each scope is separate and uses temporary state.

```text
python -B tools/run_resident_world_step.py display-handoff
python -B tools/run_resident_world_step.py display-limits
python -B tools/run_resident_world_step.py display-cameras
python -B tools/run_resident_world_step.py display-world
```

The camera scope uses the protected Godot runner with
`--isolated-render`. Stop that check if private rendering fails.
The other scopes run headless. Never interpret these commands as route
qualification. The existing debug M switches are
`--tf-world-residents --tf-collision-readiness --tf-resident-recovery --tf-resident-authority --tf-first-use --tf-resident-model`.
With those switches `--tf-resident-views` enables the display owner and
`--tf-resident-human` prepares R11 and selects it for the player.
`--tf-resident-immediate` is the synchronous diagnostic control.
Omitting the opt-ins leaves the ordinary game in place.
