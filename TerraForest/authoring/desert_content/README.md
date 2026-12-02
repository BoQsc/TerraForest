# Desert content prototype

This is the desert-first, content-only starting point. The package source stays
under `authoring/`, outside automatic `addons/` discovery. Existing worlds,
textures, generation, sky and ordinary startup remain unchanged. Do not copy it
into the bundled addons or describe it as an accepted biome yet.

The first set contains an original dry shrub, fallen deadwood and a weathered
rock. Offline authoring produces portable `ArrayMesh` resources with one surface
per asset, vertex colors, rough materials and a combined ceiling of 750 triangles.
R3 deadwood and rock have two 512-square mipmapped S3TC albedo resources,
350,364 bytes combined; the shrub remains byte-identical to R2b. Original generated
PNGs and exact prompts/terms are retained in `source_textures/` and
`texture_provenance.json`. There are no custom shaders, animation nodes, runtime
mesh/texture generators or asset scripts. R2 collision uses one inset solid-core box per definition:
a low woody crown for the shrub, the deadwood's surviving floor, and the rock's inner
body. Fine branches and silhouette-corner air are deliberately non-solid. These
are simple gameplay proxies, not exact surface collision; see
[the collider policy](../../docs/DESERT_COLLIDER_POLICY.md).

The package subclasses the existing model provider with no overrides. Native
model ownership handles placed identities, removal and retained save sections.
No biome contribution means no automatic scatter, no modification to an existing
recipe and no claim that a sparse woodland field is a desert climate system.
No crafting recipe or harvest behavior is advertised by these definitions.

R6b replaces the rejected solid limb/root designs with an open split trunk,
dark hollow, torn ends and one snapped branch. It uses 190 triangles (742 for
the pack), one surface and the retained generated texture. Its single inset
collider lies within the surviving floor, leaving the cavity clear. The rock,
shrub and both prepared textures remain byte-identical. Use
`--bake --deadwood-only` for this scoped rebuild; the launcher rejects changes
to other source assets. All 49 lifecycle checks pass; human visual approval and
production-world qualification remain open. No automatic scatter is enabled.

## Prepare and check

From the project directory, using the installed Python and Godot executables:

```text
python tools/check_desert_content.py --bake
python tools/check_desert_content.py
```

The launcher performs ordinary development-storage admission before output and
uses the main checkout/existing native binaries. It reserves 512 KiB reports,
zero scratch and zero saved worlds; logs and receipts retain two ready generations
with verified cold archival of older owned evidence. Failed attempts remain
visible. Generated meshes are versioned original source assets, limited to
256 KiB combined; the two prepared texture resources are limited to 512 KiB
combined. No engine build, export, saved world or screenshot is allocated.

The check exercises canonical manifest activation, prepared native asset loading,
geometry/scale bounds, actor refusal, placement/removal, exact native restoration,
disable/reactivate and missing-pack restoration in a fresh context. This is an
in-memory lifecycle check; it does not replace fresh-process world-save tests,
ordinary scene integration, image review or CPU/GPU/frame qualification.

## Next acceptance steps

Rendered review is now available through
`python tools/review_desert_content.py --preview-only`; omit the flag for paired
native-batch measurements and the same four views. This fixture uses an isolated
non-input desktop, admits 768 KiB preview or 1280 KiB full reports and zero
worlds/scratch, and retains two
ordinary ready receipts plus the explicitly pinned rejected visual comparison.
See [the protocol](../../docs/DESERT_RENDER_REVIEW.md) and
[visual findings](../../issues/desert-content-review/README.md). The initial
R1 silhouettes/materials are rejected. R2 adds crooked growth, rounded wood,
an asymmetric stone and explicit matte earth-color material tint. R3 adds generated wood grain and stone erosion textures with offline UVs;
708 total triangles retain the 750 ceiling. The maintainer provisionally accepts
the R3 rock and asked to retain the shrub; deadwood and world/performance
acceptance remain open. No automatic scatter is enabled.

1. Review the three silhouettes, ground contact, material response and proxy bounds
   in one bounded rendered contact sheet before producing more assets.
2. Measure the actual native model batches at representative counts, owner-boundary
   travel and collision activation. Include cold preparation and switching costs.
3. Qualify an installable pack at its real destination with no path assumptions,
   fresh-process absent/reinstall restoration and original-save preservation.
4. Choose the smallest native desert-placement extension after tracing available
   masks/support and global limits. Keep automatic generation opt-in for new
   worlds; ordinary bundled enablement follows qualification, not folder creation.

See [the milestone](../../docs/DESERT_CONTENT_MILESTONE.md) and
[the wider plan](../../docs/GRIM_VISION_AND_DESERT_PLAN.md). Grim Vision and the
shared surface/atmosphere migration remain later work.
