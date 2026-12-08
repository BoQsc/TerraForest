# Texture provenance note

The four image files in this folder were reused from the user's existing terrain-texture assets available in this workspace:

- `grass_albedo.png`
- `gravel_albedo.png`
- `sand_albedo.jpg`
- `snow_albedo.png`

No new third-party source or license assertion is made by RayCell Terrain v0.1.7. Keep the original source/license metadata that belongs to the user's asset set when these textures are moved into another project.

## Recovered BG5 source lead (2026-12-07)

The maintainer identifies the BG5 ChatGPT conversation [Update Texture Scale](https://chatgpt.com/c/6a969f68-7608-83ed-949d-109d7f925f32) as a candidate source for the image-generated terrain textures. This is a private conversation URL, not a public share link. On 2026-09-01 the conversation records generated replacement textures under the existing filenames and delivery of `terrain_texture_test.zip` and `terrain_texture_quick_test_bundle.zip`. Both archives have since been recovered. They contain the same test images, none of which matches the shipped grass, gravel or snow byte-for-byte or by decoded pixel comparison after the standard resizing methods tested.

The conversation also lists pre-existing files dated 2026-07-19 and mentions a Poly Haven Coast Sand source. The precise upstream asset has not been identified. See [Poly Haven's sand assets](https://polyhaven.com/textures/ground-terrain/sand) for the candidate source family; this link is not a verified match to the runtime sand texture.

Comparison of the earlier listed file sizes with the repository payloads at commit `39ddce323e8af3a5878628079c46dc36eaf32f4b`:

| Original filename | Earlier size (bytes) | Current size (bytes) | Current Git blob SHA-1 |
| --- | ---: | ---: | --- |
| grass_albedo.png | 3639680 | 2341286 | `817b4f23e2006b2715203e2c6d46eb8082895217` |
| gravel_albedo.png | 3601309 | 2391238 | `7f339e6fce04a83aafc93cda3bb5343faaf5cbe9` |
| sand_albedo.jpg | 960614 | 960614 | `18cbe6116b0919c13b4c439864dc2b75f47556ff` |
| snow_albedo.png | 3134985 | 1945816 | `b63a049c17cafe6a22dabf09a4ec5cb9b0393cee` |

The differing sizes exclude byte-identical matches to the earlier listed grass, gravel and snow files; the equal sand size alone does not establish identity. The current payloads use the corresponding `.trtex` filenames. Git blob IDs identify the repository payloads, not the original generated files.

## Runtime sand verified (2026-12-08)

`sand_albedo.trtex` at commit `41633835ee7ab9d09731f910a8c8bf9c436d6c92` is byte-for-byte identical to the official 1K diffuse JPEG from Poly Haven’s [Coast Sand 01](https://polyhaven.com/a/coast_sand_01) by Rob Tuytel (CC0-1.0): [original JPEG](https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/coast_sand_01/coast_sand_01_diff_1k.jpg). Both have SHA-256 `58af2e40100f7f405703a86d593af64379f822c4786850def23ecfc921450d54`. The earlier sand uncertainty above is resolved for this payload only.

The recovered September 20 `material_layers(1).zip` contains the official Poly Haven 1K PNG for sand, not the JPEG shipped here. Its grass, gravel and snow files do not match the shipped payloads byte-for-byte or by decoded pixel comparison, including the standard resizing methods tested. The archive alone does not establish their runtime derivation or license.

## Exact ChatGPT source for grass, gravel and snow (verified 2026-12-08)

The July 15, 2026 ChatGPT conversation [Texture creation request](https://chatgpt.com/c/6a57c55a-c96c-83eb-86aa-65d47cb690fe?messageId=ae915262-7c91-43e7-802c-c20a21d6bdf8) delivered three 1024×1024 seamless albedos after a ChatGPT-assisted texture creation and edge-blending workflow. This is a private conversation URL, not a public share link. All three recovered output files match both the September 20 `RayCellTerrain_v0.1.7.zip` PNGs and the shipped TerraForest `.trtex` bytes. The separate September 20 input archive and September 1 test archives contain different images.

| July 15 delivered file | Runtime file | Identical SHA-256 across July delivery, RayCell and TerraForest |
| --- | --- | --- |
| `grass_albedo_seamless_1024.png` | `grass_albedo.trtex` | `bd3bf1401c40641461ffa08c47d000c65246f2365e8daaad5008156c36fba7ee` |
| `gravel_albedo_seamless_1024.png` | `gravel_albedo.trtex` | `493e28f9c0ab1519fe4c27732e6f449889939ee7b6cfe52f21801fb6c5d6d1c4` |
| `snow_albedo_seamless_1024.png` | `snow_albedo.trtex` | `824e54d9102ff7bd8bf922f4f87199dcab595fc6a6993b1ce08e7c8cc3a4d8d7` |

The earliest checked TerraForest import for these paths is `e1181687e14e` (September 27, 2026). The RayCell notice identifies the files as reused workspace assets and grants no new rights. The project maintainer, BoQsc, confirmed on 2026-12-08 that the grass, gravel and snow textures were derived from the supplied Poly Haven [Coast Sand 01](https://polyhaven.com/a/coast_sand_01) texture by Rob Tuytel (CC0-1.0) in that ChatGPT-assisted workflow. This identifies the upstream input; the precise image transformation and whether individual source pixels remain in each output were not independently reconstructed. The July 15 delivery itself did not state a separate CC0 dedication for the outputs; see the later scoped dedication below.

## Scoped CC0 dedication (2026-12-08)

I, **BoQsc**, dedicate to the public domain under [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/legalcode.en) all copyright and related rights that I hold, if any, in the three exact grass, gravel and snow files identified by SHA-256 above. This applies to the July 15 PNG deliverables and their byte-identical RayCell and TerraForest copies, including `grass_albedo.trtex`, `gravel_albedo.trtex` and `snow_albedo.trtex`. It does not purport to waive anyone else’s rights, and it does not apply to other project assets. The upstream CC0 grant for `sand_albedo.trtex` remains separate.

GAP-001 is resolved for these four exact runtime payloads. This records the provenance and scoped rights declarations, not a conclusion about independent copyrightability, a blanket clearance of third-party rights, or a relicensing of other files.
