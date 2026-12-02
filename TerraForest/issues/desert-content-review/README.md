# Desert content visual and performance review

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
[Images, measurements, failed comparisons and return gates](../../docs/DESERT_COASTAL_GENERATION.md).
Earlier sections below are historical evidence, including disabled-scatter drafts.

## 0.4.1 beach visibility correction

Prior sparse/woodland images are rejected. Generated beach groups now visibly
show wood, rocks and dry shrub together on sand. Physical density normals replace
ecologically masked vegetation normals for this native prop pass. Final review
shows a six-prop group; native/legacy checks, exact live/frozen snapshots and an
11 m grounded crossing pass. CPU frame-tail cost worsened (p95 13.831 to
16.538 ms; worst 27.661 ms); no-loss remains an open regression.
[Current images, measurements and remaining work](../../docs/DESERT_COASTAL_GENERATION.md).

## Native automatic beach placement — implemented

Automatic placement is now part of the desert integration. The final automatic
review produces 44 props, matches live/frozen saved bytes, and passes a grounded
player crossing. Frozen generation measured 116.777 ms; no-loss remains unproven. The bundled 0.4.0
pack contributes a bounded native coastal pass during new-world generation; old
saves retain their exact prior population and optional package records. Previous
notes saying scatter is disabled describe historical prototype runs.
[Current implementation and verification](../../docs/DESERT_COASTAL_GENERATION.md).

## Island-beach manual placement — 2026-12-02

Nine unchanged desert assets now have a reproducible temporary test on Amber
Pines: two slope-aligned deadwood pieces, three rocks and four shrubs. Final
rendered/support/native-core checks and one 11 m grounded player crossing pass.
The save remains read-only and unchanged. Five paired scene windows show no-loss
inconclusive; prop-on worst is 20.619 ms and whole-scene private memory crosses
the provisional warning. Automatic scatter stays disabled. Human appearance,
production installation and broader performance gates remain open.
See [beach images, measurements and reproduction](../../docs/DESERT_BEACH_REVIEW.md).

## R6c end correction

Removed the maintainer-marked projecting right-end splinter; the existing broken
shell edge remains. Deadwood is now 186 triangles (738 total). Collider, texture,
rock and shrub are unchanged; automatic scatter remains disabled.
[49 lifecycle checks pass](../../reports/desert_content/1796219373536891300/receipt.json).
[Fresh rendered preview](../../reports/desert_review/1796219556567985700/deadwood.jpg)
was inspected and the spike is absent. This small geometry deletion received a
preview, not another performance matrix; R6b timing is historical evidence,
not a new R6c measurement. Human acceptance and production gates remain open.

## Current candidate: R6b split hollow deadwood

The maintainer rejected the R4 rounded limb and R5 root/slime shapes. R6b is a
new open split-trunk shell with a dark cavity, curved surviving wall, torn ends
and one broken branch. Rock remains provisionally accepted; shrub and both
textures are byte-identical. Human approval is pending. Simplified long fracture
edges/end grain remain visible. Automatic scatter remains disabled.

![R6b deadwood, 190 triangles](../../reports/desert_review/1796218780126689200/deadwood.jpg)

[Final render receipt](../../reports/desert_review/1796218780126689200/receipt.json)
and [49 passing lifecycle checks](../../reports/desert_content/1796218699900934300/receipt.json).
The single floor-core collider leaves the cavity clear, including rotated rays.
The 742-triangle pack remains under 750. The 4,320-frame fixture's worst was
5.353 ms; paired GPU no-loss is inconclusive, and production-world qualification
remains open. See [the milestone](../../docs/DESERT_CONTENT_MILESTONE.md) for
full measurements, limitations and the separate rotation-parity correction.
R5 render `1796217324051286100` records the rejected root direction; initial
R6 render `1796218253346625400` records the too-flat draft before R6b. Earlier
comparisons below remain historical, including receipt-owned cold archives.

- Status: Improved-partial; R3 rock provisionally accepted; shrub retained; R3 deadwood rejected; replacement/world acceptance open.
- Updated: 2026-12-02. R1 asset revision: `4a9681a1`; current package 0.3.1, deadwood `r4`, retained rock `r3` and shrub `r2b`.
- User review: Rock "maybe alright now" (provisional acceptance); keep this revision.
  Shrub retained at user request. Deadwood approval remains open.
- Symptom: The initial dry shrub, deadwood and rock are visibly schematic and
  pale under the baseline environment; suitability for a natural desert is unproven.

## Deadwood R3 rejection and R4 mesh revision

