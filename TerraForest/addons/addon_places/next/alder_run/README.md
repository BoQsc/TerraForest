# Alder Run Forestry Depot

**Next generation · Direction C, Lookout Yard · Development revision 7**

Place ID `place.next.alder_run` uses marker 7201 on eligible lots in new
development worlds. On Inhabited Island 1703, terrain 38, the entrance is
at X 1516, Y 48, Z 1519. Existing saves retain their original layouts.
The [encounter sheet](encounters.json) places awake residents near the log
yard and dispatch and can include a service-room resident. Check for sleepers
in the office, at the saw shed and up in the lookout. The truck bay stays
clear at placement. See the [encounter review](../../../../issues/places-library/ENCOUNTERS.md).

The selected [concept brief](CONCEPT.txt)
guides the silhouette and material choices. The tower looks down on a lane
between a sorting shed on the left and a sheltered dispatch porch on the right.

The steel stair has four three-metre flights, two metres wide. The halfway
bridge opens into a service room. The top landing reaches a glazed lookout
and perimeter walk 12 m above the yard. The shed has banded lumber,
an idle saw with feed rollers, and a short flight of loading steps. There
are three loaded log bunks and one loose sawlog. Dispatch has a tally board,
a waiting bench and separate office and manager finishes.

## Woodland

Alder Run sits in a forest clearing. Three inner stands frame the mill.
Eleven overlapping groups continue the woods behind the lookout, down
both shoulders and toward the road. Regrowth follows the taller trees
in broken bands of hazel, ferns, grass and dry twigs. Moss and brown
needle litter give way to grass, wheel tracks and worn gravel around
the apron. The depot, four stair flights, reserved bay and map position
are unchanged.

[landscaping.json](landscaping.json) supplies the landscape recipe for
[author.py](author.py). [planting.gd](planting.gd) uses the shared
[woodland kit](../../AUTHORING.md#woodland-around-a-place). Rebake
`planting.res` with the protected `--planting` check when roots change.
The ground finish follows the live terrain and respects roads. The native
groves are stored at creation. Earlier depots get the ground finish and
low plants without adding grove records to those saves.

See the [in-game comparison](../../../../issues/places-library/ALDER_RUN_FOREST.md)
for the private island pair, scope and measured work.

## Driveway review

Revision 7 connects the [gravel finish](ground.gdshaderinc) to the live
road using the shared three-lane survey. The approach remains six metres
wide and flares at the junction. The [review](../../../../issues/places-library/ALDER_RUN_DRIVEWAY.md)
keeps the previous gap, the corrected views and the scope of the checks.
Use the [entrance guide](../../AUTHORING.md#connect-the-entrance-to-a-road)
for new locations and explicit off-road exceptions.

## Future vehicle

Keep a bay open between the mill and the first stack for a faded red forestry
utility truck when vehicles support stable parking, collision and persistence.
The local bay centre on the ground is (−14.5, 0, 1.75) metres. Face the
truck toward +X, along the loading apron. [reservations.json](reservations.json)
reserves 7 × 3.5 m with 3.5 m headroom. The studio rejects any block or prop
in that volume. No truck or stand-in is placed. Before adding it, test the
approach, turning circle, unloading access and saved parking position with the
real vehicle. Recheck that the stair route and the track past the tower stay open.

## Reproduce the study

[author.py](author.py) is the source of the block layout, [world recipe](world.json),
[walk and camera paths](review.json) and reservations. Edit it and use
`--write` to rebuild those files. Run it without arguments for a read-only
comparison. The [kit](../../kits/README.md) provides the block assemblies,
mesh generator and wood atlas. Each module emits stock blocks and named
object attachments. New block IDs are unnecessary. The Places runtime registers
the props. They remain unavailable in the standalone construction palette.

Before editing approved content, park the site through the
[admission process](../../AUTHORING.md). The decision records the exact
asset fingerprint. From TerraForest, run the following after a layout change. For a change to
the mesh generator or atlas, explicitly rebake `props.res` with the protected
bake command before rebuilding the shared bindings. Skip that step when the
asset is unchanged.

```powershell
py -3 -B addons/addon_places/next/alder_run/author.py --write
# Only for mesh or atlas changes
py -3 -B tools/run_godot_check.py places_studio --timeout 100 --require "PLACES STUDIO PASS" --headless -- --bake
py -3 -B addons/addon_places/tools/author.py build --write
py -3 -B addons/addon_places/tools/author.py check
py -3 -B addons/addon_places/tools/author.py scope place.next.alder_run
py -3 -B tools/run_godot_check.py places_studio --timeout 100 --require "PLACES STUDIO PASS" --headless -- --check
py -3 -B tools/run_godot_check.py places_studio --timeout 100 --require "PLACES STUDIO PASS" --isolated-render -- --views
```

Studio runs use a protected desktop and the existing native extensions.
Keep reports and receipts under `reports/places_studio/alder_run` within the
approved 12 MiB family allowance. Each headless run reserves 192 KiB and each
set of views reserves 3 MiB. Substitute `--view=stairs` for `--views` to
recapture one named camera for 640 KiB. Check the remaining allowance before launching.
Ordinary report retention applies. No test world, build or save is required.

## Review and next steps

The [studio history](../../../../issues/places-library/alder_run.md) covers
the design iterations. The [development review](../../../../issues/places-library/ALDER_RUN_DEVELOPMENT.md)
covers the 44 × 28 m lot, placement, road crossing, stair walk and reload.
Use the game to assess the terrain and active lights. The studio presents
the prefab on flat ground with all its work lights on. The game activates
up to four at once. Keep the workshop copy action locked until its stock
catalogue supports the depot objects.

## Provenance

TerraForest contributors, 30 December 2026. AI-assisted original work.
Code and generated binding scripts are 0BSD. Original authoring data,
concept brief, planting coordinates, assembly layout and geometry are contributed under CC0-1.0 to
the extent rights are held. [Wood sources and material terms](../../kits/README.md#art-source-and-terms)
cover the embedded stock texture. Existing assets keep their original terms.
The selected concept image is a design reference outside the game assets.
