# Alder Run · driveway to the road

Next generation · Inhabited Island · generator 38 · seed 1703 · marker 7201

## Why the walking check missed it

The [revision 6 overhead](../../reports/places_integration/20261230T221437681534Z/district.jpg)
shows grass across the entrance near the public road. The existing walking
check reached the tower and returned over that grass. The old landscape
had disabled the footpath and supplied a short separate piece of gravel.
Its footprint faded near local Z 31 m and its track colour fell to zero by
36 m. The road begins at 40 m. This is an accidental gap.

I checked the saved road records from the existing private island. The
entrance is at (1516, 48, 1519) and the site faces negative world Z.
The registered road is six metres wide, centred on world Z 1486.
At local X −3, 0 and 3 m, the mask first hits asphalt at local Z 40 m.
The asphalt reaches all three samples at the walking start, Z 42 m.
This inspection reads the saved corridor and does not establish a rendered join.

## Reusable fix

[Places road connections](../../addons/addon_places/AUTHORING.md#connect-the-entrance-to-a-road)
separates three questions. What access did the author intend? Is a usable
corridor present here? Does the final material actually cover it?
A missing connection must be fixed or explicitly explained. Use the
private review's road cameras and walk before admitting a revised design.
Keep the existing road network, graded terrain, save format, structures
and native vegetation. No vehicle has been tested.

The new [driveway surface](../../addons/addon_places/runtime/driveway.gdshaderinc)
uses the three sampled distances for an angled turnout, two wheel tracks
and a wider mouth at the street. The gravel reaches under the first
asphalt samples. The native asphalt mask still owns the pavement.
An offline evaluation of its scalar maths covered 13,035 samples between
the yard and this road and 25,830 samples on two slanted road edges.
The minimum raw gravel weight was 0.966 over the three walking lanes
and their interior, before the slope and protected material masks.
These samples check the coverage calculation independently of the final image.

The [revision 6 junction](../../reports/places_integration/20261230T225439934488Z/junction.jpg)
also exposed wild grass in both tyre tracks. The [first revised junction](../../reports/places_integration/20261230T225833312625Z/junction.jpg)
and [complete approach](../../reports/places_integration/20261230T225833312625Z/access.jpg)
show continuous gravel. The first roadside view was [obscured by a tree](../../reports/places_integration/20261230T225439934488Z/approach.jpg).
Keep those captures as diagnostic evidence.

The landscape owner registers an in-memory native spatial index for two
intersecting strips covering the drive and turn. Only affected cover cells
receive a candidate mask. Batches that contain a hit pack the filtered
growth while retaining the original rock row. The player planting pass
is separate. These strips do not enter map, save or navigation data.
The first revised capture checked 2,881 candidates with 301 mask hits
in 407 µs. Hits count candidates before other exclusions and may include
repeated streaming work. The two resident cells had no wild roots in the
lane and 40 at the shoulders. The masks measure a part of cover work,
excluding the cost of repacking affected batches.


## Review procedure and evidence

Use the approved runner-owned private island from the [installed revision 6
reload](../../reports/places_integration/20261230T221437681534Z/run.json). From the
TerraForest project root inspect the catalogue with
`py -3 -B addons/addon_places/tools/author.py connections`. The check returned a nonzero
exit on revision 6, which lacked a connection.

The first [headless diagnostic](../../reports/places_integration/20261230T223156250684Z/engine.log)
correctly flagged an incomplete corridor and stopped before the walk.
Godot also found a local name conflicting with the terrain gravel sampler.
The revised shader uses a distinct coverage name. Clearance can depend
on asynchronously paged structures. Defer a pending native read in
quarter-second intervals with a limit of 12 retries and keep the path
disabled until all masks return. Never treat missing data as empty terrain.
The first diagnostic also reported concurrent edits in `demo/world.gd`.
Retain this failed receipt and exclude it from timing comparisons.

```powershell
$author = "addons/addon_places/tools/author.py"
$source = "20261230T221437681534Z"
py -3 -B $author integrate place.next.alder_run interact --config landscape --source $source
py -3 -B $author integrate place.next.alder_run resume --config installed --source $source --connection-views --preview-map
py -3 -B $author integrate place.next.alder_run resume --config landscape --source $source --connection-views --preview-map
```

The [published recipe](../../addons/addon_places/next/alder_run/landscaping.json)
and [terrain finish](../../addons/addon_places/next/alder_run/ground.gdshaderinc)
were promoted together. The original source is available in revision 6
at commit `785a7d6a`. The landscape and installed commands compared
the two pre-publication versions. Once installed, the ordinary reload
uses revision 7. Use the gallery for the archived comparison.
New code is original 0BSD. The landscape layout retains the Place's
CC0-1.0 terms. This review uses the existing TerraForest assets.


## First walking check

The [protected headless reload and walk](../../reports/places_integration/20261230T223731477037Z/results.json)
passed on the existing private island. The [receipt](../../reports/places_integration/20261230T223731477037Z/run.json)
confirms a private desktop, unchanged inputs and both earlier controls
retained. The terrain shader compiled. The new survey reported connected
after two attempts totalling 474 µs and supplied edge distances of 40 m
for all three lanes. The independent walking profile agreed. The player
completed all 61 targets including the 12 m tower in 2,858 physics ticks.
Placement, the entire access profile, tree and plant populations, the
238 loaded attachments and the original road and marker counts matched
the [earlier forest walk](../../reports/places_integration/20261230T220727009190Z/results.json).

The forest control and first driveway walk reported 543,930 and 515,229 µs of motion,
29 and 43 plant batches, 2,616 and 1,038 µs for the longest planting
callback, and 1,754,937,580 and 1,796,993,180 bytes peak memory.
Other work in the checkout changed between samples. These are isolated
observations with mixed costs. No reliable GPU comparison, allocation
breakdown or performance conclusion is available.

## Development decision

The maintainer approved scoped checks for this revision and allowed up to
12 MiB of additional reports for driveway checks using the existing
runner-owned island. No performance exception applies to future engine
work. No native build, new world, export, cleanup, player save or GPU
change was needed. Terrain generation, marker placement and saved map
records are unchanged. Existing Alder Run sites can use the updated
surface on reload.

The [latest player walk](../../reports/places_integration/20261230T230200234089Z/results.json)
used the wild-growth exclusion and the revised shader. The controller
crossed the road and shoulders, completed all four stair flights, reached
the 12 m cabin and returned. It took 2,858 physics ticks and 508,176 µs
of motion for 61 targets. The native survey ran once in 290 µs.
The visit reported 30 plant batches, 9,876 µs of worker time, 376 µs
for its longest callback and 1,797,069,423 bytes of peak memory. The
road profile, 2,012 accepted planting positions and 77 local tree IDs
and positions matched the forest control.

Use `author.py connections` for current design intent. The unconnected
version emitted **MISSING** both in the catalogue and on entering the
existing island. The in-memory workshop tests exercise a blocked admission
and an **INTENTIONALLY DISCONNECTED** site with a documented boat approach.
That test supplies no in-game boat. The [full procedure](../../addons/addon_places/AUTHORING.md#connect-the-entrance-to-a-road)
keeps the terrain, material, cover and interaction checks separate.

## Installed comparison

[Compare the three cameras](alder_run_comparison.html#junction) on one
private island. The [revision 6 reload](../../reports/places_integration/20261230T231002573026Z/run.json)
and [installed revision 7 reload](../../reports/places_integration/20261230T231540666658Z/run.json)
both used the ordinary browser with the same camera code.

| Game view | Previous | Installed |
|---|---|---|
| From the road | [Revision 6](../../reports/places_integration/20261230T231002573026Z/approach.jpg) | [Revision 7](../../reports/places_integration/20261230T231540666658Z/approach.jpg) |
| Junction | [Revision 6](../../reports/places_integration/20261230T231002573026Z/junction.jpg) | [Revision 7](../../reports/places_integration/20261230T231540666658Z/junction.jpg) |
| Overhead | [Revision 6](../../reports/places_integration/20261230T231002573026Z/access.jpg) | [Revision 7](../../reports/places_integration/20261230T231540666658Z/access.jpg) |

The road and overhead views show a continuous track through the gate.
The close-up shows the two wheel tracks flaring into the pavement between
the existing sidewalk sections. The grass band across the drive is gone.
The game HUD and the number of loaded cells varied between captures.

All three lanes reached asphalt at 40 m. The installed reload needed
11 survey attempts totalling 3,940 µs while structure data loaded.
This came close to the limit of 12 retries. A slower load could still
produce a missing connection warning. The cover mask tested 3,013
candidates and flagged 319 in 510 µs. Hits count candidates before other
exclusions. The check found no wild plants rooted in the tested lane
and 40 beside it.

| Installed version | Plant batches | Setup µs | Worker µs | Longest callback µs | Peak bytes |
|---|---:|---:|---:|---:|---:|
| 6 | 70 | 228 | 7,325 | 522 | 1,000,760,046 |
| 7 | 120 | 2,142 | 14,145 | 438 | 998,470,758 |

These figures describe the work observed on each visit. Worker scheduling
and plant batch counts can vary. The two captured reloads cannot establish
a frame time improvement or rule out a regression. The scope was the
driveway, visual continuity and access on foot.

The installed and preview runtime files matched byte for byte. The map
preview, 29 markers, 6,966 roads, 238 attachments and the local tree and
planting populations remained consistent with the earlier checks.
The Places suite passed 154 tests, the launch policy passed three tests
and the startup index and generated Places files checked out. The family
used 41.49 MiB of reports and 572.2 MiB of private space.
