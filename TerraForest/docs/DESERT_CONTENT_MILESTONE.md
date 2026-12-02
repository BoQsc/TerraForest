# Desert content first milestone

2026-12-02. User selected the desert pack as the safest first implementation.
This changes execution order in the wider Grim Vision/desert plan: begin with
content on the existing model seam, before surface, sky or environment migration.
The longer S0–S6 acceptance requirements still apply to eventual production use.

## Initial scope

Develop `authoring/desert_content/package` as a deliberately undiscovered source
package using the existing canonical manifest and native model provider. The
initial original assets are a dry shrub, deadwood and weathered rock. Keep
existing assets, texture choices, biome recipes, saved worlds and runtime code
unchanged. No native build or global runtime refactor is needed for this slice.

Geometry is baked offline into portable immutable meshes. The entry only extends
the existing model provider; no package update loop, per-instance nodes or custom
runtime geometry generation. Before shipping, measure the generic model path's
actual aggregate cost; low triangle count alone does not establish performance.
Keep conservative bounds and current native limits until evidence supports change.

## Acceptance and remaining work

| Step | Current status | Evidence required |
| --- | --- | --- |
| D0 Authoring and native lifecycle | Scoped engineering checks passed; 33 assertions | Strict bake and native lifecycle evidence below; this does not accept visuals or frame performance |
| D1 Visual review | Original-scale images inspected; prototype quality rejected for production; human review pending | Natural silhouettes/material character and collision-policy work remain; keep rejected comparisons |
| D2 Active cost | Corrected rendered fixture completed; no-loss comparison inconclusive, full-world acceptance open | Broader/longer paired timing and production-world qualification; retain preparation and collision limits below |
| D3 Installed and world lifecycle | Unimplemented; return after D0/D2 | Prepared package at actual install path; fresh-process missing/reinstall; real owner integration and all authoritative save components preserved |
| D4 Desert habitat integration | Deferred until content/cost qualification | Smallest shared native habitat inputs, deterministic support/scatter, ordinary preview/create/reopen and visual acceptance; no old-world regeneration |
| Grim Vision presentation | Planned later; desert is the selected first task | Resume the shared surface/environment milestone only after a deliberate priority change |

The existing biome provider describes vegetation-field parameters and is not
treated as a complete desert ecosystem. Do not introduce a misleading Desert
world-creation option before actual distribution and production reachability pass.
No ordinary bundled enablement occurs before the relevant qualification.

## D0 verification record

The final combined offline bake and native lifecycle run passes **33 checks with
zero failures**, with clean strict engine diagnostics. The three prepared source
meshes contain **694 triangles and 68,886 bytes**. The receipt pins the actual
script/manifest/asset and existing engine/native binary hashes. No native source,
gameplay scene, installed package, existing texture or saved world was changed.

- Final bake and check: [receipt](../reports/desert_content/1796208855773891600/receipt.json).
- Earlier check-only pass: [receipt](../reports/desert_content/1796208764641714500/receipt.json).
- Retained sandbox certificate-store rejection:
  [receipt](../reports/desert_content/1796208604123162200/receipt.json).
- Retained test failure on a non-indexed mesh's absent index array, followed by
  timeout: [receipt](../reports/desert_content/1796208661701233200/receipt.json).
  The test now accepts the engine's valid non-indexed representation.

The initial launcher also refused its lease because its parent did not yet exist;
it was corrected to create the admitted report parent before acquiring the lease.
No output had been allocated for that failed attempt. Successful runs used normal
Windows certificate-store access rather than suppressing the engine diagnostic.
Visual, real-scene, installed/fresh-process and active performance gates remain
open as listed above. A fresh context in D0 is not a fresh-process save proof.

## D1 rendered disposition

Four original-scale images were inspected and are shown in
[the visual issue](../issues/desert-content-review/README.md). Dry shrub and
deadwood look like angular branch assemblies; the rock reads as a faceted
placeholder. All appear pale under the baseline environment. Source inspection
confirms vertex colors are present and vertex-color albedo is enabled; this does
not establish why the rendered result is pale. No material/engine fix is inferred
or made. The silhouettes/material character are **rejected for production**;
human visual approval remains pending. Box collision needs its own gameplay-policy
review, particularly for empty space between shrub branches.

The ready visual preview is explicitly pinned at
`reports/desert_review/1796209841703838800`; the issue's image manifest records
the hashes. All four corrected-run images have identical hashes to that preview.
Assets remain exactly those from `4a9681a1`. There is no new scatter or auto-loaded
addon, no native build and no changes to normal gameplay or texture choices.

## D2 measurements and limits

Final corrected [receipt](../reports/desert_review/1796210479637729800/receipt.json)
and [raw timing data](../reports/desert_review/1796210479637729800/review.json).
The fixture uses Godot 4.7.2 Steam, Forward+, RTX 4050 Laptop GPU and i5-12450H,
1920 by 1080 at scale 1.0, MSAA enum 1, uncapped/vsync-disabled settings witnessed
in every measured window. No competing engine jobs were detected by two-second
sampled checks; shorter overlaps and unrelated CPU/GPU applications are not ruled
out. Five control repetitions precede five alternating direct/pack pairs per
population, plus a moving-focus stress case. These are warm windows in one
process, not independent cold launches or a long thermal soak.

