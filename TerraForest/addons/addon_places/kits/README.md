# Modular block assemblies and forestry props

Use these authoring sources for locations, places, POIs and buildings.
Start with [Alder Run](../next/alder_run/author.py) for a depot made of
independently placed subassemblies. The compiler still receives one stock
`NativeBlockPrefab`. No new game shape IDs, save encoding or runtime builder
are required.

## Compose a structure

From an author script with this folder on the Python import path, use local
metres, Y up. Cell ranges exclude the far end. Rotate and translate the whole
piece, including its attachments and walk route, before serializing.

```python
from modules import Structure, switchback

yard = Structure("my_place")
stairs = Structure("my_place")
route = switchback(stairs, 0, 0, 0, pairs=2, rear_exits=(6,), frame=True)
walk = yard.assemble(stairs, (15, 0, 4), turns=3, route=route)
```

- `flight` rises along X. Each metre uses one native stair per lane with
  four 25 cm treads, a matching underside above grade and two separate rails.
  Leave the underside cells open. Use `reverse=True` to climb toward negative X.
- `switchback` pairs opposite runs around a one-cell gap. A default pair
  needs 7 × 5 cells plus outside rail clearance. The turn is 3 m high and
  the rear exit is 6 m high. Each additional pair adds another 6 m. Use
  absolute elevations in `rear_exits` to open intermediate rails and add
  bridges to real openings. Connect the upper exit. Add the paired columns
  and cross braces with `frame=True` for standard 2 m wide, 3 m rise
  flights. Supply site-specific supports for other sizes.
- `deck` takes the walk height. `guard` adds one railing per metre.
  `hip` uses installed low and high roof, hip and infill shapes.
  Its square side must be a positive multiple of four metres.
- `assemble` rotates around the module origin at a grid corner, in quarter
  turns taking +X toward +Z. Position models and walk points in continuous
  coordinates. Duplicate cells fail before insertion. The receiving namespace
  determines the final model IDs. The [tests](../tools/test_modules.py)
  check rotations, upper-bank poses, assembly lengths and repeatability.

## Models and materials

[workshop.gd](workshop.gd) builds indexed surfaces once during an explicit
asset bake. Geometry includes 16-sided tapered pine with independent end caps,
a nine-log bunk, a strapped 40-board bundle, timber knee braces, two window
sizes, a bench, a dispatch desk, a fence and steel stair hardware. The saw
and the depot-specific enamel sign are static props. The lettering in
`details` is drawn for Alder Run. Supply your own plate for a new name.

Choose the needed models, declare them under the receiving Place's namespace
and bind them through its world recipe and fixture definitions. Preserve
existing model IDs when updating a Place. Keep the native collision bounds
out of other attachments and occupied cells, even for partial blocks.
The building block finishes come from Town & Yard. Separate object surfaces
use the wood atlas and the existing metal finishes. The atlas is embedded
once per baked catalogue. Share the catalogue or extract a common resource
before admitting another copy of the same stock.

## Woodland edges

[Woodland](woodland.gd) is an offline extension of the shared planting
author. Begin with [the Alder Run layout](../next/alder_run/planting.gd).
Use the same frame and metre units as the blocks. Reset the random seed,
`clearings` and `canopy_gaps` at the start of every `_plan()`.

* `keep_open(x0,z0,x1,z1)` excludes individual roots inside a rectangle.
  Pad the building outline by the width of overhanging leaves. Include
  unloading spaces and future vehicle reservations.
* Pass `true` as a fifth argument to block only woody growth. Use this
  at signs, windows and across long sightlines.
* `copse(x,z,radius,stems,height)` scatters woody bushes around a taller
  core and interleaves ferns. Height is a scale, with a native maximum of
  4. Keep the requested height below 3.7 to leave room for variation.
* `seam(a,b,width,groups,height)` breaks up straight edges with staggered
  tufts. The endpoints are local X/Z vectors. Leave gaps at thresholds.

