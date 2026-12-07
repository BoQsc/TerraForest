# Texture provenance note

The four image files in this folder were reused from the user's existing terrain-texture assets available in this workspace:

- `grass_albedo.png`
- `gravel_albedo.png`
- `sand_albedo.jpg`
- `snow_albedo.png`

No new third-party source or license assertion is made by RayCell Terrain v0.1.7. Keep the original source/license metadata that belongs to the user's asset set when these textures are moved into another project.

## Recovered BG5 source lead (2026-12-07)

The maintainer identifies the BG5 ChatGPT conversation [Update Texture Scale](https://chatgpt.com/c/6a969f68-7608-83ed-949d-109d7f925f32) as a candidate source for the image-generated terrain textures. This is a private conversation URL, not a public share link. On 2026-09-01 the conversation records generated replacement textures under the existing filenames and delivery of `terrain_texture_test.zip` and `terrain_texture_quick_test_bundle.zip`. Those archives have not been recovered for a byte-for-byte comparison.

The conversation also lists pre-existing files dated 2026-07-19 and mentions a Poly Haven Coast Sand source. The precise upstream asset has not been identified. See [Poly Haven's sand assets](https://polyhaven.com/textures/ground-terrain/sand) for the candidate source family; this link is not a verified match to the runtime sand texture.

Comparison of the earlier listed file sizes with the repository payloads at commit `39ddce323e8af3a5878628079c46dc36eaf32f4b`:

| Original filename | Earlier size (bytes) | Current size (bytes) | Current Git blob SHA-1 |
| --- | ---: | ---: | --- |
| grass_albedo.png | 3639680 | 2341286 | `817b4f23e2006b2715203e2c6d46eb8082895217` |
| gravel_albedo.png | 3601309 | 2391238 | `7f339e6fce04a83aafc93cda3bb5343faaf5cbe9` |
| sand_albedo.jpg | 960614 | 960614 | `18cbe6116b0919c13b4c439864dc2b75f47556ff` |
| snow_albedo.png | 3134985 | 1945816 | `b63a049c17cafe6a22dabf09a4ec5cb9b0393cee` |

The differing sizes exclude byte-identical matches to the earlier listed grass, gravel and snow files; the equal sand size alone does not establish identity. The current payloads use the corresponding `.trtex` filenames. Git blob IDs identify the repository payloads, not the original generated files.

GAP-001 remains open. Recover the generated archives and original sand source, compare the actual payloads, and document the asset-specific licensing evidence and any explicit CC0 dedication by the relevant rights holder. This note records a source lead only; it does not assert that all four payloads were image-generated or grant new rights.
