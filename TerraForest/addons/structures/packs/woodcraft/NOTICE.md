# Woodcraft · TerraForest architecture

Original TerraForest work, 1 January 2027, made with Codex. The GDScript
sources use 0BSD. Original artwork, models, UVs, icons, geometry, material
sheet and text prompt are dedicated under CC0-1.0 to the extent rights are
held. No outside art, photographs or models were imported.

The active [Smoke sheet](art/smoke.png) was made with the built-in OpenAI
image generator from [the Smoke prompt](art/SMOKE.md) without a reference
image. SHA-256 is
`1c0f1553aff3a8d816b91fe752a8eaee61f012e46f37cdb5266dedaec41a6d37`.
Its four bands provide stained cedar, fine ash, dark paint and grey slate.
The earlier [warm sheet](art/woodcraft.png) and [its text prompt](art/PROMPT.md)
remain as authoring references, SHA-256
`3ae68e59bf251bdf0d59e2c2c23cdda398b97b469a936464ff5b1c7c420a524a`.
The same tool and terms apply to both. The compiler only loads Smoke.

The raised porch uses the existing TerraForest [soot-aged stone](../../textures/expansion_v2/soot_stone_trim.trtex)
under its [CC0 dedication](../../textures/expansion_v2/ASSET_LICENSE.md).
The compiler loads it unchanged, adds mipmaps and publishes the shared
`dressed_stone.res` for the cap, piers and grilles. The underlying block
faces use the existing coursed limestone from the same material set.

The pack compiler shares Smoke across the timber pieces, uses procedural
surface parameters for hardware, glass and lamp panes, and renders the
inventory grid from those same meshes. The Bracken House concept informed
the proportions only.

## Publish the pack

The stable asset key is `pack.woodcraft`. The specialist builder is
[author.gd](author.gd) with [the pack compiler](../../../../tests/woodcraft.gd).
Runtime files are the manifest, icon grid, `woodcraft.res`, `dressed_stone.res` and 28 meshes
under `models/`. The Places [assembly helper](../../../addon_places/kits/woodcraft.gd)
emits the same registered attachments as the stock construction system.
There is no scene script or custom save format. Discovery uses the existing
object pack registry. The expansion has its own directory and namespace.
Installing it registers the parts wherever object packs are available.

From TerraForest, run the first command when changing the art or geometry.
Review the model and icon outputs. Update the approved source and role
hashes in [the asset catalogue](../../../../authoring/assets/catalog.json),
then publish and check the receipt before testing the pack.

```powershell
py -3 -B tools/run_godot_check.py woodcraft --isolated-render --require "WOODCRAFT PASS" -- --bake
py -3 -B tools/run_godot_check.py bake_assets --isolated-render --require "ASSET PUBLICATION current" -- --publish
py -3 -B tools/run_godot_check.py bake_assets --headless --require "ASSET PUBLICATION current"
py -3 -B tools/run_godot_check.py woodcraft --headless --require "WOODCRAFT PASS"
py -3 -B tools/run_godot_check.py object_pack_registry --headless --require "OBJECT_PACK_REGISTRY checks="
py -3 -B tools/run_godot_check.py object_pack_storage --headless --require "OBJECT_PACK_STORAGE checks="
```

Preserve item IDs 850–877 and model keys `packs/woodcraft/<part>/v1`.
No global block finish or shape is renumbered. A Place that uses a missing
pack needs that dependency restored before editing. There is no substitute
mesh, hand role, alternate stock item or second set of block textures.