* `thicket(a,b,width,groups)` fills in the space below mature crowns.
  Each group places a tall woody core and four shorter stems, with ferns,
  grass and occasional dry twigs. Allow up to eight roots per group and
  four metres of spread beyond the centre line and its lateral variation.
  Preserve gaps for sightlines with `keep_open`.

The existing contact reader handles at most 2,048 proposed plants per
sheet. Each woodland root gets a 3 m vertical search either side of the
grade. Widen the refresh bounds for these probes. Use the separate
[grove recipe](../AUTHORING.md#woodland-around-a-place) for mature trees.

## Timber exteriors and roof edges

[Bracken House](../next/bracken_house/author.gd) is a working example for
the front of a timber building. Use the [shared shape catalogue](../../structures/shape_catalog.gd)
when planning a house, lodge or shop.

* At the end wall of a steep roof, close the gable with shapes 35 and 36
  in **the wall finish**. Using slate on these solid pieces exposes a
  triangle of slate at every step along an otherwise straight wall.
* For a projecting roof, pair 15 with 16 in the cell below, and 17 with
  18 at the ridge. Keep both pieces in the same orientation and finish.
  The thin edge can take a timber finish. That changes the whole final
  strip of roof. A separate narrow bargeboard would leave the roof top
  in slate. Check the back of the house too.
* Run the sill along the wall. For a +Z exterior a shape 28 crown in
  turn 1 sits against the wall below the window. Turn 9 inverts it above.
  The corresponding turns on the −Z wall are 3 and 11. Inspect the
  profile from the side for floating trim and repeated end grain.
* Judge the silhouette from the approach and the underside from the
  doorway in raking sunlight. Check the interior for gaps. Keep a view
  from the same camera when testing another finish.

### Proposed shared parts

These are candidates for the common kit. No new shape, texture or object
IDs have been assigned.

| Priority | Reusable parts | Surface or construction detail |
| --- | --- | --- |
| 1 | Sloping bargeboards for both roof pitches, matching ridge joint, fascia along the lower edge and soffit beneath | Long-grain timber aligned with the slope, cut end grain and shaded joints. Keep the slate or shingles on top. |
| 2 | Outside corner boards, horizontal siding, slim trim at floor lines | Dark overlapping timber courses at a consistent real scale. Use the same board spacing on the gable. |
| 3 | Deep window surround, divided sashes and paired shutters as registered objects | Faded green paint, recessed glass, narrow iron strap hinges and sill drip. Model the reveal and hardware. |
| 4 | Porch braces, sloping handrails, dormer cheeks and chimney flashing | Separate wood shingles, exposed rafter ends and dull folded metal. |

Check the reverse face too. Bracken House's first pass shows parquet on
the ceiling below a finished floor and vertical plank lines across stair
risers. A shared solution needs independent finishes for the walking
surface, exposed edge and underside, with grain aligned to each part.
Try a separate ceiling lining using the existing thin panels where there
is room. Check headroom before adopting it. A more general change to
block surface assignment needs its own compatibility review.

Prototype one wall bay with a return corner, one window and a complete
roof edge. Check a long run for repeated stains and broken grain, then
reuse it on a second building before adding more variants. Reserve new
native shapes for independently placeable, breakable geometry. Detailed
joinery can use the existing object system.

## Art source and terms

TerraForest contributors, 30 December 2026. Original code is 0BSD.
Original geometry, UV layouts, lettering, texture and prompt are dedicated
under CC0-1.0 to the extent rights are held. [pine_stock.png](art/pine_stock.png)
is original AI-assisted work generated with OpenAI ImageGen from the
[recorded text prompt](art/PROMPT.txt) alone. There was no image input.
The 1254 × 1254 PNG is the unmodified output, SHA-256
`29bfb2ad852e20d85a44177375a43ef7d21dc4c42a85a57f23d6b999ff70db98`.
Top row holds Scots pine bark and end rings. Bottom row holds sawn stock
and seasoned timber. The source folder is excluded from editor import.
The [depot catalogue](../next/alder_run/props.res) embeds the mipmapped
texture. Existing project surfaces keep their original terms.