| Pack population | Frame p50 / p95 / p99 / worst ms | GPU p50 / p95 ms | Draw calls median | Resident render bytes | Collision bodies / deferred |
| --- | --- | --- | --- | --- | --- |
| 0 | 1.099 / 1.410 / 1.762 / 2.457 | 0.710 / 0.719 | 5 | 0 | 0 / 0 |
| 96 | 1.145 / 1.463 / 1.638 / 1.938 | 0.746 / 0.756 | 31 | 4,608 | 96 / 0 |
| 384 | 1.295 / 1.657 / 1.847 / 2.007 | 0.907 / 0.921 | 45 | 18,432 | 192 / 192 |

Each population row pools 600 frames across five pack windows. GPU times are for
the complete synthetic viewport, not isolated asset cost or projected game FPS.
Native render-process medians are 1–2 microseconds; the largest pack-window
sample is 124 microseconds. Render CPU medians are 0.160 / 0.162 / 0.144 ms at
0 / 96 / 384 instances. All dense-fixture render instances were resident, no
render pages were budget-deferred, and authoritative snapshots matched the direct
native control exactly. The 384-instance fixture has 10 resident render batches.
Its 192 deferred collision candidates expose the existing effective 64-shape
limit per collection; do not describe the scene as fully collision-ready or
increase limits to hide that coverage constraint.

All 4,320 frames across the 36 measured windows were below the 16.393 ms
threshold; the overall worst was 3.923 ms. Preparation, settling and teardown are
separate measured phases, so this is not an all-frame gameplay/activation pass.
The corrected moving route caused 72 render-page evictions, 11 additional
collision-body builds and 173 body evictions (162 bodies existed before timed
motion). Timed motion had 1.624 ms worst cadence, 0.322 ms worst native process
sample and 0.239 ms worst upload sample. Final settling left no resident bodies,
render pages, pending render pages or retained retired-render bytes. Abrupt
8 m/frame travel is a stress case, not normal-speed walking/world proof.

Mean paired median pack-minus-direct deltas and descriptive 95% Student-t
intervals from five pairs:

| Population | Cadence delta ms and interval | GPU delta ms and interval |
| --- | --- | --- |
| 0 | +0.0013 [-0.0110, +0.0136] | -0.0012 [-0.0061, +0.0037] |
| 96 | +0.0024 [-0.0058, +0.0106] | +0.0004 [-0.0036, +0.0044] |
| 384 | -0.0038 [-0.0192, +0.0116] | -0.0012 [-0.0091, +0.0067] |

Every interval spans zero: the equivalent-content no-loss comparison remains
**inconclusive**, not proof of exact zero overhead. Control median cadence ranged
1.128–1.334 ms and median GPU 0.739–0.838 ms. More sampling and representative
world work are required for broader acceptance; these numbers do not certify
arbitrary populations, inactive-pack scaling, multiple simultaneous mods or servers.

First resource use took 61.262 ms synchronous preparation and 0.279 ms publication;
settling took 508.873 ms including fixture waits. Warm pack preparation medians
were 37.525 / 35.921 / 28.019 ms at 0 / 96 / 384 instances. At zero content the
paired preparation delta is +6.150 ms [2.508, 9.792], a preparation regression
signal relative to direct native setup that must remain visible. These direct
stage/activate calls do not exercise the production installer's asynchronous
resource preparation. Keep preparation outside active gameplay until that actual
path is measured; do not infer a stall-free live-enable path from steady samples.
Synchronous pack release took at most 0.701 ms in the paired windows, separately
from an eight-draw-frame drain wait.

Sampled process peaks were 1,196.14 MiB private commit, 792.01 MiB working set and
383.76 MiB dedicated GPU allocation, within the existing process budgets. These
include engine/fixture startup and are not incremental asset-memory figures or
driver-instantaneous peaks. Allocation counts, separate worker CPU, oldest queue
age and per-phase memory deltas were not measured. The final report uses 642,670
bytes; no world/scratch/export output was allocated.

The first matrix
[receipt](../reports/desert_review/1796210044810342100/receipt.json) remains a
diagnostic: initially disabled vsync did not remain an effective uncapped witness,
cadence stayed near 60 Hz and the short route did not evict render pages. Do not
use it for no-loss/streaming acceptance. The corrected fixture reasserts timing
settings outside each window, records them and asserts actual evictions. Earlier
contention deferrals and the 4 MiB forecast rejection allocated no new run data;
the corrected forecast was reduced to 2 MiB with unchanged quality/scope.

**Scatter remains disabled.** Next work is the scoped asset revision and collider
policy, followed by matched re-render/cost checks. Installed/fresh-process save
qualification and real terrain/world performance remain required before D3/D4.

## Storage and coordination

Rendered D1/D2 checks use the separate bounded
`tools/review_desert_content.py` launcher and
[measurement protocol](DESERT_RENDER_REVIEW.md). The first preview pins its ready
images for [visual issue tracking](../issues/desert-content-review/README.md).
No source asset, engine code, normal world recipe or auto-loaded addon was changed
for review. Scatter remains disabled.

`tools/check_desert_content.py` declares 512 KiB reports, zero scratch and zero
worlds before allocation. Offline prepared source meshes have a combined 256 KiB
ceiling. Use the existing checkout and native binaries; no export/source copy or
new saved world. Reuse unchanged checked inputs, retain at most two ready report
generations and cold-archive older receipt-owned evidence; failed attempts remain.
No budget increase, native build or conflicting runtime edit is part of D0.

See [source and reproduction](../authoring/desert_content/README.md),
[performance standard](MODDING_PERFORMANCE_STANDARD.md),
[wider plan](GRIM_VISION_AND_DESERT_PLAN.md) and
[foundation status](WORLD_FOUNDATION_STATUS.md).
