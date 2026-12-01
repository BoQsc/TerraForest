# Walking performance lab — updated 2026-12-01

Status: **scoped native optimizations tested; overall qualification still fails**. User requested systemic resolution of every
walking drop below 60 FPS, with 61 FPS and headroom. The human-approved vegetation
snapshot is `dd5accbb`; this investigation does not reduce nearby detail, lighting,
population, physics, streaming or view distance. The user authorized committing
and pushing the historical 2026-11-28 checkpoint; normal-desktop and human
performance validation remain open.

## Latest saved-world investigation — 2026-12-01

Status: **61 FPS in all player cases remains open**. Source gameplay loads the
latest `Island_1703_b743c970` save read-only. Its root SHA-256 is
`33c7f6d0a459880433c0336206fb439fcd7e8b82fe5e6b120e747a3891e4cbc4`.
Root hashes were unchanged after walking, shoreline explosions, bucket transfers
and pickaxe mining. These checks do not claim a hash audit of every save sidecar.
RTX 4050 Laptop GPU, Godot 4.7.2 Steam, Forward+, 1920×1080 at scale 1.0;
normal gameplay content, simulation and rendering settings remain enabled.

| Baseline route | Frames | p99 / maximum ms | Frames above 16.667 ms |
| --- | ---: | ---: | ---: |
| Outdoor, isolated desktop, diagnostic | 4,452 | 12.106 / 43.366 | 3 |
| Saved position, normal desktop, diagnostic | 3,590 | 16.369 / 27.325 | 31 |

Evidence: [outdoor](../../reports/checks/20261201T063609330034Z/run.json),
[saved position](../../reports/checks/20261201T064753958891Z/run.json).
The legacy heavier route recorded populated-area walking p99 27.400/22.130 ms
and trader p99 24.737/21.685 ms across two laps each. Its
[full route failed](../../reports/checks/20261201T064121719152Z/run.json)
because this island has no legacy `coal_mine`; cave and later action coverage
were not reached. It is not a successful qualification run.

The separate [interaction run](../../reports/checks/20261201T065122129710Z/run.json)
completed shoreline blasts, four bucket transfers and mining, but failed the
lake waterline's unchanged 2 cm contact assertion. Outside explicitly marked
diagnostic intervals, mining/lake-blast/sea-blast p99 were 25.093/25.835/26.261 ms
and maxima 54.245/47.597/64.888 ms. These are diagnostic samples, not capacity
qualification: image/probe overhead and the older recorder's phase alignment
prevent causal attribution from those phase fields. Full raw intervals, including
capture stalls, remain retained. Do not label its 1.2-second capture intervals as
proved gameplay stalls or hide the failing waterline check.

The frozen post-walk render-scale control repeated ABBA/BAAB at an unchanged
2,468 draws and 2,495,806 primitives. Full-scale median GPU time was
6.638–6.723 ms versus 4.695–4.716 ms at half scale. This diagnoses baseline
pixel cost; **no resolution reduction was promoted**. Draw/process/streaming
tails still require attribution; delayed GPU samples do not identify the cause
of a same-numbered CPU frame. The 43.366 ms outdoor interval was chiefly before
process callbacks, without a new draw-pipeline compilation. Its cause is open.

The native terrain change batches visible-cut triangle/readiness accounting and
returns only entries that need activation. Scene mutation stays on the main
thread. It preserves empty-tile readiness, valid/freed bodies, ordinary bricks,
triangle pages, coarse owners, replacements and removals, and rejects malformed
publication inputs before mutating visibility. Per-owner temporary dictionary
keys/default containers are avoided. Equivalence and measured cost, not a
language migration alone, determine whether this change is useful.

Both native configurations build. The final
[planner regression](../../reports/checks/20261201T090856233010Z/run.json)
passes **643 assertions**. Forty alternating native/script comparisons over the
same 1,028 owners measure median **1.027 → 0.493 ms (52% less)**, excluding scene
setters, physics and drawing. The first native draft saved only 9%; reusing keys
and eliminating empty default-container allocations produced the final saving.

The first integrated attempt
([receipt](../../reports/checks/20261201T091033051504Z/run.json)) is **invalid**:
parallel construction work refreshed the palette before its controls existed.
The owning chat corrected initialization ordering. The subsequent
[clean diagnostic replay](../../reports/checks/20261201T091854777886Z/run.json)
walked 160.497 m over 3,061 frames, with unchanged source identity during capture,
p99 **21.948 ms**, maximum **31.631 ms**, and **139 critical frames**. This fails
the target and does **not** demonstrate a whole-frame improvement. Other source
changes landed between the historical baseline and this replay, so that difference
cannot isolate the terrain change. Within the final run, p99 spans were 7.658 ms
before process, 6.828 ms for process callbacks and 10.963 ms for drawing; delayed
GPU p99 was 8.467 ms. These overlapping/lagging spans are not additive or causal
proof. The worst frame includes collider attachment and zombie work; remaining
publication/physics/render tails need separate controlled attribution.

