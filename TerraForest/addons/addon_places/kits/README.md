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

### Woodcraft expansion

The [assembly helper](woodcraft.gd) in Places uses the separate [Woodcraft
pack](../../structures/packs/woodcraft/NOTICE.md). Bracken House shows
the [attachment and validation code](../next/bracken_house/author.gd).
Choose structural blocks and openings first. The helper adds independently
registered parts. All measurements below are metres. Positive local Z
points outdoors, Y points up. Supply angles in radians.

```gdscript
const Joinery = preload("res://addons/addon_places/kits/woodcraft.gd")

func upper_front() -> void:
    var wall := Joinery.new(attach, Vector3(.5, 0, 0))
    wall.storey(6.5, 10, [-3.5, 3.5], false)
    wall.frame(6.5, 10, 4, [13.42])
    wall.gable(14, 6, 3.0, false)
```

Your `attach(key, position, yaw, scale)` callback records a model key and
a transform with local scale in the prefab. Include the model bounds in
the attachment envelope. Keep the final row of projecting roof cells
free for the sloped trim and the ridge. Keep solid wall infills under it.

* `storey` covers both sides of the centre line up to the supplied half
  width. Give window centres in ascending order. Each needs a 2 × 2 m
  opening starting 1 m above the floor. Set the shutter argument on each
  storey and each gable independently. Leave room beside the windows if
  using open shutters. Bracken House uses bare casements on all sides.
  Pass the optional door centre for a 1 × 2 m opening at the floor.
* `course` handles custom rows with sorted, nonoverlapping holes.
  Four clapboards cover one metre. `sash` adds a window and optional
  shutters. `frame` wraps each end of the run and joins the floor beams.
* `gable` fits an odd-width, 45-degree end wall. For a 13 m wall use 6,
  with the central 3 × 2 m opening one metre above the loft floor. The
  remaining sloping sides use paired triangular cladding and bargeboards.
* `run_of` divides a run into equal pieces no longer than the stock span.
  Use `piece` for individual rails, porch brackets, lights or flue caps.
  The porch slate course falls 0.5 m per metre towards positive local Z.
  Stair rails follow a 45-degree flight, rising towards positive local X.

* For a dormer on a 45-degree roof, open a 3 m section across the slope.
  Remove two metres of roof and seam cells up the slope. Point the
  assembly's +Z downhill and call `dormer()` at the bottom centre of the
  opening. A separate casement fits between the cheeks. For a 2 × 2 m
  chimney, centre `flashing` where the roof plane crosses its axis. It
  falls along +X. Rotate the whole assembly for the opposite slope.

The pack adds objects 850–877. Timber and masonry each share an atlas. The
existing block palette remains available. The dormer and flue flashing
are sized for a 45-degree pitch. Use the shallow slate course only for
1:2 roofs.

### Raised porch and stair finish

Keep +Z facing the garden. Place the porch origin on the ground, at the
centre of the outer face of the deck. For an 11 m wide by 4 m deep deck,
place the masonry behind this line and bring the landing to Y = 2.
Keep the cellar window openings clear when closing the sides.

```gdscript
var porch := Joinery.new(attach, Vector3(.5, 0, 4))
porch.raised_porch(3., 4.)
var side := Joinery.new(attach, Vector3(7, 0, -7), PI/2)
side.foundation(-7, 7)
```

* `foundation(a, b, top, grilles)` divides a clear wall span into stone
  caps up to 2 m wide. The lip projects 164 mm. The timber sill finishes
  at `top`. Optional grille centres use local X. Each grille needs 1.04 m
  of solid wall. These are decorative, with no passage through the wall.
* `raised_porch(bay, depth)` adds two side bays, four piers and columns,
  guards, headers, grilles, braces and one central stair finish. The stock
  example uses 3 m bays. Leave the space above the landing free up to
  Y = 4 for the posts and beam. Keep the deck and roof on the block grid.
* To dress just the steps, call `stair_dress(3.)` at the same origin.
  First place three adjacent native stairs (shape 3, rotation 2 for +Z)
  at ground level from Z = 1 to 2 and three more a metre higher from
  Z = 0 to 1. Fill under the upper row. Keep 0.5 m clear on each side.
  The stringers and rails have their own collision. The timber finish
  follows the native eight quarter-metre treads. It is not a walkable
  flight by itself. Retain the supporting blocks when placing it.
* The Woodcraft test checks the registered parts. Run the Bracken House
  walk to check the centre and sides, then capture `--views --entrance`
  through the protected studio to inspect the grain, foot and sill.

The stair finish applies to external straight flights. The interior still
shows the native material on the reverse of a floor or stair. A general
change to block surface assignment needs its own compatibility review.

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
