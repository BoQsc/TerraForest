# Desert content prototype

This is the desert-first, content-only starting point. The package source stays
under `authoring/`, outside automatic `addons/` discovery. Existing worlds,
textures, generation, sky and ordinary startup remain unchanged. Do not copy it
into the bundled addons or describe it as an accepted biome yet.

The first set contains an original dry shrub, fallen deadwood and a weathered
rock. Offline authoring produces portable `ArrayMesh` resources with one surface
per asset, vertex colors, rough materials and a combined ceiling of 750 triangles.
There are no textures, custom shaders, animation nodes, runtime mesh generators
or asset scripts. Collision uses one conservative bounding box per definition,
as required by the existing generic model provider. This is a prototype collision
choice to review before natural placement, not detailed branch collision.

The package subclasses the existing model provider with no overrides. Native
model ownership handles placed identities, removal and retained save sections.
No biome contribution means no automatic scatter, no modification to an existing
recipe and no claim that a sparse woodland field is a desert climate system.
No crafting recipe or harvest behavior is advertised by these definitions.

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
256 KiB combined. No engine build, export, saved world or screenshot is allocated.

The check exercises canonical manifest activation, prepared native asset loading,
geometry/scale bounds, actor refusal, placement/removal, exact native restoration,
disable/reactivate and missing-pack restoration in a fresh context. This is an
in-memory lifecycle check; it does not replace fresh-process world-save tests,
ordinary scene integration, image review or CPU/GPU/frame qualification.

## Next acceptance steps

Rendered review is now available through
`python tools/review_desert_content.py --preview-only`; omit the flag for paired
native-batch measurements and the same four views. This fixture uses an isolated
non-input desktop, admits 2 MiB reports and zero worlds/scratch, and retains two
ordinary ready receipts plus the explicitly pinned rejected visual comparison.
See [the protocol](../../docs/DESERT_RENDER_REVIEW.md) and
[visual findings](../../issues/desert-content-review/README.md). The initial
silhouettes/materials are rejected for production quality; human acceptance and
performance acceptance remain open. No automatic scatter is enabled.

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
