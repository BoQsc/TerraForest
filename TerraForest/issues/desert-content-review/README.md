# Desert content visual and performance review

- Status: Investigating; prototype visual quality rejected for production scatter.
- Updated: 2026-12-02. Asset revision: `4a9681a1`; assets unchanged by this review.
- User review: Awaiting review of the rendered images; engineering inspection is
  not human art approval.
- Symptom: The initial dry shrub, deadwood and rock are visibly schematic and
  pale under the baseline environment; suitability for a natural desert is unproven.

## Images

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
