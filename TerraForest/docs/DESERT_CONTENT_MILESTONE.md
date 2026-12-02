# Desert content first milestone

## 0.4.2 beach coverage correction — 2026-12-02

Automatic placement is enabled for new worlds. The read-only Amber Pines fixture
now has 446 props under the unchanged 512 cap; all 432 straight-shore stations
are within 27 m alongshore of a prop, and the largest prop gap falls from 317 m
to 58.41 m. Four midpoint images were inspected and show repeated beach assets.
Native exact archived exclusions remove false empty-beach blockage without
activating distant scenes. 105 native/legacy assertions, exact live/frozen
snapshots and a grounded 11 m crossing pass. Old saves, meshes, texture choices
and collider policy are unchanged. Latest grouped frame p95 is 11.072 ms empty /
9.257 ms props; this does not prove no loss or close the earlier tail regression.
Human acceptance, full new-world/fresh-process restore, other coast recipes,
whole-world performance and standalone archive relocation remain open; resume
at the next world-generation qualification window with matched repeated controls.
[Images, measurements, failed comparisons and return gates](DESERT_COASTAL_GENERATION.md).
Earlier sections below are historical evidence, including disabled-scatter drafts.

## 0.4.1 beach visibility correction

Prior sparse/woodland images are rejected. Generated beach groups now visibly
show wood, rocks and dry shrub together on sand. Physical density normals replace
ecologically masked vegetation normals for this native prop pass. Final review
shows a six-prop group; native/legacy checks, exact live/frozen snapshots and an
11 m grounded crossing pass. CPU frame-tail cost worsened (p95 13.831 to
16.538 ms; worst 27.661 ms); no-loss remains an open regression.
[Current images, measurements and remaining work](DESERT_COASTAL_GENERATION.md).

## Native automatic beach placement — implemented

Automatic placement is now part of the desert integration. The final automatic
review produces 44 props, matches live/frozen saved bytes, and passes a grounded
player crossing. Frozen generation measured 116.777 ms; no-loss remains unproven. The bundled 0.4.0
pack contributes a bounded native coastal pass during new-world generation; old
saves retain their exact prior population and optional package records. Previous
notes saying scatter is disabled describe historical prototype runs.
[Current implementation and verification](DESERT_COASTAL_GENERATION.md).

## Island-beach manual placement — 2026-12-02

Nine unchanged desert assets now have a reproducible temporary test on Amber
Pines: two slope-aligned deadwood pieces, three rocks and four shrubs. Final
rendered/support/native-core checks and one 11 m grounded player crossing pass.
The save remains read-only and unchanged. Five paired scene windows show no-loss
inconclusive; prop-on worst is 20.619 ms and whole-scene private memory crosses
the provisional warning. Automatic scatter stays disabled. Human appearance,
production installation and broader performance gates remain open.
See [beach images, measurements and reproduction](DESERT_BEACH_REVIEW.md).

## R6c end correction

Removed the maintainer-marked projecting right-end splinter; the existing broken
shell edge remains. Deadwood is now 186 triangles (738 total). Collider, texture,
rock and shrub are unchanged; automatic scatter remains disabled.
[49 lifecycle checks pass](../reports/desert_content/1796219373536891300/receipt.json).
[Fresh rendered preview](../reports/desert_review/1796219556567985700/deadwood.jpg)
was inspected and the spike is absent. This small geometry deletion received a
preview, not another performance matrix; R6b timing is historical evidence,
not a new R6c measurement. Human acceptance and production gates remain open.

2026-12-02. User selected the desert pack as the safest first implementation.
This changes execution order in the wider Grim Vision/desert plan: begin with
content on the existing model seam, before surface, sky or environment migration.
The longer S0–S6 acceptance requirements still apply to eventual production use.

## R6 split hollow trunk replacement

The maintainer rejected the bulky/root directions and selected a completely
new split-trunk design. Package 0.3.3 replaces deadwood with an explicitly
modelled open shell: missing upper/front wall, darker interior, visible wall
thickness, jagged longitudinal breaks, torn ends, two attached fracture slivers
and one substantial snapped branch. The main body is not a swept solid tube.
It remains 190 triangles (742 for the pack), one surface and the same prepared
albedo texture. The provisionally accepted rock and retained shrub are unchanged.

