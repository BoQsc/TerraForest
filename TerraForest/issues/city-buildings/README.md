# City building proposals

The 31 December preservation checkpoint includes the atrium review sources
and their original measurements. Earlier instructions to keep drafts local
describe their status at review time. The drafts remain outside the playable
catalogue. Visual approval, populated traversal and cost comparisons are open.

- Status: Installed. The 2026-12-28 visual review reopens the designs.
- Updated 2026-12-28. R1 geometry from `643e33d9`. Integration follows `e2d0e548`.
- User review: S1, P1, H1, R1, F1 and A3 approved 2026-10-28. Generated-site appearance remains unapproved.
- Scope: Six additional medium/large designs in newly generated larger settlements. Existing approved houses and player saves remain intact.

## Current catalog review, 2026-12-28

[15 current buildings and their entrances](current.html) on the same daylight
stage, including interior and detail views for the six city buildings.
Godot 4.7.2 Forward+, 1920 × 1080, 1280 × 720 JPEG previews. These are
isolated catalog placements. No world was opened and no design changed.
The general building uses may still work. The user wants to review each building
individually, starting with what is worth keeping. For future revisions show
the current design first, then compare the same angles side by side. Keep concept
art distinct from a playable revision.

| Gallery number | User feedback from 28 December |
|---|---|
| 05 Research centre | The plain shape, sparse detailing and concrete are among the weakest results. Reconsider the building form as well as the walls. |
| 02 Factory | Rebuild at a much larger industrial scale. The present three bays and office look toy-like. |
| 03 Medical centre | Full redesign. The dominant wall texture is a particularly poor fit. |
| 12 Church | Keep the close-up quality of the stone. Address its visible repetition. The church should be substantially larger and more detailed. Rework the attached house too. |
| 01 and 15 Warehouses | Redesign both the storage and civic warehouses. |
| 06 Apartments | Current design rejected. The pale upper band is the source of the supplied texture crop. |
| 13 School | Bland and needs a redesign. |
| 14 Town hall | Address visible tiling and investigate missing architectural detail. |
| 07–11 Houses and shops | Reconsider the forms substantially to avoid the toy-town look. |
| 04 Police station | No separate verdict yet. It shares the concrete under review. |

These numbers refer only to this gallery. In particular 12 is Church C1,
distinct from Saint Brigid Cathedral. Historical approvals and saves remain
intact. No replacement prefab is approved.

### 05 Research centre · Concept B selected