The maintainer rejected the R3 deadwood shape as "horrible" while saying its
texture may be acceptable. R3 is not an accepted mesh: the flattened silhouette,
pointed ends and thin spikes read as a carved plank. Preserve that comparison.
R4 rebuilds only the deadwood into a thicker bent limb with blunt broken ends
and short embedded stubs. The existing texture, rock, shrub, core collider and
all stable identities are retained. R4 was inspected in all four views; human acceptance remains open. Rounded
volume and short stubs replace the rejected plank/spikes, while simplified stub
junctions and end-grain treatment remain visible. Automatic scatter stays off.

![R4 deadwood mesh](../../reports/desert_review/1796216275079197400/deadwood.jpg)

[Final capture and measurements](../../reports/desert_review/1796216275079197400/receipt.json)
pass 4,320 frames (worst 3.306 ms) with no competing engine observed. All 45
lifecycle checks pass, and the 744-triangle pack remains below its original
ceiling. First-use readiness, dense collision deferrals and no-loss uncertainty
remain explicit in [the R4 milestone](../../docs/DESERT_CONTENT_MILESTONE.md#r4-deadwood-mesh-correction).
The rock, shrub and texture hashes were verified unchanged. R3 images below
remain losslessly cold-archived in their original receipt folder; use the
[archive manifest](../../reports/desert_review/1796215090932693500/retained.archive.json)
to restore the rejected comparison into a new inspection directory.

## R3 textured deadwood and rock

![R3 native overview](../../reports/desert_review/1796215090932693500/contact_sheet.jpg)

[Deadwood close view](../../reports/desert_review/1796215090932693500/deadwood.jpg)
shows generated longitudinal grain and worn ends; [rock close view](../../reports/desert_review/1796215090932693500/weathered_rock.jpg)
shows generated erosion/mineral detail. All four main views were inspected.
Original 512-square albedo resources use offline UVs, S3TC and mipmaps, with no
extra material surfaces or shader passes. Geometry totals 708 triangles, still
under the original ceiling. Shrub bytes and all three solid-core proxies remain
unchanged. Rock feedback is provisional acceptance; deadwood still needs review.
Stylized polygonal outlines, wood joint/cap simplification and UV projection seams
remain visible limitations. Neither the fixture nor the feedback establishes
terrain contact, repetition/LOD quality or production-world acceptance.

45 lifecycle checks and two 4,320-frame matrices passed scoped checks. The worst
timed frame was 5.072 ms. Dense texture-cost estimate +0.0036 ms has an interval
spanning zero, so no-loss remains inconclusive. See [R3 evidence and limits](../../docs/DESERT_CONTENT_MILESTONE.md#r3-rendered-performance).
Automatic scatter and bundled enablement remain disabled. Exact generated prompts,
hashes and rights evidence are in [texture provenance](../../authoring/desert_content/texture_provenance.json).

R2 evidence below is now cold-archived under its existing receipt folder;
[archive manifest](../../reports/desert_review/1796212415006798100/retained.archive.json).
Restore into a new inspection directory to view older R2 images; no evidence was
removed without verified archival. R1 remains pinned and ready.

## R2 rendered review

![R2 native batches at original scale](../../reports/desert_review/1796212415006798100/contact_sheet.jpg)

R2 keeps the original-scale overview camera, ground, sky, fog, lighting and quality.
It replaces the radial twig bundle with crooked branching and a woody crown,
rounds/bends the log and blunts its broken end, and uses an asymmetric stone with
smooth normals and spatially coherent color variation. Matte brown/grey earth
tints and sRGB vertex-color handling address the pale R1 appearance. No textures,
custom shaders, passes, per-instance scripts or runtime geometry were added.

Close views: [shrub](../../reports/desert_review/1796212415006798100/dry_shrub.jpg),
[deadwood](../../reports/desert_review/1796212415006798100/deadwood.jpg),
[stone](../../reports/desert_review/1796212415006798100/weathered_rock.jpg).
All four were inspected. The result is a more coherent stylized candidate, with
sparse branching, plain bark and a polygonal stone outline still visible. User
and actual-world approval remain pending. Close-view aim follows asset height;
the log is now about 0.22 m high rather than R1's 0.32 m, so its close camera aims
about 0.05 m lower. The shared overview is the matched scale comparison.

The final assets total 640 triangles/64,111 bytes, each with one material surface.
[Collider policy](../../docs/DESERT_COLLIDER_POLICY.md) uses one inset solid core
per asset; native ray tests hit cores and miss silhouette-corner air. The 42-check
bake/lifecycle run and 4,320-frame rendered matrix pass their scoped engineering
checks. Median GPU time is 0.759 / 0.927 ms at 96 / 384 instances in this synthetic
fixture. No-loss intervals still span zero; synchronous first-use preparation
takes 78.032 ms and 192 collision candidates remain deferred in the dense case.
See [current results](../../docs/DESERT_CONTENT_MILESTONE.md#r2-rendered-and-performance-checks).
Scatter and bundled enablement remain disabled. R1 comparisons below are preserved.

## R1 images and rejection

![Original-scale native batch overview](../../reports/desert_review/1796209841703838800/contact_sheet.jpg)

Original prototype, rejected for production visual quality: no saved world or
seed; three explicitly placed native instances on a plain matte ground plane.
Godot 4.7.2 Forward+, RTX 4050 Laptop GPU, 1920 by 1080, baseline sky/fog and
shadowed sun. Assets retain their exact committed geometry/materials and scales.

![Dry shrub close view](../../reports/desert_review/1796209841703838800/dry_shrub.jpg)

Dry shrub: 560 triangles, about 0.72 m high. The common-root spokes and straight,
angular branches read as a constructed twig bundle. It lacks natural branch
curvature, irregular density and enough secondary variation for a production shrub.

![Deadwood close view](../../reports/desert_review/1796209841703838800/deadwood.jpg)

Deadwood: 80 triangles, about 0.32 m high and 1.28 m long. The polygonal trunk
and pointed stubs look schematic; there is no bark, weathering or broken-fiber
detail. The bottom alignment is visible against the flat plane, but this does
not verify contact on actual slopes or edited terrain.

![Rock close view](../../reports/desert_review/1796209841703838800/weathered_rock.jpg)

Rock: 54 triangles, about 0.59 m high. The faceted, layered silhouette reads as
a low-detail placeholder. The pale material has little geological variation.
The near view does not establish a useful distant LOD or acceptable repetition.

All four images were inspected. Close-view camera positions differ by asset and
neighboring assets remain in the frame. The overview establishes their relative
scale. Soft/dithered shadows and aliasing are visible; this fixture does not
approve the game's broader shadow policy. Color appearance needs a source-versus-
render check before attributing the pale result to an engine/material defect.
Image sources and SHA-256 values are recorded in [the manifest](images/manifest.json).
The images remain in their bounded, receipt-owned report lifecycle; no evidence
is duplicated into game assets or exports.

## Changes and verification

Review-only code creates synthetic native batches through the existing canonical
provider and an equivalent direct configuration. It renders after the measurement
windows and records actual residency/collision limits. No gameplay, engine,
asset, world recipe or automatic-discovery behavior changes. The accepted preview
receipt is [here](../../reports/desert_review/1796209841703838800/receipt.json).

The first preview produced complete images with zero engine failures, but its
launcher rejected qualification because another Godot job was active at exit.
That [attempt](../../reports/desert_review/1796209489733174100/receipt.json) remains
retained; none of its timings establish performance. The second preview passes
the launch/strict diagnostics/source-identity checks.

The corrected [timing run](../../reports/desert_review/1796210479637729800/receipt.json)
completed 36 windows/4,320 frames with effective uncapped settings witnessed and
no other engine jobs detected at sampled checks. Pack median GPU time was
0.746 ms at 96 instances and 0.907 ms at 384, for this synthetic viewport only.
Paired direct/pack intervals span zero: no-loss acceptance remains inconclusive.
The dense fixture deferred 192 collision candidates and first-use synchronous
preparation took 61.262 ms. The latter bypasses the production asynchronous
installer and must not be presented as a verified live-install cost. Full tables,
phase scope, prior rejected diagnostics and next gates are in
[the milestone](../../docs/DESERT_CONTENT_MILESTONE.md#d2-measurements-and-limits).

## Remaining and resume here

Keep automatic scatter and bundled enablement disabled. First finish equivalent
native-path measurements, then revise only the original source assets necessary
to address the silhouettes/materials, retaining these rejected comparisons.
Re-render and repeat affected measurements after any art change. Do not equate
low triangle count with accepted quality or performance.

Conservative full-bounds box collision on shrub/deadwood can obstruct empty
space. Review whether those decorations need gameplay collision before placement
integration; do not broaden physics work to hide poor proxy design. Installed
pack, fresh-process world-save restoration, natural terrain contact, production
reachability and full-world all-frame performance remain separate gates.

See [milestone](../../docs/DESERT_CONTENT_MILESTONE.md) and
[protocol](../../docs/DESERT_RENDER_REVIEW.md). Reproduce with
`python tools/review_desert_content.py --preview-only`; omit the flag for the
paired measurement matrix. The launcher waits for a quiet engine slot, uses an
owned non-input desktop, admits bounded reports and allocates no saved world.