The single collider is an inset strip of surviving floor, below the opening;
there is no filled box across the cavity. See the updated collider policy.
[Lifecycle receipt](../reports/desert_content/1796218699900934300/receipt.json)
passes 49 checks, including independent native rotation parity, floor-core hits,
a ray through the rotated open cavity, exact saved bytes and absent/reinstall.
The earlier root experiment exposed a pre-existing script/native matrix-indexing
mismatch, fixed separately in `d2e2123f`. GDScript Basis indexing uses columns,
whereas the native row records require the transposed index access; see the
[Godot Basis contract](https://docs.godotengine.org/en/4.5/classes/class_basis.html#class-basis-operator-idx-int).
Only new placement packing changed. Restore logic, schemas and existing stored
poses were not rewritten. Two failed root-collider diagnostics remain retained.

The interrupted R5b run was stopped before replacing its source, so it cannot
write over R6. R5/root imagery is rejected, not a production candidate. R6b has been rendered and inspected; human visual approval remains open. Automatic scatter,
bundled discovery and original texture/save options remain unchanged.

Final R6b [render receipt](../reports/desert_review/1796218780126689200/receipt.json)
is Ready, with no competing engines observed. All four views were inspected.
The initial R6 draft (render `1796218253346625400`) was too board-like; R6b
retains more curved front wall and smooth shell normals. Long simplified fracture
edges, end grain and branch elbow remain visible. Deadwood's close camera is
raised from 0.65 to 0.95 m offset to show the cavity; overview, lighting and
measurement camera are unchanged. Earlier R4/R5 shapes remain rejected and
retained in receipt-owned storage, including cold archives where rotated.

### R6b rendered performance check

The equal-content direct/pack fixture measured 4,320 frames, all below 16.393 ms;
worst was 5.353 ms. At 96/384 instances, pack cadence p50/p95/p99/worst was
1.166/1.526/1.755/2.121 and 1.420/1.793/2.102/2.215 ms. GPU medians were
0.779/1.010 ms with 31/45 draws. Paired GPU differences were +0.000400 ms
(95% interval -0.009322 to +0.010121) and +0.005500 ms
(-0.023725 to +0.034725). No-loss remains inconclusive; this is neither a
matched old/new geometry comparison nor whole-world performance qualification.
First synchronous preparation was 60.096 ms outside the timed gameplay windows;
production asynchronous installation remains unqualified. Dense collision still
has 192 bodies/192 deferred candidates. Whole-fixture peaks were 1195.10 MiB
private, 790.59 MiB working set and 383.76 MiB dedicated GPU, not incremental
asset costs. Driver thermal/power conditions and OS load were not controlled.

The existing approved +4 MiB report/+2 MiB archive allowance was reused through
process-local admission only; shared limits were not increased. No saves, new
worlds, exports or native builds were created. Documentation updates after the
checks do not alter measured code/assets. Player traversal, terrain contact,
repetition/LOD, installation and whole-world performance remain gates before
any automatic scatter; human acceptance is still required.

## R4 deadwood mesh correction

The maintainer rejected the R3 deadwood mesh while retaining its texture for now.
Package 0.3.1 rebuilds only deadwood: a substantial bent limb with 10-sided trunk
rings, varying thickness, blunt irregular ends and two short embedded broken
stubs. The old thin spikes and flattened/tapered plank outline are removed.
End-cap UV winding is corrected. The shrub, provisionally accepted rock and both
prepared textures remain byte-identical to R3. The single inset core and stable
model identities remain unchanged. No runtime, scatter, save or original texture
option changes are introduced.

Deadwood is 192 triangles (previously 156); the pack totals 744, below the existing
750 ceiling, with one surface/material per asset. Source meshes total 84,646
bytes. `tools/check_desert_content.py --bake --deadwood-only` rebuilds just this
mesh and explicitly rejects changes to any other authoring/package input.
The final [lifecycle receipt](../reports/desert_content/1796216092421790400/receipt.json)
passes all 45 checks. An earlier otherwise-passing run was rejected because a
shared native DLL changed during qualification; that failed receipt remains.
The stable repeat and final UV correction checks pass with exact retained-asset
hashes. The new shape remains a human-review candidate, not an accepted asset.

Final [render/measurement receipt](../reports/desert_review/1796216275079197400/receipt.json)
is Ready, with no competing engines observed at sampled checks. All four views
were inspected. The new shape reads as a rounded bent limb rather than the
rejected plank/spike form. Simplified stub junctions and end-grain treatment remain
visible; this is a scoped engineering inspection, not human visual acceptance.
The overview camera/lighting/scale is unchanged; the close camera follows the new
0.42 m height (previously 0.23 m), so only the overview is a matched camera view.

The 4,320-frame equal-content direct/pack matrix stays below 16.393 ms; worst
frame is 3.306 ms. Pack cadence p50/p95/p99/worst is 1.166/1.503/1.705/2.054 ms
at 96 instances and 1.394/1.834/2.100/2.933 ms at 384. GPU medians are
0.776 and 0.980 ms, with 31 and 45 draws. Paired GPU differences are +0.0014 ms
(95% interval -0.0097 to +0.0125) and -0.0018 ms (-0.0137 to +0.0101): no-loss
remains inconclusive. This does not isolate old-versus-new mesh costs. First
synchronous preparation is 71.473 ms outside the steady window; production async
installation remains unqualified. The dense case retains 192 bodies/192 deferred
candidates. Moving native process worst is 0.666 ms. Whole-process peaks are
1187.48 MiB private, 787.23 MiB resident and 392.20 MiB dedicated GPU.

R4 used the existing maintainer-approved task allowances (+4 MiB reports and
+2 MiB archive) without an additional increase. Earlier R3 comparisons are now
cold-retained under their receipt/archive manifests; both R4 captures remain
ready under the existing two-generation lifecycle. No saves were touched.

The first R4 render passed
4,320 frames (worst 4.442 ms) and exposed the end-cap UV issue corrected before
the final capture. Existing R3 texture-cost results do not prove zero added
geometry cost. Terrain-contact, player traversal, repetition/LOD and whole-world
performance gates remain open before any automatic scatter.

## R3 deadwood and rock detail

The maintainer retained the shrub and requested further deadwood/stone detail.
Package 0.3.0 adds two original generated albedo maps, offline UVs, worn wood
ends, a rounder trunk and more irregular stone silhouette definition. The shrub
is byte-identical to R2b (SHA-256
`a1cc9be3f049534b2f2eb9a8b55b742e1115bec762e4382ef2cbbbbeb93a1bda`).
The same solid-core colliders and three stable model IDs remain. Automatic
scatter, bundled discovery and changes to existing saves/texture options remain off.

The 708 source triangles remain under the original 750 ceiling. Each model has
one surface/material; two 512-square RGB albedo maps have mipmaps and are prepared
as desktop S3TC resources (350,364 bytes combined). No runtime image/mesh generation,
custom shader, triplanar sampling, alpha pass or per-instance script is introduced.
The original generated PNGs, exact prompts, terms evidence and CC0 dedication
are retained in `authoring/desert_content/texture_provenance.json`.
This desktop texture format needs target-specific qualification before other
platforms; neither automatic distribution nor mobile support is claimed.

[Bake/lifecycle evidence](../reports/desert_content/1796215013981175200/receipt.json)
passes 45 checks, including stable snapshots, native core rays, unchanged shrub
material, bounded prepared textures and offline UVs. The first R3 attempt hit a
GDScript typed-array argument error; its strict launcher rejected it and retains
that failed receipt. The corrected bake reproduces the exact R2b shrub.
The full R3 [render/paired receipt](../reports/desert_review/1796215090932693500/receipt.json)
and separate [texture-cost receipt](../reports/desert_review/1796215216245227700/receipt.json)
are Ready, with no competing engines observed at sampled checks. All four main
views were inspected. The maintainer says the rock is "maybe alright now":
provisional visual acceptance, keeping this revision. The shrub is retained at
user request; deadwood approval and real-world acceptance remain open. The wood
has readable longitudinal grain and worn ends, and the stone has mineral/erosion
detail. Low-poly outlines, wood joint/cap simplification and UV projection seams
remain close-view limitations; no photorealistic or production approval is claimed.

### R3 rendered performance

Both runs use the existing 1920x1080 Forward+ fixture on RTX 4050 Laptop GPU,
Godot 4.7.2, with uncapped/vsync-off witnesses. The ordinary equal-content matrix
has 4,320 frames; worst 3.406 ms, none above 16.393 ms.

| Instances | Pack frame p50 / p95 / p99 / worst ms | GPU p50 ms | Draw calls |
| --- | --- | --- | --- |
| 0 | 1.122 / 1.581 / 2.006 / 2.452 | 0.716 | 5 |
| 96 | 1.166 / 1.901 / 2.243 / 2.963 | 0.769 | 31 |
| 384 | 1.375 / 1.844 / 2.019 / 2.914 | 0.960 | 45 |

Equal-content paired GPU and cadence intervals span zero at all populations:
no-loss remains **inconclusive**. First synchronous pack preparation is 49.451 ms,
measured separately from steady frames; the asynchronous production install path
remains unqualified. The dense case still has 192 bodies/192 deferred candidates,
384 render instances and no render budget deferral. Native moving-focus process
worst is 0.314 ms. Process peaks are about 1190.4 MiB private, 790.1 MiB resident
and 392.2 MiB dedicated GPU; these include the engine and are not asset-only costs.

### R3 texture-cost diagnostic

A second 4,320-frame matrix compares the same R3 geometry with untextured direct
materials against textured package materials. This estimates texture cost plus
package overhead and deliberately differs in appearance. GPU paired median delta
at 96 instances is +0.0022 ms (95% interval -0.0050 to +0.0094); at 384 it is
+0.0036 ms (-0.0068 to +0.0140). Both are **inconclusive**, not proof that textures
are free. All frames remain under 16.393 ms; worst is 5.072 ms. This does not
isolate R2-to-R3 geometry cost, certify larger/screen-filling populations or
qualify the complete game. Those gates remain before any automatic scatter.

Earlier R2 images/measurements remain losslessly cold-archived with their receipts
and `retained.archive.json` manifests. The two R3 runs remain ready, and the pinned
R1 visual comparison remains untouched. Post-run changes to prose/provenance only
do not change measured asset/native identities.

Ordinary storage admission and then archive admission refused. The maintainer
approved process-local +4 MiB reports and +2 MiB archive for this R3 check only;
shared default limits are unchanged and no saves were retired.

## R2 authoring and collider revision

Package 0.2.0 retains the three stable model IDs and remains outside automatic
discovery. Original R2 sources replace radial straight stems with uneven curved
growth, smooth wood normals, a blunt broken log and an asymmetric stone with
smooth normals and spatially coherent mineral/ground tint. Explicit matte earth
albedo and sRGB vertex-color handling replace the pale R1 presentation without
changing the environment, adding textures, shader passes or runtime mesh work.

The final R2 bake has **640 triangles / 64,111 bytes**, versus R1's 694 / 68,886.
Each mesh still has one surface. [The collider policy](DESERT_COLLIDER_POLICY.md)
uses one inset woody/stone core rather than the full silhouette bounds; fine
branches and peripheral air stay non-solid. Existing physics budgets are retained.
The final [bake/lifecycle receipt](../reports/desert_content/1796211856093487800/receipt.json)
passes **42 checks**, including real native ray hits on cores, misses in empty
silhouette corners, actor refusal, removal, exact snapshots and absent/reinstall
restoration. This does not certify player stepping/climbing or terrain contact.

An initial constructor parse failure, a Windows separator bug in the bake
launcher's generated-output recognition, and a concurrent shared-source identity
change are retained in cold diagnostic receipts. The launcher now normalizes
generated asset paths with `Path.as_posix()`; source/engine/native changes still
reject qualification. A subsequent first R2 render prompted one further authoring
refinement to stone normals and the log end before final timing. No native build,
shared provider change, budget increase, save edit or automatic scatter was made.

### R2 rendered and performance checks

All four final R2 images were inspected: the crooked woody forms and subdued
earth colors improve on R1's radial/pale placeholders; smooth stone normals
remove the strong triangular lighting bands. They remain stylized, with sparse
branch detail, a plain wood surface and a visibly polygonal stone outline.
Human art acceptance and actual-world visual acceptance remain open. The
[visual issue](../issues/desert-content-review/README.md) keeps both revisions.

Final [receipt](../reports/desert_review/1796212415006798100/receipt.json) and
[raw measurements](../reports/desert_review/1796212415006798100/review.json)
complete the same 36 windows/4,320-frame protocol. Godot 4.7.2 Forward+, RTX 4050
Laptop GPU/i5-12450H, 1920 by 1080, render scale 1.0, MSAA enum 1, uncapped and
vsync off were recorded; no other engine jobs were detected at sampled checks.

| R2 instances | Frame p50 / p95 / p99 / worst ms | GPU p50 / p95 ms | Draw calls median | Bodies / deferred |
| --- | --- | --- | --- | --- |
| 0 | 1.098 / 1.407 / 1.570 / 1.863 | 0.712 / 0.722 | 5 | 0 / 0 |
| 96 | 1.146 / 1.495 / 1.672 / 1.962 | 0.759 / 0.767 | 31 | 96 / 0 |
| 384 | 1.326 / 1.708 / 1.888 / 2.187 | 0.927 / 0.940 | 45 | 192 / 192 |

Each population row pools 600 pack frames from five windows. All 4,320 timed
frames stayed below 16.393 ms; the overall worst was 7.121 ms. These are isolated
fixture results, excluding preparation/settling/release and the game's terrain,
actors, buildings and other rendering. All 384 render instances were resident
with 18,432 transform bytes, 10 batches and no render budget deferral. Native
render-process medians were 2 microseconds; the largest dense pack-window sample
was 22 microseconds. The dense scene still lacks half its collision bodies:
solid-core proxies improve spatial policy without eliminating the quota gate.

Mean paired median pack-minus-direct GPU deltas were -0.0002 / -0.0003 / +0.0034 ms
at 0 / 96 / 384 instances, with 95% intervals [-0.0030,+0.0026],
[-0.0054,+0.0048], [-0.0080,+0.0148]. Cadence intervals also span zero.
**No-loss acceptance remains inconclusive.** The earlier R1 GPU medians were
0.746 / 0.907 ms at 96 / 384; R2's separate-run 0.759 / 0.927 values do not prove
either a speedup or a matched art-cost regression. A paired R1/R2 art comparison
and representative world checks remain required before promotion.

First synchronous resource use took 78.032 ms preparation and 0.395 ms publication;
settling took 490.497 ms including fixture waits. Warm pack preparation medians
were 29.158 / 27.020 / 27.114 ms, maximum 47.159 ms. These direct stage/activate
calls bypass the production asynchronous installer: preparation must remain
outside gameplay until that actual path is measured. Synchronous release was
at most 0.651 ms. The timed motion exercised 72 page evictions, 12 additional
body builds and 172 body evictions; final settling left no resident bodies/pages,
pending render pages or retained retired-render bytes. Motion's worst cadence
was 1.644 ms, worst native process 0.353 ms and worst upload 0.203 ms.

Sampled process peaks were 1,193.05 MiB private commit, 792.18 MiB working set and
392.20 MiB dedicated GPU allocation, within the existing process budgets. These
are complete engine/fixture peaks, not incremental asset memory or instantaneous
driver peaks. The final report occupies 634,651 bytes. Global budgets, image
quality, resolution and the full measurement scope were preserved. Older owned
diagnostics were verified/cold-retained; the R1 visual pin stays ready.

The first R2 timing launch was refused by the evidence-writer lease
([receipt](../reports/desert_review/1796211997119022000/receipt.json)); one quiet-slot
wait expired without starting an engine. The launcher now waits boundedly for
the existing writer lease and rechecks quietness/source identity before launch.
No other chat was messaged or interrupted. **Automatic scatter remains disabled.**

Shared tracking: the new R3 paragraphs are staged independently against HEAD,
preserving unrelated working edits in the shared status/index/retention files.
Earlier R2 shared tracking edits remain mixed with other chats' working changes;
keep those edits intact. The linked dedicated milestone contains the full evidence.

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
| D0 Authoring and native lifecycle | R2 passes 42 checks, including native core/air-gap rays | Installed/fresh-process world checks remain separate |
| D1 Visual review | R1 rejected; final R2 inspected as an improved stylized candidate; human acceptance pending | User/world review, material-detail limits and actual terrain contact remain |
| D2 Active cost | R2 repeats 36 windows/4,320 frames; no-loss comparison inconclusive | Paired art-revision costs, actual asynchronous preparation and production-world qualification |
| D3 Installed and world lifecycle | Unimplemented; return after D0/D2 | Prepared package at actual install path; fresh-process missing/reinstall; real owner integration and all authoritative save components preserved |
| D4 Desert habitat integration | Deferred until content/cost qualification | Smallest shared native habitat inputs, deterministic support/scatter, ordinary preview/create/reopen and visual acceptance; no old-world regeneration |
| Grim Vision presentation | Planned later; desert is the selected first task | Resume the shared surface/environment milestone only after a deliberate priority change |

The existing biome provider describes vegetation-field parameters and is not
treated as a complete desert ecosystem. Do not introduce a misleading Desert
world-creation option before actual distribution and production reachability pass.
No ordinary bundled enablement occurs before the relevant qualification.

## D0 verification record

Historical R1 baseline; current R2 evidence is recorded above.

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

Historical R1 rejection; current R2 review is recorded above.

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
and [cold-retained raw timing data](../reports/desert_review/1796210479637729800/retained.archive.json).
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