The user requires all building prototypes to use the [TerraForest
construction and object systems](modern-palette.md#standard-for-the-wider-building-overhaul).
The standalone B1–B3 images below are retained as art references only.

On 2026-12-28 the user chose **B, Modern pharmaceutical facility** after
reviewing A (historic institute), B and C (expanded historic complex)
alongside the [current building](../../reports/checks/20261228T102702941752Z/research_r1_exterior.jpg).
The selected illustration shows a lower office wing, a taller blue-grey
metal-clad lab wing, a double-height glazed lobby and a windowed bridge
over a service lane. The receiving bay, ventilation screens and roof
exhausts identify the building from the street.

This decision sets the architectural direction. The illustration is a
local design reference, outside the game assets. A future block design
needs a lot and clearance check, working rooms and circulation, and
matched current and proposed views before individual prefab approval.
The installed R1 and player saves remain unchanged.

The [proposed modern construction palette](modern-palette.md) records the
user’s direction to improve common assets across the game. Existing art
needs a quality review before reuse. The [entrance study](modern-palette.md#entrance-scale-study)
compares support sizes, canopy joints and blade spacing. A playable entrance,
furnished window and service view remain open. Selection of B leaves the
component choices open.

### Independent material additions

28 December 2026 · Awaiting review. The user wants to expand the
original TerraForest material family. Give each new surface its own
structure and wear. Do not mix existing textures or put details on an
old material to present it as new. The previous concrete and fixing
combination stayed outside the game. Preserve the existing options.

The [source record](../../reviews/city_buildings/atrium/construction/palette/provenance.json)
contains three separate text-only generations. Each covers one square
metre. All three were inspected in 3 × 3 repeats. The silver travertine
has prominent horizontal beds. Restrict its use or break up long runs
if the metre repeat proves distracting. The petrol ceramic and black
rubber are standalone samples for service walls and landings. Inspect
those in native construction before choosing either for a building.

| Godot view | B6 | Travertine trial |
|---|---|---|
| Reception | [Fibre cement](../../reports/checks/20261228T131135886750Z/reception.jpg) | [Stone at entrance distance](../../reports/checks/20261228T132349027963Z/reception.jpg) |
| Archive door | [Fibre cement](../../reports/checks/20261228T131135886750Z/door.jpg) | [Stone close up](../../reports/checks/20261228T132349027963Z/door.jpg) |

Use the [isolated check](../../reviews/city_buildings/atrium/construction/README.md#independent-material-additions).
The [pinned result](../../reports/checks/20261228T132349027963Z/review.json)
passed 24 checks on the private desktop, using 989,886 bytes of the
existing allowance. The test swaps only the wall and soffit layer.
All other material and model hashes match B6. Mean local brightness
deviation in the [same wall sample](#native-finishes-b5) rises from
4.58 to 11.60. Stone has stronger visible variation in this area.

The two unchanged B6 measurements below come from the [draft](../../reports/checks/20261228T131037920620Z/review.json)
and [full run](../../reports/checks/20261228T131135886750Z/review.json).
All three used the same five camera poses at 1920 × 1080 with 48 warm
frames and 24 stationary samples. The recipe, snapshot, 1,170 cells,
135 objects, collision readiness, draw counts and graphics memory
agree. Median viewport CPU / GPU milliseconds follow.

| View | B6 draft | B6 full | Travertine | Draws / primitives |
|---|---|---|---|---|
| Reception | 0.546 / 4.444 | 0.594 / 4.378 | 0.609 / 4.686 | 391 / 277,287 |
| Archive door | 0.539 / 5.484 | 0.546 / 5.292 | 0.551 / 4.955 | 386 / 352,268 |
| Shelves | 0.563 / 5.966 | 0.615 / 5.437 | 0.591 / 4.679 | 479 / 389,598 |
| Corridor | 0.465 / 6.112 | 0.534 / 5.707 | 0.470 / 4.838 | 417 / 283,594 |
| Edit | 0.532 / 6.242 | 0.573 / 5.745 | 0.443 / 4.761 | 354 / 284,318 |

The new check added 665 net objects and 31,335,360 static bytes with
185,622,793 peak static bytes. Setup took 8.717 s. Placement, bake,
hinge, removal and restore took 9.803, 68.883, 1.590, 47.345 and 62.929 ms.
Reception and hinge timings increased. The other views have mixed results.
Capture counts differ. Keep the trial local pending matched capture,
allocation tracing, hinge and populated travel measurements.

### Pharmaceutical reception B6

28 December 2026 · The user found B6 too far from the original TerraForest
texture style. The user selected the modern
pharmaceutical concept. Brick was an assistant proposal. The existing
TerraForest textures establish the level of surface detail and character
to aim for. B6 takes its materials directly from the reception concept.
Keep B4 and B5 for comparison. No catalog, lighting or model changes.

| Matched view | Existing | Pale B4 | Brick B5 | Facility B6 |
|---|---|---|---|---|
| Reception | [Existing](../../reports/checks/20261228T124306393835Z/reception.jpg) | [B4](../../reports/checks/20261228T124225468928Z/reception.jpg) | [B5](../../reports/checks/20261228T124610769219Z/reception.jpg) | [B6](../../reports/checks/20261228T131135886750Z/reception.jpg) |
| Archive door and stairs | [Existing](../../reports/checks/20261228T124306393835Z/door.jpg) | [B4](../../reports/checks/20261228T124225468928Z/door.jpg) | [B5](../../reports/checks/20261228T124610769219Z/door.jpg) | [B6](../../reports/checks/20261228T131135886750Z/door.jpg) |
| Archive shelves | [Existing](../../reports/checks/20261228T124306393835Z/archive.jpg) | [B4](../../reports/checks/20261228T124225468928Z/archive.jpg) | [B5](../../reports/checks/20261228T124610769219Z/archive.jpg) | [B6](../../reports/checks/20261228T131135886750Z/archive.jpg) |
| Corridor | [Existing](../../reports/checks/20261228T124306393835Z/corridor.jpg) | [B4](../../reports/checks/20261228T124225468928Z/corridor.jpg) | [B5](../../reports/checks/20261228T124610769219Z/corridor.jpg) | [B6](../../reports/checks/20261228T131135886750Z/corridor.jpg) |

B6 uses warm fibre cement with recessed plugs, a mineral resin floor
and steps, folded blue-grey metal, and a laminate skin across the
hinged door. The fine teal stripe is a new wayfinding proposal. The
[texture record](../../reviews/city_buildings/atrium/construction/clinical/provenance.json)
identifies the local Concept B illustration by hash, four ImageGen prompts
and the exact PNGs. The block sources passed visual 3 × 3 repeat inspection.
The wall fasteners recur at one-metre intervals. The top-plate shader
still draws tile joints and the floor has less reflection than the
illustration. Assess the stair edges in shadow and the door band in use.

Using the [B5 sampling areas](#native-finishes-b5), local variation
on wall, stairs, floor and fascia respectively was 3.35 / 3.01 / 3.94 /
3.46 for B4 and 4.58 / 5.10 / 8.23 / 4.40 for B6. The left wall's mean
brightness was 130.1 in B6 versus 186.7 in B4 and 39.1 in B5.
These values describe the renders. User assessment decides acceptance.

#### Native check evidence

The [protected check](../../reviews/city_buildings/atrium/construction/README.md#concept-b-materials)
passed on a private desktop. Each B5 control passed 22 checks. Both B6
runs passed 23 including the door skin binding. The five retained reports
use 2,560,543 bytes. No saves, scratch growth or deletions. The B5 control
after the change loads the same hashes as both earlier controls.

Placement, opening, local removal and restoration used the same prefab,
recipe, 1,170 cells, 135 registered objects and 22,909-byte snapshot
(`c41c4f7d6d48…`). Each placement published 12 chunks, 1,715 block
triangles and 12 collision chunks. Median viewport CPU / GPU milliseconds
at 1920 × 1080 on an RTX 4050 Laptop GPU follow. Each pose has 48 warm
frames and 24 stationary samples. Draw and primitive counts agree.

| Pose | B5 before 1 | B5 before 2 | B6 full | B5 after | Draws | Primitives |
|---|---|---|---|---|---|---|
| Reception | 0.450 / 4.088 | 0.454 / 4.090 | 0.594 / 4.378 | 0.975 / 5.285 | 391 | 277,287 |
| Archive door and stairs | 0.447 / 5.245 | 0.447 / 4.887 | 0.546 / 5.292 | 0.923 / 6.139 | 386 | 352,268 |
| Archive shelves | 0.480 / 4.755 | 0.467 / 4.796 | 0.615 / 5.437 | 0.656 / 5.474 | 479 | 389,598 |
| Corridor | 0.536 / 4.711 | 0.441 / 4.848 | 0.534 / 5.707 | 0.516 / 6.006 | 417 | 283,594 |
| Local edit | 0.615 / 5.380 | 0.525 / 5.024 | 0.573 / 5.745 | 0.625 / 6.264 | 354 | 284,318 |

| Raw result | Setup s | Place / bake ms | Hinge / edit / restore ms | Net static bytes | Peak static bytes |
|---|---|---|---|---|---|
| [B5 before 1](../../reports/checks/20261228T130617257816Z/review.json) | 9.954 | 16.150 / 70.239 | 0.292 / 66.149 / 84.985 | 31,323,984 | 170,279,130 |
| [B5 before 2](../../reports/checks/20261228T130918853689Z/review.json) | 6.057 | 8.009 / 77.263 | 0.285 / 45.200 / 69.012 | 31,323,936 | 170,279,130 |
| [B6 draft](../../reports/checks/20261228T131037920620Z/review.json) | 10.303 | 7.051 / 61.241 | 0.233 / 42.621 / 66.409 | 31,333,900 | 193,389,541 |
| [B6 full](../../reports/checks/20261228T131135886750Z/review.json) | 7.533 | 14.944 / 76.009 | 0.264 / 59.434 / 83.567 | 31,333,772 | 182,330,157 |
| [B5 after](../../reports/checks/20261228T131341231826Z/review.json) | 9.013 | 18.473 / 107.170 | 0.256 / 61.825 / 93.650 | 31,331,376 | 171,575,045 |

All five checks added 665 net objects and reported 471,414,784 texture
bytes, 49,400,788 buffer bytes and 49,400,920 buffer bytes after edits.
B6 GPU times exceed both initial controls. The following B5 control was
slower again. The controls skip JPEG output while B6 captures four
images. The peak and timing differences need matched capture and
allocation measurements. Keep this trial local and uncommitted pending
review, per-building selection, populated travel and gameplay checks.

### Native finishes B5

28 December 2026 · The user prefers the existing TerraForest finishes.
They feel more detailed, less flat and more characteristic of the world.
Use them as the visual reference for future trials. B5 remains unapproved.
The same [native reception](#native-reception-b4)
uses three palettes. Existing means the installed block textures on the
review prefab. Previous is the pale B4 palette. B5 uses dark fired brick,
burnished aggregate, graphite zinc and smoked oak. The oak also replaces
the hinged door veneer. The lighting, camera poses, models, block shapes
and shelf finishes stay fixed. Open the full-size Godot captures below.

| View | Existing TerraForest | Previous B4 | New B5 |
|---|---|---|---|
| Reception | [Existing](../../reports/checks/20261228T124306393835Z/reception.jpg) | [Previous](../../reports/checks/20261228T124225468928Z/reception.jpg) | [New](../../reports/checks/20261228T124610769219Z/reception.jpg) |
| Archive door and stairs | [Existing](../../reports/checks/20261228T124306393835Z/door.jpg) | [Previous](../../reports/checks/20261228T124225468928Z/door.jpg) | [New](../../reports/checks/20261228T124610769219Z/door.jpg) |
| Archive shelves | [Existing](../../reports/checks/20261228T124306393835Z/archive.jpg) | [Previous](../../reports/checks/20261228T124225468928Z/archive.jpg) | [New](../../reports/checks/20261228T124610769219Z/archive.jpg) |
| Corridor | [Existing](../../reports/checks/20261228T124306393835Z/corridor.jpg) | [Previous](../../reports/checks/20261228T124225468928Z/corridor.jpg) | [New](../../reports/checks/20261228T124610769219Z/corridor.jpg) |

B5 comes close to the existing average brightness, yet loses much of
the local contrast in mortar edges, individual bricks and aggregate.
The existing panel seams and scattered oxidation also remain visible at
reception distance. A future trial should keep those material cues and
show maintenance through intact joints, clean fittings and selective repair.

In the matched 1920 × 1080 reception JPEGs, mean local brightness deviation
for existing / B5 was 9.67 / 5.13 on brick, 7.29 / 2.94 on stairs,
11.58 / 4.50 on the floor and 9.16 / 5.04 on metal. Measure the population
standard deviation of 0.299 R + 0.587 G + 0.114 B in each non-overlapping
8 × 8 pixel square, then average the results. The respective (x, y, width,
height) regions are (248, 370, 160, 240), (1380, 320, 192, 320),
(464, 940, 640, 112) and (646, 134, 416, 64). This measures visible variation
in these renders. It cannot distinguish material detail from noise.

The [four original albedos](../../reviews/city_buildings/atrium/construction/finishes/provenance.json)
include the source prompts and hashes. The brick repeat follows eight full
courses at grout centres. A 3 × 3 repeat check showed no split course.
The brick colour pattern and oak grain still repeat. Check the upper
stair edges in deep shade before accepting the contrast.

For a brightness check, resample the reception JPEGs in grayscale to
1280 × 720 with Lanczos. Mean values on a 0–255 scale for existing,
previous and new respectively were 42.9 / 186.7 / 39.1 on the left wall
(160,246 to 281,347), 84.2 / 121.7 / 76.1 on the floor (302,625 to
761,697) and 227.2 / 227.3 / 227.3 on the countertop (364,420 to 528,428).
These are display values with exclusive end coordinates.

Follow the [protected runner instructions](../../reviews/city_buildings/atrium/construction/README.md#three-way-finish-comparison)
under the [approved limit](../../docs/DEVELOPMENT_RETENTION.md#city-building-review-2026-12-28).
All five private desktop runs passed 22 checks. The receipts and evidence
are pinned and total 6,215,624 bytes. No player saves or scratch outputs.
The same 1,170 cells and 135 registered placements produced matching
recipes and 22,909-byte snapshots (`c41c4f7d6d48…`). Each placement
published 12 mesh chunks and 1,715 block triangles, with 12 collision
chunks ready. All five poses include 48 warm frames and 24 stationary
samples at 1920 × 1080 on an RTX 4050 Laptop GPU. Median viewport CPU /
GPU milliseconds follow. Draw and primitive counts agree in each row.

| View | B4 control 1 | B4 control 2 | Existing | B5 final | Draws | Primitives |
|---|---|---|---|---|---|---|
| Reception | 0.700 / 4.690 | 0.640 / 4.928 | 0.558 / 5.113 | 0.614 / 4.688 | 391 | 277,287 |
| Archive door and stairs | 0.692 / 6.072 | 0.637 / 6.020 | 0.587 / 5.991 | 0.561 / 5.701 | 386 | 352,268 |
| Archive shelves | 0.704 / 5.123 | 0.710 / 5.718 | 0.607 / 5.639 | 0.887 / 5.299 | 479 | 389,598 |
| Corridor | 0.794 / 5.381 | 0.541 / 5.877 | 0.532 / 5.956 | 0.524 / 5.823 | 417 | 283,594 |
| Local edit | 0.653 / 5.503 | 0.560 / 5.765 | 0.563 / 5.968 | 0.546 / 5.872 | 354 | 284,318 |

| Check and raw data | Setup s | Place / bake ms | Hinge / edit / restore ms | Net objects | Net static bytes | Peak static bytes |
|---|---|---|---|---|---|---|
| [B4 control 1](../../reports/checks/20261228T124137999596Z/review.json) | 19.498 | 10.432 / 99.346 | 0.471 / 72.469 / 112.624 | 665 | 31,322,692 | 171,751,437 |
| [B4 control 2](../../reports/checks/20261228T124225468928Z/review.json) | 8.477 | 13.316 / 78.662 | 0.310 / 53.700 / 76.748 | 665 | 31,324,780 | 177,349,800 |
| [Existing](../../reports/checks/20261228T124306393835Z/review.json) | 7.075 | 13.305 / 85.927 | 0.291 / 49.371 / 77.725 | 664 | 31,321,744 | 177,346,752 |
| [B5 draft](../../reports/checks/20261228T124400117388Z/review.json) | 11.924 | 7.230 / 67.875 | 4.110 / 57.973 / 82.402 | 665 | 31,326,104 | 188,410,344 |
| [B5 final](../../reports/checks/20261228T124610769219Z/review.json) | 14.914 | 14.890 / 97.788 | 0.234 / 55.113 / 88.506 | 665 | 31,325,848 | 177,350,832 |

B4 and B5 used 471,414,784 texture bytes against 465,811,456 for stock.
Buffer use stayed at 49,400,788 bytes and rose to 49,400,920 in the edit
pose. The first control skipped JPEG output. The draft downsampled its
captures. Net objects and static bytes do not measure allocation churn.
The archive CPU median exceeded both B4 controls, setup varied and the
draft hinge took 4.110 ms. Repeat these measurements with allocation
tracing and populated travel before enabling or committing. Keep this
review local. The four slots affect the entire isolated world. No shared
defaults, streaming or catalog selection changed.

### Native reception B4

28 December 2026 · Awaiting review. The [construction kit](../../reviews/city_buildings/atrium/construction/README.md)
places [one NativeBlockPrefab](../../reviews/city_buildings/atrium/construction/atrium.tres)
with 1,170 editable cells and 135 native model placements. It uses
existing block shapes, 21 office pack models and a new hinged door.
The [pack](../../reviews/city_buildings/atrium/construction/office/pack.json)
and [door definition](../../reviews/city_buildings/atrium/construction/office/office.object.json)
register in the isolated process. The proposed texture set changes
the four base material layers across the whole test world. Recipes,
editability, collision and object identities stay the same between sets.

| Native view | Evidence |
|---|---|
| Reception | [Stock block finishes](../../reports/checks/20261228T122520848812Z/reception.jpg) and [proposed finishes](../../reports/checks/20261228T122611514224Z/reception.jpg) on the same structure |
| Local edits | [Before](../../reports/checks/20261228T122611514224Z/door.jpg) and [after](../../reports/checks/20261228T122611514224Z/edit.jpg) opening the leaf and removing a stair cell, a wall cell and a bookcase |
| Registered furniture | [Archive and files](../../reports/checks/20261228T122611514224Z/archive.jpg) |
| Door assembly | [Corridor and stair rail](../../reports/checks/20261228T122611514224Z/corridor.jpg) |

The two installed R1 controls ([first](../../reports/checks/20261228T121214824438Z/review.json),
[second](../../reports/checks/20261228T121359852350Z/review.json)) restored identical
snapshots with 2,757 cells and 86 attachments. The R1 camera coordinates
differ from B4 so no visual performance comparison is inferred.
The [first B4 attempt](../../reports/checks/20261228T121615544334Z/console.log) failed
native overlap validation. The 3 m ceiling reserved the same cells as
furniture and glazing. The [next placement](../../reports/checks/20261228T121753537378Z/reception.jpg)
raised the office level to 4 m. The [later draft](../../reports/checks/20261228T122004869898Z/reception.jpg)
adds a front door, opens the side glazing, changes the surface set
and gives the edit test the exact door camera.

The two stock runs ([first](../../reports/checks/20261228T122340813614Z/review.json),
[second](../../reports/checks/20261228T122520848812Z/review.json)) and the
[final check](../../reports/checks/20261228T122611514224Z/review.json) use the
same five poses, 48 warm frames and 24 stationary samples at 1920 × 1080.
They produced matching construction costs and the same 22,909-byte
structure snapshot. Native occupancy probes verify the tread and wall
before and after removal and after restoration. The hinge closes exactly.
The shelf placement returns with its original ID. No player save opened.
Median viewport CPU / GPU milliseconds on the RTX 4050 Laptop GPU follow.

| Camera | Stock 1 | Stock 2 | Modern finishes | Draws | Primitives |
|---|---|---|---|---|---|
| Reception | 0.617 / 5.277 | 0.584 / 4.695 | 0.655 / 5.392 | 391 | 277,287 |
| Archive door | 0.740 / 5.911 | 0.587 / 6.050 | 0.544 / 5.370 | 386 | 352,268 |
| Bookcases | 0.962 / 5.317 | 0.637 / 5.290 | 0.607 / 4.793 | 479 | 389,598 |
| Corridor | 0.542 / 5.801 | 0.501 / 5.993 | 0.431 / 5.226 | 417 | 283,594 |
| After edits | 0.581 / 5.579 | 0.585 / 5.816 | 0.510 / 5.880 | 354 | 284,318 |

In the same order, setup took 11118.350 / 8692.138 / 14205.469 ms.
Placement took 15.867 / 8.591 / 13.215 ms, block publication
79.137 / 77.264 / 78.397 ms and the local edit including the flush
60.641 / 65.999 / 39.156 ms. Peak static memory was 190,497,953 / 187,828,246 / 176,822,302
bytes. Net static memory was 39,704,514 / 31,314,108 / 31,318,536 bytes, with
664 / 664 / 665 net live objects. Texture memory was
465,811,456 / 465,811,456 / 471,414,784 bytes.
The measured hinge calls took 4290.509 / 0.326 / 0.269 ms.
The first stock run had a long stall which the second did not reproduce.
No performance clearance. All eight [isolated receipts](../../reports/checks/20261228T122611514224Z/run.json)
used private desktops, totaling 4,283,059 report bytes.

Keep the trials local and uncommitted. Approval needs review of the
steeper native staircase, repeated wall texture and furniture. The
files are part of the shelf models. The front entrance is a single
leaf. This is a reception slice. Before adoption resolve the hinge
outlier, profile allocation traffic and moving views, integrate a
compatible material selector and test normal pack activation, traversal,
storage interactions, support loss, damage and save reload in a settlement.

### Godot entrance and reception

28 December 2026 · Awaiting visual review. Two cameras in the same
[Godot scene](../../reviews/city_buildings/atrium/atrium.tscn) show
the exterior and the counter just inside. The reception drawing determines
the side of the stair because the concept views disagree. The building
outside the camera views is partial scenery. The glass, finishes, doors,
light fittings and furniture are visual studies only.

| Subject | R1 catalog reference | Concept B built in Godot |
|---|---|---|
| Entrance | [Arrival](../../reports/checks/20261228T102702941752Z/research_r1_arrival.jpg) | [Canopy and glazing at 1.65 m](../../reports/checks/20261228T111732893266Z/entrance.jpg) |
| Reception | [Existing interior](../../reports/checks/20261228T102702941752Z/research_r1_interior.jpg) | [Desk and stair at 1.53 m](../../reports/checks/20261228T111732893266Z/reception.jpg) |

R1 and the study have different footprints, cameras and lighting. The
separate local concept gallery pairs each Godot frame with the original
illustration. No reference pixels were used in the scene. The
[asset record](../../reviews/city_buildings/atrium/provenance.json)
identifies both design references and the four ImageGen originals.
Inspection of 3 × 3 repeats showed low contrast across edges, with a
visible cloudy repeat on the paving. Wall seams and fasteners are modelled.
Review the clean base, daylight, reflections, sparse plants, seating and
stair rail clearances before approving modular parts. The longer illuminated
passage in the concept is unresolved.

Rebuild the editable scene from the project directory with
`py -3 -B reviews/city_buildings/atrium/atrium.py`. The
[offline kit](../../reviews/city_buildings/atrium/kit.py) groups transforms
by finish and profile. The 18 canopy panels and 12 post sections are
separate authored instances. No new native block IDs or appearances.
Run only subject to the [storage allowance](../../docs/DEVELOPMENT_RETENTION.md#city-building-review-2026-12-28).

```powershell
py -3 -B tools/run_godot_check.py city_redesign --isolated-render --timeout 105 --require "CITY_REDESIGN checks=" -- --city-entrance
```

[Private desktop receipt](../../reports/checks/20261228T111732893266Z/run.json)
and [24-frame samples per view](../../reports/checks/20261228T111732893266Z/review.json).
Godot 4.7.2 Forward+, 1920 × 1080 on RTX 4050 Laptop, 9,925 instances
in 18 batches including distant foliage. Median viewport CPU/GPU times
were 0.732/7.787 ms outside and 0.712/9.274 ms inside. The frame monitors
reported 180/194 draws and 14,395,920/14,767,068 primitives. Setup took
578,323 µs. Net live objects grew by 114 and static memory by 14,048,876
bytes, with a 239,308,740-byte process static peak. The floor uses a
separate reflected view on camera changes, outside steady samples. This
fixture is expensive. The earlier R1 controls used a different renderer
workload and cannot establish cost parity. Total allocator traffic, moving
views, play and publication still require matched tests.

Preserve the [initial script error](../../reports/checks/20261228T110945647948Z/console.log)
and earlier drafts. [First pass](../../reports/checks/20261228T111013053748Z/entrance.jpg)
had bright light discs on glass. [Second pass](../../reports/checks/20261228T111234835846Z/reception.jpg)
left a flat floor and an obstructed stair. Both logged texture handle
warnings at shutdown. [Third pass](../../reports/checks/20261228T111537698180Z/reception.jpg)
cleared the warnings. The fourth pass adds a reflected floor, repositions
the stair and opens more of the view below the bridge. All five receipts
confirm private desktops. No defaults, world data or catalog slots changed.

### Second Godot study

28 December 2026 · Awaiting review. B2 explores PS3-era object detail
through physical edges, believable supports, local wear, shadows and
material variation. It runs in Godot 4.7.2 Forward+ on a PC. The two
earlier illustrations remain outside the project. The local comparison
viewer uses the reception illustration again as a labelled desk crop.

| Subject | Previous Godot | Revised Godot |
|---|---|---|
| Entrance | [Original arrival](../../reports/checks/20261228T111732893266Z/entrance.jpg) | [Tree reflections, wall panels and passage](../../reports/checks/20261228T113932843850Z/entrance.jpg) |
| Reception | [Original interior](../../reports/checks/20261228T111732893266Z/reception.jpg) | [Woven seats, railing, planted recess and reflected light](../../reports/checks/20261228T113932843850Z/reception.jpg) |
| Desk | [First model, new 1280 × 720 close-up](../../reports/checks/20261228T112642864251Z/counter.jpg) | [Trays, monitor stands, phone, mug and visitor form](../../reports/checks/20261228T113932843850Z/counter.jpg) |

The [source models](../../reviews/city_buildings/atrium/detail/products.py)
use the first kit with a second material set. See the [10 new original
maps and prompts](../../reviews/city_buildings/atrium/detail/provenance.json)
and [four retained originals](../../reviews/city_buildings/atrium/provenance.json).
All textures used the built-in ImageGen tool, with mipmaps and 512 px
normalization in memory. The 3 × 3 inspection showed repeated clouds
on the mineral tile and some directionality on the fabric. The wood
has visible edge differences. Inspect these in longer runs before reuse.
The rendered lobby uses selected contact falloffs around fixed props and
two reflected views updated on camera changes. Moving objects would
require new handling. The right service lane is still shorter in view
than the concept. Office shelving repeats, and glass, shadows, rail ends
and plant silhouettes still need visual approval. No gameplay changes.

Reproduce in the project directory subject to the [storage limits](../../docs/DEVELOPMENT_RETENTION.md#city-building-review-2026-12-28).
Omit `--detail` from the author command to rebuild the unchanged original.
Replace `--city-study` with `--city-study-control` for the first model
or `--city-study-draft` for the three smaller JPEGs.

```powershell
py -3 -B reviews/city_buildings/atrium/atrium.py --detail
py -3 -B tools/run_godot_check.py city_redesign --isolated-render --timeout 105 --require "CITY_REDESIGN checks=" -- --city-study
```

The [first](../../reports/checks/20261228T112642864251Z/review.json)
and [second](../../reports/checks/20261228T112743224127Z/review.json)
controls have identical counter pixels and scene hashes. The
[revised samples](../../reports/checks/20261228T113932843850Z/review.json)
use the same three camera poses, 48 warm frames and 24 stationary
samples per pose. All three used the 1920 × 1080 viewport. Median
CPU/GPU render times below are in milliseconds. Art, light and geometry
workloads intentionally differ.

| Camera | Control 1 | Control 2 | B2 | Draw calls, first to B2 | Primitives, first to B2 |
|---|---|---|---|---|---|
| Entrance | 0.692 / 7.821 | 0.537 / 7.522 | 0.351 / 6.639 | 180 → 89 | 14,395,920 → 1,686,230 |
| Reception | 0.567 / 9.069 | 0.506 / 8.554 | 0.359 / 7.232 | 194 → 120 | 14,767,068 → 2,219,316 |
| Counter | 0.613 / 8.396 | 0.480 / 9.663 | 0.344 / 6.713 | 182 → 91 | 14,512,056 → 1,887,598 |

Instances changed from 9,925 in 18 batches to 8,046 in 29 batches.
Setup increased from 548–579 ms to 1,177 ms. Net live objects rose
from 114 to 180. Peak static memory was 251,554,963 / 251,555,075 /
246,435,678 bytes. Texture memory rose from 386,258,944 to 412,561,408
bytes and buffers from 44,212,724 to 46,272,504 bytes. Stationary
samples exclude reflection updates on camera changes. Measure allocator
traffic, cold load, travel and downstream costs before any integration.
Keep this mixed result local and uncommitted.

The [first draft](../../reports/checks/20261228T113300769840Z/entrance.jpg)
obscured the door with a tree. The [second](../../reports/checks/20261228T113558439204Z/reception.jpg)
exposed glare on the canopy and handrails. The [third](../../reports/checks/20261228T113822006743Z/counter.jpg)
preceded the final props and binder details. All six
[isolated checks](../../reports/checks/20261228T113932843850Z/run.json) passed
on private desktops with 3,064,623 bytes of retained reports in total.

### Door and archive study

28 December 2026 · B3, local and awaiting visual review. The highlighted
areas in B2 had a solid patch in place of each window, a simple lever,
blank cabinets and flat file labels. The [new models](../../reviews/city_buildings/atrium/joinery/fittings.py)
use openings in the walls and leaves, glass and seals, closers, return
handles, cylinder locks, readers, room plates and hinges on five doors.
The two-door cabinet has formed vents, separate pulls, lock and label
holders. Nine cases share shelf parts and two file meshes. The three
archive cases use curved cloth spines with metal-rimmed openings and
individual inserts. The other six cases use lighter background files.
See the [nine original textures, prompts and UV layouts](../../reviews/city_buildings/atrium/joinery/provenance.json)
and the [surface shader](../../reviews/city_buildings/atrium/joinery/finish.gdshader).
The comparison viewer uses labelled crops of the single reception
illustration. Hardware and internal room assignments were art decisions.
The glazing shows shallow room interiors. The doors remain static.

| Matched 1920 × 1080 camera | B2 | B3 |
|---|---|---|
| Reception | [Previous](../../reports/checks/20261228T113932843850Z/reception.jpg) | [Revised](../../reports/checks/20261228T120023407790Z/reception.jpg) |
| Archive door | [Previous](../../reports/checks/20261228T114957650542Z/door.jpg) | [Revised](../../reports/checks/20261228T120023407790Z/door.jpg) |
| Door hardware | [Previous](../../reports/checks/20261228T114957650542Z/lever.jpg) | [Revised](../../reports/checks/20261228T120023407790Z/lever.jpg) |
| Corridor doors | [Previous](../../reports/checks/20261228T114957650542Z/corridor.jpg) | [Revised](../../reports/checks/20261228T120023407790Z/corridor.jpg) |
| Records cabinet | [Previous](../../reports/checks/20261228T114957650542Z/cabinet.jpg) | [Revised](../../reports/checks/20261228T120023407790Z/cabinet.jpg) |
| Archive shelving | [Previous](../../reports/checks/20261228T114957650542Z/shelves.jpg) | [Revised](../../reports/checks/20261228T120023407790Z/shelves.jpg) |
| Lever-arch files | [Previous](../../reports/checks/20261228T114957650542Z/binders.jpg) | [Revised](../../reports/checks/20261228T120023407790Z/binders.jpg) |

Rebuild from the project directory and run only within the
[review budget](../../docs/DEVELOPMENT_RETENTION.md#city-building-review-2026-12-28).
Substitute `--city-object-noise` and `--city-object-before` for the
two B2 checks. The second captures all six close-ups. The earlier B2
reception screenshot matches the same scene hashes and camera.

```powershell
py -3 -B reviews/city_buildings/atrium/atrium.py --joinery
py -3 -B tools/run_godot_check.py city_redesign --isolated-render --timeout 105 --require "CITY_REDESIGN checks=" -- --city-object
```

[Control one](../../reports/checks/20261228T114924372391Z/review.json),
[control two](../../reports/checks/20261228T114957650542Z/review.json)
and [final samples](../../reports/checks/20261228T120023407790Z/review.json)
used seven identical poses, 48 warm frames and 24 stationary samples at
each pose in Godot 4.7.2 Forward+ on an RTX 4050 Laptop GPU. Median
viewport render CPU / GPU milliseconds follow. Draw and primitive
counts include other work in the scene.

| Camera | B2 first | B2 second | B3 | Draws B2 → B3 | Primitives B2 → B3 |
|---|---|---|---|---|---|
| Reception | 0.356 / 7.368 | 0.400 / 6.734 | 0.392 / 7.263 | 120 → 276 | 2,219,316 → 2,104,642 |
| Archive door | 0.332 / 6.811 | 0.295 / 7.181 | 0.390 / 7.450 | 116 → 281 | 2,218,220 → 2,121,328 |
| Door hardware | 0.341 / 5.382 | 0.372 / 5.861 | 0.403 / 6.769 | 111 → 275 | 2,238,476 → 2,136,936 |
| Corridor doors | 0.322 / 6.413 | 0.340 / 6.093 | 0.415 / 6.678 | 112 → 262 | 2,243,014 → 1,953,676 |
| Records cabinet | 0.302 / 7.644 | 0.395 / 7.476 | 0.445 / 7.806 | 117 → 283 | 2,229,236 → 2,132,716 |
| Archive shelving | 0.309 / 5.628 | 0.406 / 5.646 | 0.500 / 7.051 | 115 → 283 | 2,228,048 → 2,132,440 |
| Lever-arch files | 0.328 / 4.962 | 0.392 / 5.627 | 0.397 / 6.124 | 111 → 273 | 2,227,462 → 2,125,178 |

The [first draft](../../reports/checks/20261228T115804626897Z/corridor.jpg)
repeated the same grain and archive boxes behind office doors.
[Draft measurements](../../reports/checks/20261228T115804626897Z/review.json)
showed 602,000 instanced fixture triangles and 8.986 ms reception GPU.
The final uses different grain orientations and room details. Background
files have simpler geometry, and stationery uses contact shading without
casting dynamic shadows. The fixtures now use 278,228 instanced triangles
from 17,120 unique triangles, 12 models, 46 surfaces and 676 placements.
The surroundings use 5,901 parts in 31 batches versus 8,046 in 29 for
the entire B2 study. All three scenes and the mesh archive rebuilt
byte-identically. All four checks passed on private desktops and retained
6,640,610 bytes of reports. The [last receipt](../../reports/checks/20261228T120023407790Z/run.json)
records storage and isolation.

Setup times were 1,288 / 1,095 / 1,890 ms for the controls and final.
Net live objects were 177 / 177 / 245. Net static allocations were
13,600,011 / 13,603,139 / 15,481,817 bytes and peak static memory was
243,542,305 / 246,199,166 / 251,914,780 bytes. Texture memory increased
from 402,403,328 to 424,090,112 bytes and buffers from 38,196,760 to
38,946,680. Reception GPU time is within the two controls. The closer
views, increased draw calls, setup and memory costs block adoption.
Keep this uncommitted visual fixture separate from the playable catalog.
Review the warm oak against the darker concept, repeated label designs
and the bright reflection on the cabinet partition. Before integration,
reduce material submissions, measure allocation traffic and moving-camera
reflection costs, and verify interaction, collision, saves and restoration
on an actual populated site.

### Material findings

The supplied 333 × 46 crop matches the [apartment roof band](../../reports/checks/20261228T102702941752Z/apartments_a3_exterior.jpg)
at pixel (396, 122) within one 8-bit value per channel. Both front rows at
heights 16 and 17 use [TerraForest concrete](../../addons/structures/textures/terraforest/concrete_albedo.png).
The [default set](../../project.godot) and [renderer](../../addons/structures/native/block_world.cpp)
resolve material 2 to that file. All six city prefabs use it. It accounts
for 2,312 of 2,368 medical centre cells and 2,090 of 2,757 research centre
cells, including floors and interior partitions. These are counts of blocks,
not visible surface area. Avoid it on broad proposed facades and retain the
old material for saves and construction choices.

The [church entrance](../../reports/checks/20261228T102848469408Z/church_c1_arrival.jpg)
uses coursed limestone. The [town hall](../../reports/checks/20261228T102848469408Z/town_hall_t1_exterior.jpg)
uses weathered plaster on its main front wall above a limestone base.
Both repeat every projected metre. The [stone](../../reports/building_expansion/materials_1797144049_246/coursed_limestone_repeat.png)
and [plaster](../../reports/building_expansion/materials_1797144049_246/weathered_plaster_repeat.png)
inspection sheets match the current runtime tiles. Mortar and dark patches
recur regularly. Mean absolute RGB differences across the left/right wrap
are 21.62 for stone and 15.57 for plaster, versus median internal column
differences of 16.82 and 12.82 on a 0–255 scale. Check edge continuity and
recognizable repeats separately, at arm’s length and across a street.
These diagnostics alone do not establish the cause of every visible seam.

Use `py -3 -B tools/run_godot_check.py city_redesign --isolated-render --require "CITY_REDESIGN checks=" -- --city-reference-views`
or substitute `--city-neighbours` for the other nine. The
[city](../../reports/checks/20261228T102702941752Z/review.json) and
[neighbour](../../reports/checks/20261228T102848469408Z/review.json)
receipts contain the prefab and image hashes. The
[first reference](../../reports/checks/20261228T102401085300Z/review.json)
omits image readback. The city runs preceded the separate neighbour mode.
Each future proposal needs the same camera views, engineering checks and
individual review before consideration for ordinary play.

## Designs

| ID | Building | Main footprint | Layout | Native cells |
| --- | --- | --- | --- | ---: |
| S1 | Storage warehouse | 18 × 27 m | Two loading bays, high storage hall, receiving office, shelves/chests | 1,982 |
| P1 | Police station | 27 × 19 m | Two-storey station, reception, interview/holding room, attached vehicle garage | 1,972 |
| H1 | Medical centre | 25 × 25 m L-plan | Two storeys, waiting area, consultation/treatment rooms, ward, rear stair wing | 2,360 |
| R1 | Pharmaceutical research | 23 × 23 m including annex | Three storeys, separated bench rooms, sample/archive storage, service annex | 2,748 |
| F1 | Factory | 35 × 29 m overall | Three production/loading bays, two-storey dispatch office, separate chimney | 3,501 |
| A3 | Apartments | 23 × 19 m plus balconies | Four storeys, sixteen compact studio layouts, common stairs, six balconies | 3,903 |

Footprints describe the main building envelope, not the future lot requirement.
Canopies, balconies, roof overhangs and a three-metre clearance are included in
each prefab's actual bounds/`lot_clearance`. Furniture is provisional existing
table/chair/shelf/chest models and grid-built bed platforms. These are architecture
proposals, not implemented medicine, research, manufacturing, policing or apartment
simulation. The industrial bays are deliberately open, not working roller shutters.

## Review images

Actual 1920×1080 Godot renders from the R1 isolated architecture stage, not a
generated world/seed. Same daylight and material settings; framing changes with
building size. The flat green stage and floating labels are review aids, not
proposed city terrain, roadside strips or persistent building components.
Current exteriors and floor cutaways were inspected and approved by the user on
2026-10-28. Original pixels and hashes are retained in `images/manifest.json`.

### S1 / Warehouse
![S1 exterior](images/storage_s1_0.png)
[Ground-floor cutaway](images/storage_s1_2.png): receiving office and storage aisles.

### P1 / Police
![P1 exterior](images/police_p1_0.png)
[Ground-floor cutaway](images/police_p1_2.png): station separated from the garage.

### H1 / Medical centre
![H1 exterior](images/medical_h1_0.png)
[Ground-floor cutaway](images/medical_h1_2.png): waiting space, treatment rooms and rear stair wing.

### R1 / Research centre
![R1 exterior](images/research_r1_0.png)
[Ground-floor cutaway](images/research_r1_2.png): lab bench rooms, circulation and service annex.

### F1 / Factory
![F1 exterior](images/factory_f1_0.png)
[Ground-floor cutaway](images/factory_f1_2.png) · [Production hall](images/factory_f1_3.png).

### A3 / Apartments
![A3 exterior](images/apartments_a3_0.png)
[Ground-floor cutaway](images/apartments_a3_2.png) · [Fourth-floor cutaway](images/apartments_a3_floor_4.png).

### Rejected internal draft
![Rejected early P1 floor gaps](images/rejected_police_floor_gaps.png)
Earlier uncommitted draft, same stage/camera. Thin floor cells mistakenly replaced
perimeter wall cells and left horizontal facade gaps. Corrected by closing the
floor perimeter, not by adding a cosmetic facade mesh. This image is not a candidate.

[Rejected factory valley](images/rejected_factory_valley.png): the earlier overlapping
gable modules left a visible strip of sky. Separate adjacent nine-cell bays now
meet without overwriting each other's slope cells. The archive retains both views.

## Implementation and checks

- [Offline recipes](../../reviews/city_buildings/recipes.gd) bake six native resources under `reviews/city_buildings/baked/`. No authoring loop runs during normal gameplay.
- Fabric, roof slopes, floor slabs, stairs, balconies and chimney remain individual native grid cells. Furniture, windows and doors use existing native model collections.
- Uses existing chunk baking, cache, geometry LOD, collision and combined block/model persistence. No new renderer or per-block scene nodes. Integration adds native access-path planning and sidewalk cutouts.
- [Review viewer](../../reviews/city_buildings/viewer.gd) loads one prefab at a time; exterior/rear/interior and per-floor cutaway views, door toggle, orbit/zoom. Cutaway changes restore exactly. No mouse capture, cursor warp, save loading or world regeneration.
- [Tests](../../tests/city_buildings.gd) compare every baked record/model, native publication, byte-identical combined persistence, independent top-block destruction, facade closure, roof seams, both directions through every door, all stair flights, their return landings and loading-bay walking routes.
- Corrected draft issues: overlapping windows at door cuts, inward double-door hinge obstruction, shelves intersecting beds, floor perimeter gaps, and overlapping gable modules leaving open valleys. Roof tests also require a solid vertical wall at intentional annex roof-height changes.
- [Rendered checks](../../reports/checks/20261028T143542520020Z/run.json): 86 assertions, zero diagnostics; 32 exterior/rear/interior/per-floor images in `reports/city_buildings_r1_release_images/`.
- [Final full regression](../../reports/checks/20261028T144026493626Z/run.json): 247 assertions, zero failures or runtime diagnostics. [Factory roof/route check](../../reports/checks/20261028T143706719072Z/run.json): 22 assertions, zero diagnostics.
- Launcher dry-run and actual headless `--city` startup pass. Godot generated the three new script UIDs. Its editor import retained existing nested-ZombieLab/archived-ramp duplicate-UID warnings in `reports/city_buildings_uid_import.log`; these are outside the city prefab work.
- Earlier failures retained: [doors/furniture](../../reports/checks/20261028T141611436888Z/run.json), [attachment isolation](../../reports/checks/20261028T141817060199Z/run.json), and [roof test initially rejecting a solid stepped annex junction](../../reports/checks/20261028T143303901161Z/run.json). Images exposed additional defects after basic engineering checks; passing checks alone is not design approval.

## Generated-world integration

- Production assets under `addons/structures/prefabs/city_*.tres` preserve every approved cell/model. Only approval/site metadata changes. `city_catalog.gd` adds industrial, civic/research and medical/residential pairs to the second district of larger settlements.
- Native full-envelope/apron surveys retain 2 m fill / 3 m cut. Separate pedestrian paths and six five-metre loading/garage approaches are baked during generation. Native paving omits both plate cells and terrain beds at access crossings; trusted plate shapes are unchanged.
- A bounded eastern-half fallback fixes the reproduced maximum inland seed-1703 fit failure. Nine districts now contain 86 buildings, including 18 city buildings. Default one-district villages and existing saves are unchanged.
- [Plan regression](../../reports/checks/20261028T154736525012Z/run.json): 79 checks, two seeds, exact geometry, all foundation columns, clear interiors, six driveways and maximum inland layout. [Paving](../../reports/checks/20261028T154817069858Z/run.json): 87 checks; release-DLL rerun also passes. Seven-seed lot planning and 19 site-standard checks pass separately.
- [Production generation](../../reports/checks/20261028T154835639010Z/console.log) publishes 86 buildings, 5,309 edits and twelve lakes. That run later stopped during faulty traversal-fixture checks; it is not a full passing run. [Fresh-process traversal](../../reports/checks/20261028T160224631632Z/run.json) passes 128 checks: all six exact resources, player street/interior/return routes, native NPC entrance routes, upper-floor player routes, all six driven vehicle bays, collision readiness and unchanged saved bytes.
- [Gameplay capture](../../reports/checks/20261028T161307969389Z/run.json): 83 checks; repeats resource/streaming verification with normal gameplay HUD, not the route exercise. Tests never capture the desktop pointer. Saved evidence JSON lives in each run's `evidence/` subfolder.
- RTX 4050 Laptop GPU, 1080p Forward+, capped at 60: six 180-frame approaches report frame p95 18.96–21.08 ms, maximum 38.45 ms, GPU p95 5.73–6.92 ms in the traversal run. Gameplay-HUD repeat: p95 19.24–22.16 ms, maximum 35.46 ms. Screenshots are outside timed samples. These are short scoped measurements, not a smooth-60-FPS or weak-hardware claim.
- At these locations 149–194 structure meshes, 22–47 collision chunks and 391–405 vegetation owners remain resident; 61–65 chunks have cached geometry LOD. Authoritative cells and existing admission/job limits are unchanged.
- Installed pack startup and [20 packed-resource assertions](../../reports/city_pack_resources.log) pass; all 14 external DLL hashes match source. [Release recipe checks](../../reports/city_release_world_recipe_native.log) pass 26 assertions. Pack hash is recorded in `images/generated_manifest.json`.
- Retained failures: access fixtures initially used a blocking observer, wrong packed door translation and synthetic input missing its logical key; research NPC fixture also overshot its target. These were test defects, not evidence that every blocked route was a generator bug. `20261028T155603142260Z` retains the one-failure NPC run. `20261028T154944546408Z` retains two unrelated stale recipe-size assertions; its planning checks pass. Initial pack-probe parse failure remains in `reports/city_pack_resources_initial_parse.log`.

### Populated-world images

Unaltered Godot captures of disposable seed-1703 slot
`recipe_generated_34c1e3442d9a1cbd`, three settlements × three districts, woodland,
looped roads, extensive trails, material veins and grid preference enabled.
Actual generated slopes, roads, forest and neighboring buildings, not the flat
review stage. Doors were opened for route checks; first-person meshes are hidden
only for evidence cameras. Camera positions differ from the original architecture
reviews. Provenance and hashes: `images/generated_manifest.json`.

![Warehouse street and separate loading approaches](images/world_storage_s1_street.png)
![Factory in its generated district](images/world_factory_f1_generated.png)
![Apartments and adjoining graded lots](images/world_apartments_a3_generated.png)
[Police exterior](images/world_police_p1_generated.png) ·
[Research exterior](images/world_research_r1_generated.png) ·
[Medical exterior](images/world_medical_h1_generated.png) ·
[Medical interior](images/world_medical_h1_interior.png).

Inspected engineering evidence, not user visual acceptance. Rounded/uneven road
shoulders and lot transitions remain visible and reviewable; successful access
does not resolve the separate terrain/road grid-fit issue or the rejected legacy pad.

## Reproduce

From TerraForest's project directory:

```text
python tools/review_modular_buildings.py --city
python tools/run_godot_check.py city_buildings --headless --timeout 420 --require "failures=0"
python tools/run_godot_check.py approved_city_generation --headless --timeout 180 --require "failures=0" -- --full-plan
python tools/run_godot_check.py approved_city_world --timeout 900 --require "failures=0" -- --city-recipe --city-integration
```

Use S1/P1/H1/R1/F1/A3 or the arrow keys to select a building; right-drag to orbit,
wheel to zoom, Next floor for upper cutaways, Doors to operate hinges, ×/ESC to exit.
Explicit `-- --bake-city` regenerates review resources only; it is not a gameplay step.
For normal gameplay use Worlds → Create → Regional belt, or a custom recipe with
at least two districts. New city additions are not injected into existing saves.

## Remaining / resume here

- All six approvals and scoped integration checks are satisfied. Generated-site visual acceptance, maximum layouts across more seeds, all-district route coverage and weak-hardware/endurance remain open.
- Existing rejected saved single-pad districts are not migrated by this work. No redesign of approved building cells or attached models is authorized here.
- Functional room furnishing, bathrooms/kitchens, equipment, loot balance and service gameplay remain separate work. Roof access and garage roller doors are not implemented.
- Return trigger after integration: generated-site visual feedback or measured access/streaming defects, using this folder's original assets and comparisons.
