# Bracken House

**Next generation · Workshop draft** · `place.next.bracken_house`

In Addons enable **Scene workshop** and **terraforest.places**. Open
**Esc → Authoring → Scene workshop → Places…** and choose Bracken House in
the next generation collection. **Open structural copy** loads the blocks
and registered objects. Save edits as a variant to keep the draft intact.

## Walk the house

The 13 × 14 m timber shell faces +Z. The front path starts at Y = 0.
The raised porch opens into the sitting room, with the kitchen at the rear.
A brick chimney runs from the cellar through the roof. The return passage
beside the stairs connects the floors.

| Floor | Local standing height | Details |
| --- | --- | --- |
| Cellar | −2 m | Half-blocked approach, workshop bench, shelving and storage |
| First | 2 m | Porch, hearth, kitchen table and rear door |
| Second | 6 m | Bedroom, proposed wake beside the bed, bathroom and landing |
| Third | 10 m | Study and spare bedroom |
| Fourth | 14 m | Loft beneath the pitched roof, crates and chest |

The [first-day brief](CONCEPT.md) explains the intended mood and progression.
The forest, sun and path in the review are studio scenery. This draft has
no world recipe. It does not excavate a lot, plant trees, assign encounters
or change the current start. The wake marker is a proposed position.
Food, the cellar tool and the first fire remain gameplay work.

## What the first pass shows

The draft has 2,466 native cells and 223 registered attachments. Of those,
136 are existing small windows forming 36 openings. A single divided sash
per opening would remove 100 attachments. The grey shutter stand-ins use
patinated zinc. See the [common exterior parts](../../kits/README.md#timber-exteriors-and-roof-edges)
for the proposed painted shutters, siding and roof profiles.

The protected in-memory walk on 1 January 2027 reached 31 stops in 1,231
ticks, with 139,510 µs in player movement. The restored snapshot was 32,035
bytes. This checks access under the workshop test conditions. It makes no
claim about normal-world frame time or terrain fit.

## Reproduce the draft

From TerraForest, use the protected runner. Bake only when changing the
source layout. Then refresh the `prefab` role in the
[asset catalogue](../../../../authoring/assets/catalog.json) and follow
[publication](../../../../docs/ASSET_PIPELINE.md).

```powershell
py -3 -B tools/run_godot_check.py bracken_house --headless --require "BRACKEN PASS" -- --bake
py -3 -B tools/run_godot_check.py bracken_house --headless --require "BRACKEN PASS"
py -3 -B tools/run_godot_check.py places_library --headless --require "PLACES PASS"
py -3 -B tools/run_godot_check.py bracken_house --isolated-render --require "BRACKEN PASS" -- --views
```

The check compares the catalogue copy with the recipe, places it at four
headings, restores the unrotated assembly in memory and walks it with the
native player motor and opened doors. The render check writes six views in
its own receipt folder. Neither check needs a saved world.

For a future world version use the [Places authoring guide](../../AUTHORING.md).
Review the terrain cut, road, tree cover, peaceful start, wake and return
with the actual introduction selector before changing the starting house.
