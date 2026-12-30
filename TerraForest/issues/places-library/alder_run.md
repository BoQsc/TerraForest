# Alder Run · Lookout Yard

**31 December 2026 · Next generation · Revision 7 enabled in development**

The player chose direction C and requested reusable tower stairs, wood
stock and a future vehicle note. [Location source and reproduction steps](../../addons/addon_places/next/alder_run/README.md)
and [modular kit](../../addons/addon_places/kits/README.md) live in Places.
The [studio](../../tests/places_studio.gd) publishes the prefab and model
catalogue through the existing native structures pipeline. The editor index
keeps workshop copying disabled until its stock catalogue has these
objects. The [development decision](ALDER_RUN_DEVELOPMENT.md) enables
the site for new worlds. The truck bay stays empty.

## Road connection

[Revision 7](ALDER_RUN_DRIVEWAY.md) carries the gravel and wheel tracks
to the road. [Compare the driveway in the game](alder_run_comparison.html#junction)
to see the change in surface and wild vegetation. The earlier walking
results only proved that the player could cross the verge.

## Woodland in the game

[Revision 6](ALDER_RUN_FOREST.md) extends the three [revision 5](ALDER_RUN_WOODS.md)
groves into a wider forest, with young growth along the clearing and a
darker woodland floor. [Compare the live game views](alder_run_comparison.html)
from seven fixed cameras on three private copies of island seed 1703.
The [woodland authoring steps](../../addons/addon_places/AUTHORING.md#woodland-around-a-place)
apply to other sites.

## Visual review

Godot 4.7.2 Steam, Forward+, private desktop, 1920 × 1080, 30 December.
These are unedited local review captures. Original TerraForest art and new
assets follow the [location provenance](../../addons/addon_places/next/alder_run/README.md#provenance).
Camera, lighting and foliage evolved with the design. These views compare
layout and detail, not renderer cost. The ground is a flat presentation
surface with staged vegetation. The road and work lights do not establish
live terrain or lighting quality.

| View | What to inspect |
| --- | --- |
| [First study](../../reports/places_studio/alder_run/20261230T201738699936Z/yard.jpg) | The first rail finish, staircase underside and mast needed work. |
| [Revision 2](../../reports/places_studio/alder_run/20261230T202647492900Z/yard.jpg) | The new frame obscured the tower entrance. |
| [Revision 3](../../reports/places_studio/alder_run/20261230T202943650376Z/yard.jpg) | Moving stairs to the side exposed the front. The sign was cropped and the balcony had corner gaps. |
| [Revision 4](../../reports/places_studio/alder_run/20261230T203259670864Z/yard.jpg) | Current entrance, balcony guard returns, fascia and sign. |
| [Stairs](../../reports/places_studio/alder_run/20261230T203411877705Z/stairs.jpg) and [balcony](../../reports/places_studio/alder_run/20261230T203259670864Z/tower.jpg) | Landings, braced columns and the two upper entrances. The [first stair camera](../../reports/places_studio/alder_run/20261230T203259670864Z/stairs.jpg) was obscured by branches. Only that camera changed. |
| [Stock](../../reports/places_studio/alder_run/20261230T203259670864Z/stock.jpg) and [office](../../reports/places_studio/alder_run/20261230T203259670864Z/office.jpg) | Log ends and bark, bands, feed table and dispatch. |
| [Overhead](../../reports/places_studio/alder_run/20261230T203259670864Z/plan.jpg) | Empty pull-in on the left between the shed and the first row of log bunks. |

## Checks and unresolved work

Receipts live in `reports/places_studio/alder_run/<stamp>/`. The current
[headless run](../../reports/places_studio/alder_run/20261230T203204956956Z/console.log)
placed all four rotations and restored an in-memory snapshot at zero yaw.
The native player motor completed 49 walk targets from the yard through
the 6 m service room to the 12 m cabin and back to the yard. All seven
finishes round-tripped. AABB checks found no block or model in the reserved
truck bay. The 2,067 cells and 238 attachments across 21 types match both
final captures by prefab and model hashes. All used private desktops.
The source checks covered 56 entries, the startup index, 141 Places tests
and three launch policy tests. Full workshop UI import was outside this study.

Keep the failed runs. Initial overlaps in `20261230T201503546598Z`, the
antenna bounds and trim in `20261230T202330990037Z`, the halfway turn in
`20261230T202508445721Z` and reversed trim in `20261230T203107100078Z`
were corrected before the final route. The user accepted revision 4 as
a development snapshot. The shed uses a flat sheet canopy and steps.
Interiors are lightly furnished, doors are open passages and the saw is
static. Reserve the vehicle bay until parking and persistence are supported.

See [Alder Run in the world](ALDER_RUN_DEVELOPMENT.md) for seed coverage,
terrain, road and tower access, save restoration and the cost of the new
content. Follow the [scope procedure](../../addons/addon_places/AUTHORING.md#choose-checks-for-a-building)
again if the design or runtime changes.
