# Original desert prototype provenance

0.4.0 integration: resources moved from `authoring/desert_content/package/`
to this bundled package. Geometry arrays, materials and prepared texture bytes
are retained; mesh texture references follow the new bundled directory. Editable
geometry and source PNGs remain under `authoring/desert_content/`. No new image,
third-party content or rights exception was introduced. The new native coastal
generator and scene bridge are original 0BSD code.

R6c removes one original end splinter (four triangles); the original CC0
geometry dedication and retained texture provenance below are unchanged.

R6b, 2026-12-02: original offline geometry replaces the rejected limb/root
shape with an explicitly authored open shell, inner wall, torn rims, fracture
slivers and one broken branch. These original geometry changes remain CC0-1.0
under the existing contribution dedication. Deadwood has 190 triangles; package
0.3.3 retains the original model IDs. The generated albedo resources, rock and
shrub are byte-identical. No additional image generation, external reference,
third-party content or runtime authoring path was introduced. Earlier entries
below describe superseded geometry and retained texture provenance.

R4, 2026-12-02: the maintainer rejected the R3 deadwood mesh. Its original
offline recipe now authors a thicker bent limb, blunt broken ends and short
embedded stubs, with corrected end-cap UV winding. These geometry changes remain
original CC0-1.0 assets under the existing contribution dedication. Existing
generated textures, the shrub and the provisionally accepted rock are unchanged.
No new source, image generation, third-party reference or runtime path was added.


R3, 2026-12-02: deadwood and rock now use original generated albedo maps.
The shrub mesh/material remain byte-identical to R2b. See
[exact prompts, source hashes and terms evidence](../../authoring/desert_content/texture_provenance.json).
Generated with the built-in OpenAI image tool, without reference inputs;
the underlying model version was not exposed. The source PNGs and their prepared
`textures/*.res` derivatives are dedicated to CC0-1.0 under the maintainer's
contribution instructions, to the extent of rights held. The cited OpenAI terms
assign output rights to the user/customer; generation alone is not the rights
evidence. This does not assert exclusivity or clear unknown third-party rights.
The images were inspected for unwanted marks/text before intake.
Only offline resizing, mipmapping and desktop S3TC compression are applied.
Native runtime geometry/texture processing and shader extensions are not added.
The descriptions below document the original R1/R2 untextured sources.


R2, 2026-12-02: the same original sources were revised with curved tapered woody
forms, irregular stone rings, smooth wood normals, sRGB vertex-color handling,
explicit matte earth tints and inset solid-core proxy boxes. Package version
0.2.0 retains all three model IDs. No external source/reference, texture, custom
shader or authoring-tool content was introduced. The original R1 source remains
in commit `4a9681a1`; its rejected renders remain pinned in the visual issue.

The `models/*.tres` meshes, their vertex colors/materials, `models.json` and the
non-code descriptive data in `module.json` are original TerraForest assets
authored with Codex on 2026-12-02 and dedicated to CC0-1.0:
https://creativecommons.org/publicdomain/zero/1.0/legalcode

The editable source is `../../authoring/desert_content/build_assets.gd`. Its fixed geometry recipes produce
the dry shrub, deadwood and weathered rock; no external model, image, texture,
reference art, copied geometry, tool-provided template or downloaded material is
used. Source control retains the exact recipe and prepared resources. Bake
receipts record SHA-256 identities. The asset set is an unreviewed geometric
prototype and does not claim photo-scanned or production-approved artwork.

`entry.gd`, the offline authoring code, check and launcher are original 0BSD code.
Godot is the existing external authoring/runtime tool under its retained terms;
its engine code is not copied into these assets. Existing foundation/native
dependencies retain their notices and are not redistributed in this source pack.
