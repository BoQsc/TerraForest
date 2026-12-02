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
| D1 Visual review | Unreviewed; return after D0 | Bounded rendered contact sheet; ground contact, silhouettes, matte material response and collision-proxy review; human acceptance stays separate |
| D2 Active cost | Unmeasured; return after D1 scope settles | Matched native batch counts, CPU/GPU/frame/upload/RAM/VRAM, streaming and collision costs, unchanged equivalent-content control |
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

## Storage and coordination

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