The [lightweight capacity repeat](../../reports/checks/20261201T092333297269Z/run.json)
is valid and fails qualification: **3,337 frames**, median **8.409 ms**, p95
**14.381 ms**, p99 **19.936 ms**, maximum **35.831 ms**, **86 critical frames**.
No diagnostic counters or render-scale experiment ran in that measured loop.
Thus removing diagnostic overhead does not close the target. Neither this run
nor the diagnostic replay is evidence that 61-cap display pacing passes.

The final [interaction repeat without screenshots](../../reports/checks/20261201T092636915423Z/run.json)
has **78 passing assertions and the same one failing lake-waterline assertion**.
Blasts, bucket transfers, mining publication, water conservation and unchanged
source-save root checks complete. Outside marked diagnostics, mining/lake-blast/
sea-blast p99 remain **29.337/25.274/46.535 ms**, with maxima
**53.985/38.357/76.543 ms**. Removing screenshot capture eliminates the known
capture stalls but does not produce a gameplay-performance pass. This remains
diagnostic evidence with first-publication probes and older phase alignment.

Final verification also passes [all 1,778 managed scripts](../../reports/project_script_compilation/d7b24324148c8a4f5fe49c4b1ea000cdfff0f1a9107f086ff07a67548196daed/run.json)
and 39 Python launcher/storage/frame-gate tests (one platform-specific skip).
Both terrain DLLs match current source signatures; automatic API extraction is
Ready at identity `7b747b0abb4b288a8a0d1cce668f9f2bdacd990babfb06077b54f21119760594`.
Rendered runs peak around 4.3–4.4 GiB private RAM, above the 4 GiB warning level;
this optimization does not establish a memory-budget improvement.

Reproduce the saved-position diagnostic with
`python tools/run_walking_lab.py --source Island_1703_b743c970 --start saved --seconds 30 --diagnostic --visible-render`.
Omit `--diagnostic` for the lightweight capacity gate; use `--pacing cap61` for
the separate pacing experiment. `--start trader` selects the saved trader's
approach; the default outdoor route remains available. Draft untracked runtime
sources are included in source consistency checks. Each capture reserves 2 MiB,
creates no world/export and retains two ordinary ready captures, archiving older
receipt-owned evidence. The approved bounded storage exception is recorded in
[development retention](../../docs/DEVELOPMENT_RETENTION.md).

Remaining closure requires repeatable full-resolution routes below the unchanged
61 FPS/headroom limits, first-arrival and sustained edit/combat/vehicle coverage,
valid cave/interior fixtures, corrected lake contact, clean exits and normal
display/human traversal verification. Investigate remaining tails from matched
raw frame boundaries before choosing another change; do not lower content or
relax the acceptance contract to turn these failures into passes.

## Acceptance contract

- Retain every measured walking frame. Any interval above 1000/60 ms is critical;
  a good mean or p99 cannot override a single failure. Loading/setup is separate;
  a death, respawn, menu, missing sample or capture overflow invalidates the route.
- The 61 FPS budget is 16.3934426 ms. Initial **20% headroom** means every frame
  at or below 13.1147541 ms in an uncapped capacity run. This is intentionally
  stricter than the older p99 <=20 ms / maximum <=50 ms performance gate.
- Uncapped, VSync-disabled capacity and 61-cap pacing are different experiments.
  A 60 FPS limiter cannot prove 61 FPS capacity. Engine post-draw cadence does not
  measure physical display presentation; display refresh/VRR must be qualified
  separately on the interactive desktop.
- Production actors, ground contacts and streaming remain active. Only initial
  route setup teleports. Route movement uses held keys and yaw steering with the
  normal player physics controller. The canonical save is read-only and hashed.
- Finite route passes do not establish universal world performance. Qualification
  must cover fields, populated streets, forests, shoreline, interiors, caves,
  streaming boundaries and combat/corpse accumulation, with repeats and human
  traversal. The first fixture is the already-tested Homestead outdoor route.
- Capture source/native/engine/save identity, actual viewport/render scale,
  adapter, presentation mode, cap, route state and exact frame IDs. Check source
  consistency and competing render jobs before/after. This is not proof that all
  unrelated background activity was absent during the run.

## Two recorder modes

`tools/run_walking_lab.py` is the bounded launcher. It uses the source project,
an existing save, the shared isolated-render runner and no export/world clone.

```powershell
python tools/run_walking_lab.py --seconds 30
python tools/run_walking_lab.py --seconds 30 --diagnostic
python tools/run_walking_lab.py --seconds 30 --pacing cap61
python -m unittest discover -s tools -p test_walking_performance.py
```

