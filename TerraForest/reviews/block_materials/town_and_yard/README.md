# Town & Yard

This independent source archive keeps all eight review candidates for
reproducibility. Seven were approved. The [Hollow Yew design guide](../../../docs/NEXT_GENERATION_POIS.md)
shows how to combine three of them with existing TerraForest masonry.
See the [building comparison checksums](../../../issues/building-expansion/town_and_yard/images/buildings.json)
for the original decisions. Receipt paths identify local checks.

## Review decision · 2026-12-28

Use [the seven approved entries](approval.json) for the separate expansion.
The user rejected 05, bottle-green tile, and its application to the lower
shopfront. Keep the existing aged brick. No replacement was selected.
The eight-source catalogue, viewer and four-slot loader below reproduce the
original comparison, including the rejected sample. Never infer approval
from membership in either historical bank.

## Original comparison

A standalone TerraForest material expansion for visual review. Unzip the folder
and open [index.html](index.html) to browse all eight materials offline. Switch
between one and sixteen repeats, toggle join guides and inspect the full PNGs.
No server, installation or internet connection is needed for the browser.

## Two independent groups

| Native slot | Yard | Town |
|---|---|---|
| 0 | Lichen fieldstone | Bottle-green tile |
| 1 | Tarred pine | Oak parquet |
| 2 | Granite setts | Oxide linoleum |
| 3 | Corrugated iron | Steel tread plate |

The base texture array accepts one group of four at a time. This is a source
pack with a Godot loader. A new copy of the pack does nothing on game startup.
It contains no buildings, stock imagery, prior expansion assets or save data.

## Use in a native block study

Keep the folder intact under `res://reviews/block_materials/town_and_yard/`
in a TerraForest checkout with the native structures extension. In an isolated
study, pass a dedicated NativeBlockWorld to the loader.

```gdscript
var pack = load("res://reviews/block_materials/town_and_yard/pack.gd").new()
var previous = blocks.get_texture_set() # "terraforest" or "original" on a stock fixture
if pack.activate(blocks, "yard"):
    # Inspect the yard set, then switch to the town set.
    pack.activate(blocks, "town")
    blocks.set_texture_set(previous)
```

Each call applies to the whole supplied block world. Use `pack.load_layers("yard")`
or `pack.load_layers("town")` for a typed four-image array without activation.
The loader validates the PNG bytes first and publishes only a complete group.
It reads the repeat regions recorded in [pack.json](pack.json), normalizes them
to 1024 × 1024 RGB with Lanczos filtering, then the native loader builds mipmaps.
The study uses one projected metre per repeat and the native material response.
There are no normal, relief or separate roughness maps.

This is a review build. Loading and resizing are synchronous. Keep this work out
of gameplay frames. The loader does not assign individual inventory entries,
save IDs, native appearances or gameplay material properties. Leave existing
materials and saves in place. The normal game does not import this review folder.

## Sources and terms

TerraForest project, 2026-12-28. The eight original albedo PNGs were created
with OpenAI's built-in ImageGen from separate text prompts. The project used
the visual character of TerraForest as art direction. No incoming pixel data
or third-party textures were used. The files are byte-for-byte generation
outputs. The catalogue records names, dimensions, SHA-256, source identifiers,
exact prompts and the regions that define the repeat. Use those regions for
tiling rather than repeating an uncropped source file.

To the extent of rights held, the original texture assets and catalogue are
dedicated under [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/legalcode).
Original loader and viewer code use [0BSD](LICENSE.txt). The external engine
and native extension are separate dependencies and are not distributed here.
