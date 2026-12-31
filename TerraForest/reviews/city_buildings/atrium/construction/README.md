# 05 · Native reception study

This is a review-only TerraForest construction kit. `atrium.tres` is a
NativeBlockPrefab with local coordinates in metres, a ground surface at
Y=0 and the street on the positive Z side. No scene file, decorative
replacement world mesh or custom block shader is involved.

From the TerraForest project directory, subject to the
[review limits](../../../../docs/DEVELOPMENT_RETENTION.md#city-building-review-2026-12-28),
use the protected comparison runner.

```powershell
py -3 -B reviews/city_buildings/atrium/construction/author.py
py -3 -B tools/run_godot_check.py city_redesign --isolated-render --timeout 105 --require "CITY_REDESIGN checks=" -- --city-block
```

Omit the first line to reuse the existing assets. The author command is
offline and deterministic. It writes the named assets next to the source.
Use `--city-block-stock` for the installed block textures and the same
objects, `--city-block-draft` for smaller images, or `--city-block-control`
for the installed R1 placement and editing checks. The R1 layout has
different coordinates. Its camera measurements cannot be compared to B4.

## Independent material additions

For the [travertine study](../../../../issues/city-buildings/README.md#independent-material-additions),
substitute `--city-finish-travertine` in the protected command below.
It measures all five poses and saves only reception and door. The
standalone stone replaces the wall and soffit layer in this test world.
The [three new sources](palette/provenance.json) are separate, original
ImageGen albedos under CC0-1.0. Ceramic and rubber remain swatches.

## Concept B materials

[B6](../../../../issues/city-buildings/README.md#pharmaceutical-reception-b6)
returns to the modern facility palette. Under the same storage rules,
reuse the source prefab and substitute the desired final argument below.

```powershell
py -3 -B tools/run_godot_check.py city_redesign --isolated-render --timeout 105 --require "CITY_REDESIGN checks=" -- --city-finish-b6
```

Use `--city-finish-b5-control` for the B5 measurement without captures
or `--city-finish-b6-draft` for smaller B6 output. The full B6 check
records four 1080p views, the edit and its byte-exact restoration.

The [source record](clinical/provenance.json) lists all four original
ImageGen maps, the reference, prompts, dimensions, hashes and CC0 terms.
In this test world `office_materials_v3` maps the three visible base
layers to fibre cement, resin terrazzo and folded steel. It keeps B4's
unused timber layer. The block array takes 512 px tiles with mipmaps.
The office door uses a separate 1024 px laminate with continuous UVs
across the opening. The test verifies its binding on the actual leaf.
This keeps the teal band off other objects. No changes to the office
models, shader, prefab, installed sets, inventory or player saves.

## Three-way finish comparison

The [matched 1080p views and measurements](../../../../issues/city-buildings/README.md#native-finishes-b5)
reuse this prefab. From the project directory, subject to the same report
limits, run a single protected check with the desired final argument.

```powershell
py -3 -B tools/run_godot_check.py city_redesign --isolated-render --timeout 105 --require "CITY_REDESIGN checks=" -- --city-finish
```

| Argument | Block layers and door | Output |
|---|---|---|
| `--city-finish-noise` | B4 control 1 | Measurements only |
| `--city-finish-previous` | B4 control 2 | Four 1080p views |
| `--city-finish-stock` | Installed block layers, B4 door | Four 1080p views |
| `--city-finish-draft` | B5 | Four 720p previews |
| `--city-finish` | B5 | Four 1080p views |

All modes run the local edit and restoration check. B5 installs 512 px
clinker, oak, aggregate and zinc layers under `office_materials_v2` in
the native test world. Brick spans three lengths and eight courses per
metre. The loader selects rows 6 through 1162 inclusive before resampling
to avoid a partial course. The door shares the oak source at 1024 px
with a neutral tint. The [B5 source record](finishes/provenance.json)
lists the four original ImageGen albedos, layouts, hashes and CC0 dedication.
No saved world or scratch build is required.

## Asset and placement contract

* The shell, ceiling, mezzanine, landing, partition, posts and stairs are
  editable grid cells. Four stair blocks in each of two lanes rise to
  the 4 m office level. Cell words use the existing native encoding.
* `office/pack.json` describes registered models, recipe inputs, salvage,
  durability, mounting, storage slot counts and compound collision boxes.
  `office/office.object.json` defines the hinged door. The separate
  surround carries the transom and reader. Each shelf owns its books,
  so removing it removes its contents visually. The files are decorative.
* `office_catalog.gd` validates the pack against installed identities.
  It loads rigid GLBs through TerraForest's ObjectMesh importer, binds shared
  StandardMaterial3D surfaces, runs the pack mesh preparation path and
  registers NativeStaticBatch collections with StructuresWorld. It adds
  recipe and item lookups to the registry in this isolated check only.
  The door goes through ObjectCatalog. GLBs use the runtime file loader
  and shared texture keys, which is why the models directory has a
  Godot editor import exclusion. No GLB contains a copy of the lobby.
* `NativeBlockWorld.set_texture_layers` installs four albedo layers in
  the isolated world. The B4 material slots are brick with a limestone finish,
  oak, concrete with an epoxy finish, and coated metal. This changes every
  use of those slots in that world. A per-building selector compatible with
  other settlements is still needed before release.
* `native_review.gd` places the complete prefab in a single transaction,
  checks a recipe including its attachments, opens the archive leaf, removes
  two cells and one shelf, samples native occupancy and restores the
  in-memory snapshot byte for byte. Camera, sky and review lights are
  test equipment. No visual structure is supplied by the test stage.

These local definitions do not install a player-facing pack. The IDs
and costs are review values. Inventory icons, container interactions,
wall-support consequences, occupied traversal, damage, world streaming
and persistent save compatibility need gameplay tests before integration.

## Provenance

TerraForest contributors, 28 December 2026. New code is 0BSD. Original
geometry, layouts, material assignments, the native prefab, office JSON
and office GLBs are dedicated under
[CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/legalcode).
The author uses the original local [joinery](../joinery/fittings.py)
and [furniture](../detail/products.py) geometry recipes. B5 and B6 each
add four textures recorded above. The other textures are existing original
TerraForest assets. See the [base](../provenance.json),
[detail](../detail/provenance.json) and [joinery](../joinery/provenance.json)
manifests for the ImageGen source prompts, hashes and rights. No imported
third-party models or new outside images. The test records the prefab,
object and texture hashes with its results.