Qualification uses preallocated packed scalar samples, no frame dictionaries,
images, JSON serialization, trace flushing or GPU queries in the measured loop.
Binary compression and analysis occur after measurement. The recorder's measured
callback overhead is retained, not subtracted from cadence. This does not include
all signal dispatch/observer effects; matched instrumentation comparisons remain
required before a borderline success can be accepted.

Diagnostic mode adds delayed viewport GPU/render CPU counters, draw/primitive and
pipeline counts, terrain queue/stage work, vegetation/residency timings and native
main-thread cycle/CPU counters. Windows thread CPU time is coarse, not a precise
per-frame execution timer. GPU values can lag; do not correlate them to a current
frame as though they have matching IDs. Engine phase spans and subsystem work
overlap, so they must not be added together. Diagnostics cannot qualify capacity.
The heavy historical rolling recorder remains available for follow-up causes;
it is not enabled in the lightweight qualification run.

Both modes retain all frame cadence and positions, an index of every critical
frame, and a small worst-frame convenience table. Raw data is SHA-256 checked on
analysis. The gate's negative controls include a single 50 ms hitch hidden by a
10 ms p99, a 61-only miss, missing frames, NaN, overflow, death and cap changes.

## Diagnosis and optimization policy

First reproduce a failing route and locate the wall-time phase. Then vary one
factor, retain adverse controls and repeat in alternating order. A subsystem
timing correlation is a lead, not a cause. Prove the responsible operation with
matched input/state or a narrow counterfactual. Distinguish actual CPU work,
physics stepping, GPU work, pipeline compilation, streaming/publication and
engine/driver/OS waits. A render-thread wait is not fixed by merely moving more
code into C++.

Use native contiguous records/jobs, bounded publication, batched rendering or
GPU compute when measured total cost improves. Include transfer/readback,
synchronization, memory peaks and worst-case work. A rewrite is justified by
measured structural limits, not by language or API alone. Preserve save
compatibility, contacts, population and visible behavior; compare those alongside
performance before promoting a change.

## Proven first cause: LOD mesh switches synchronously read back GPU buffers

The light baseline walked 174 m with normal actors/streaming at 1920×1080.
Detailed repeats located 15–24 ms in `NativeStaticBatch::update_surface_lod`,
outside its selection/upload/cleanup timers. Ground-cover GDScript was generally
only tens of microseconds. The offending operation is the MultiMesh mesh switch,
not a slow grass-generation loop. Bounds lookup was an initial lead; the isolated
mesh-assignment control below identifies the narrower operation.

Godot's [renderer implementation](https://github.com/godotengine/godot/blob/master/servers/rendering/renderer_rd/storage_rd/mesh_storage.cpp)
contains a mesh-switch path that reconstructs bounds from a GPU buffer when its
local transform cache is absent. That source is architectural context, not a
claim that online master is byte-identical to the installed 4.7.2 Steam engine.
The installed-engine counterfactual establishes the observed mechanism:

- Two non-visible MultiMeshes had identical 215-instance buffers, custom bounds,
  counts and mesh geometry. The same real-world scene continued rendering behind
  the test. Only one variant received a single transform write **before** the
  full buffer upload, creating Godot's local cache without a GPU readback.
- Eight alternating windows of 64 actual mesh switches: uncached median
  **16.921–20.025 ms**; cached median **0.009 ms** in every cached window.
- All four before/after full-buffer equality checks passed. No mesh, instance,
  shader, terrain colour or render-quality change produced that difference.
- Resident cover buffers totalled 3,558,912 bytes at the measured endpoint.
  A CPU copy therefore adds about 3.4 MiB of transform data for that population,
  plus engine metadata (not a universal bound or motion-vector estimate).

The native change in `static_streaming.cpp` creates that CPU cache
before the authoritative upload, only for batches configured with surface LOD.
The full upload overwrites the temporary transform exactly. The instance-count
change path handles cache reallocation too. Existing residency/upload limits
bound the extra copy; ordinary non-LOD props keep their old behavior. Only the
source/debug structures DLL has been rebuilt and tested; release/export coverage
is not claimed. Shared DLLs also contain unrelated native work and are excluded
from this focused source checkpoint. Rebuild the source module with
`python tools/build_native.py --addon structures --target template_debug`.

### Measurement can hide this bug

Godot's [per-instance getters](https://github.com/godotengine/godot/blob/master/servers/rendering/renderer_rd/storage_rd/mesh_storage.cpp)
can create the same local cache. Inspecting transforms before timing can therefore
erase the very stall being investigated. Several existing vegetation witnesses
inspect per-instance transforms, so their timings cannot alone qualify the
previously uninspected ordinary walking path. Full-buffer retrieval used by this
counterfactual returns the data without creating that cache. Correctness capture
and intrusive inspection must run **after** the ordinary performance window.

