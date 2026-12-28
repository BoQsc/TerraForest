# Hollow Yew · source and terms

TerraForest project, 28 December 2026. Original AI-assisted work following
the player's request for a cemetery with a medium underground crypt, based
on the project's own fieldstone, dressed stone and pine bay. The archived
[reference image](../../issues/building-expansion/hollow_yew/images/reference.jpg)
comes from the native block study. No incoming photographs, marketplace
models or external texture downloads were used to build the design.

| Path from TerraForest | Creator, origin and use |
|---|---|
| `reviews/cemetery/hollow_yew.tres` | TerraForest R3. Editable native placement records, generated deterministically by `tools/block_capacity/churchyard.py`. |
| `reviews/cemetery/approval.json` | TerraForest design classification, decision and R3 source identities. |
| `tests/cemetery_review.gd` | TerraForest original programmatic models, materials, scene staging and validation. The 16 versioned designs are defined by the mesh builders in this source. |
| `issues/building-expansion/hollow_yew/images/` | TerraForest in-engine visual evidence. One reference and six frames each in `first/`, `second/` and `approved/`. The [manifest](../../issues/building-expansion/hollow_yew/images/manifest.json) identifies the original captures, input hashes and five checks. |
| `reviews/block_materials/town_and_yard/` | Separate [source pack](../block_materials/town_and_yard/README.md) with its own generation record, approval list and terms. Hollow Yew uses only fieldstone, pine and setts from this pack. |

To the extent of rights held, the project dedicates its original layout,
model designs, authoring data and original contributions to the review renders
under [CC0-1.0](https://creativecommons.org/publicdomain/zero/1.0/legalcode).
Original code including the model builders, offline author, verifier and
HTML viewer uses [0BSD](../../LICENSE.txt). Existing inputs retain their
own terms. The E2 masonry, base concrete and metal, grass and spruce data
are existing TerraForest assets, rendered in place. The archive does not
redistribute a new copy of their sources or change their licensing.
See the [project inventory](../../docs/LICENSE_INVENTORY.md).

The review used Godot 4.7.2 Steam on Windows with locally retained native
extensions. The engine, experimental extensions, transient model batches,
runtime texture arrays, caches and worlds are outside this design archive.
The prefab needs the recorded trial shapes and a model registry to instantiate.