## Results and limits

All runs below used the same canonical save hash, start, input route, source engine
and full render resolution; saves stayed unchanged. Async simulation is not fully
deterministic, so whole-route comparisons are observational. The isolated
mesh-switch experiment above supplies causal evidence for that operation.
See [compact evidence and identities](walking-lab-evidence.json); raw binaries,
metadata, logs and cold-archive receipts remain under `reports/checks/<run>/`.

| Run | Mode | p99 ms | Maximum ms | Critical frames / total |
| --- | --- | ---: | ---: | ---: |
| `095830327744Z` | Original, lightweight | 39.783 | 44.599 | 964 / 1,487 |
| `100306271619Z` | Cache fix, lightweight | 24.832 | 31.348 | 352 / 2,168 |
| `100601394117Z` | Cache fix, diagnostic repeat | 20.383 | 39.599 | 112 / 3,040 |

All IDs have prefix `20261128T`. **Every row fails the strict target.** The last
row's extra instrumentation and run-to-run variation prevent treating it as an
ordinary capacity result. In its retained worst frames, the most expensive cover
batch was 1.059 ms; the former 15–24 ms mesh-switch signature is absent. The worst
remaining interval has 34.525 ms in the draw boundary with tiny vegetation work;
other frames include long physics callbacks and collision publication. They need
separate controls and normal-desktop verification, not attribution to this fix.

The frozen post-route full/half-resolution control retained identical draw and
primitive counts but had substantial timing drift between windows. It remains a
diagnostic, not evidence for reducing resolution or a precise pixel-cost claim.
No resolution change was promoted. The display reports 60 Hz; these uncapped
engine timings do not establish 61 physically presented images per second.

Validation: seven analyzer tests pass, including single-hitch, missing-frame,
invalid-state, resolution and clock-corruption negative controls. The existing
`vegetation_final_handoffs --smoke` regression (`20261128T100850403453Z`) passes
with exact nearby grass pixels, stable population and repeated-source parity.
That smoke scope covers the grass/proxy handoff, not every vegetation species.
Its engine result passed; automatic post-run archival initially failed at the
archive budget. Evidence stayed intact; recovery is recorded in its receipt.
`static_lod_cache` (`20261128T101641714139Z`) also passes all 15 assertions on the
actual renderer: initial pose/custom-data bytes, repeated near/far mesh switches,
growth, shrinkage, pooled-page reuse and unchanged authoritative snapshots.
Godot generated both new tests' UID sidecars. All six retained frame traces were
reanalyzed, including cold captures, preserving the original invalid-run status
and every critical-frame count. Reanalysis checks the engine receipt too, so a
trace flushed before a cleanup error cannot later become a false valid result.

Rejected runs remain visible: `093954545104Z` failed the new driver's initial
type check. `094224464864Z` completed traversal but failed cleanup because a
physics observer remained connected after freeing the game. Observer teardown is
fixed; its timing data is retained as failed evidence, not clean qualification.

### Remaining requirements

1. Attribute the remaining physics/collision-publication and draw-tail spikes
   with matched controls. Do not infer a driver or Jolt cause from a broad span.
2. Repeat lightweight uncapped and 61-cap pacing on the normal desktop, measuring
   instrumentation influence and recording display/power state. Current isolated
   desktop results cannot close presentation behavior.
3. Extend fixtures beyond this one outdoor route to the matrix above, including
   live combat/corpses, dense streets and streaming boundaries. Zero critical
   frames and the stated headroom are required, not just improved averages.
4. Obtain human playtest approval before closing appearance or normal-play
   performance acceptance. Nearby appearance and brightness remain protected.
   The user explicitly authorized commit/push of this partial checkpoint on
   2026-11-28; that authorization does not claim the remaining FPS target is met.

## Evidence lifecycle

Each invocation admits 2 MiB report growth and zero world/scratch output before
creating its receipt. The packed trace has 24,000-frame capacity and a 1.5 MiB
compressed-file bound. Exceeding either fails the run. Source/native hashes and
the driver copy accompany the receipt; logs and small analysis stay ready.
The shared receipt selector knows the `walking_performance` family. This launcher
archives only that family's older completed captures, retains two ordinary ready
copies and honors `.retain`/`RETAIN_READY`. Reconstruction is verified before
exact owned files retire. No storage budget is raised, save removed or evidence
silently discarded. Archives restore using the repository's existing retention
workflow. A failed budget or maintenance operation remains visible.
The analyzer can also read/hash-check this family's cold files directly without
allocating a restored copy. The small `static_lod_cache` renderer regression
admits 512 KiB for logs/receipt and zero saved-world bytes; it writes no captures.

Original lab code/documentation is AI-assisted repository work under 0BSD,
reusing the existing repository's walking setup and instrumentation interfaces.
No external implementation or asset was imported.
