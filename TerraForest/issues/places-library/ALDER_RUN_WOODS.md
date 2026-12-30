# Alder Run · woodland in the game

30 December 2026 · Places revision 5 · Marker 7201 · 0BSD code and CC0-1.0 original data. See [provenance](../../addons/addon_places/next/alder_run/README.md#provenance).

[Open the local game comparison](alder_run_comparison.html?pair=45) for the entrance, overhead, wider setting, staircase, stock, lookout and dispatch. The images are unedited Godot 4.7.2 Forward+ captures on an isolated desktop with the game HUD. Both use Inhabited Island seed 1703, terrain 38. The local reports are retained separately. The [building review](ALDER_RUN_DEVELOPMENT.md) covers the earlier revision, its wider limitations and reserved truck bay.

## What changes in the world

The existing 44 × 28 m depot keeps its lot, materials, lights, map position, 238 prop instances and four stair flights. The entrance remains at (1516, 48, 1519). A pair of wheel tracks leads to the open loading yard. The swept edge narrows around the mill, stair foot and dispatch step. Grass, ferns, low bushes and hazel gather along the fence and break up the tree line. The forest stays open toward the road. No truck or proxy tree models were added.

Use the [Places woodland guide](../../addons/addon_places/AUTHORING.md#woodland-around-a-place) to author more sites. The mature layer consists of three local circles rotated with the placed lot. Their world centres are (1556, 1532), (1476, 1531) and (1522, 1572) in X/Z, radii 20, 19 and 30 m. They use 36 extra bytes in the existing `tree_groves_v1` packet (4,636 to 4,672 bytes including shore data). A new world gets circles only when the planner actually places the site. Loading an existing save does not seed it again. The local finish and low plants can follow a depot already in the save.

The first version stored those exact circles but the built-in biome map clipped every added tree back to meadow density. The native vegetation extension now applies the ordinary biome first and tapers the grove into it. Custom biome restrictions and shore rules still run afterwards. This ordering also applies to other saved grove requests under the built-in profiles. The scatterer skips distant circles once per 64 m cell. It uses a fixed array for up to 32 references, retains all random draws and publishes standard tree IDs. The normal terrain, road, building and harvest tests still apply. The test did not chop down a tree.

## Gameplay checks

Receipt IDs below are under `reports/places_integration/`. Each has the input hashes, command, isolated profile and result in `run.json`. The two private slots are the original and its single matched sibling. No player saves were used.

| Check | Result |
| --- | --- |
| [Original creation](../../reports/places_integration/20261230T211125583288Z/results.json) and two unchanged inspections `20261230T212221828671Z`, `20261230T212356296915Z` | 3 active trees in the 72 m square centred on the depot and 7 in the 128 m square. Both inspections matched by ID and position. |
| [First inspection with low plants](../../reports/places_integration/20261230T212652746568Z/results.json) and [matched island before the filter fix](../../reports/places_integration/20261230T212849581584Z/plan.jpg) | The latter saved all three groves but still showed 3 and 7 trees. The plan identity changed with the revision. The map pixels, 88 buildings, 29 marker records, 6,966 road records and shoreline data matched. |
| [Corrected native scatter](../../reports/places_integration/20261230T213557345294Z/yard.jpg) | 12 and 34 active trees with every previous local ID and position retained. The first [gravel border](../../reports/places_integration/20261230T213557345294Z/plan.jpg) still looked too square behind the shed. |
| [Road, stairs and candidate audit](../../reports/places_integration/20261230T214046725562Z/results.json) | Three approach lanes at −1.25, 0 and +1.25 m. The player reached all 61 targets including the 12 m cabin and returned to the road in 2,858 physics ticks. The crossing test uses the real player controller. The separate winding-trail option is off for this straight drive. |
| [Fresh reload of the matched island](../../reports/places_integration/20261230T214412784236Z/results.json) | Same map preview and same saved groves, active tree IDs and positions through the walk and reload. The narrower gravel finish leaves the rear and side planting in soil. |
| [Earlier island with the corrected reader](../../reports/places_integration/20261230T214649027282Z/results.json) | A read-only snapshot of the first slot retained its exact saved bytes, 7,989 candidates, zero additions and original 3 and 7 local counts. The same 1,651 low plants and depot marker were present. |
| [Original island, seven cameras](../../reports/places_integration/20261230T214840261122Z/results.json) | Revisited the retained slot with the installed revision 4 reader and original vegetation library, using the same camera recipe as revision 5. No save updates. |
| [Installed revision 5, seven cameras](../../reports/places_integration/20261230T215030743180Z/results.json) | Reopened the sibling through the ordinary browser and map preview. Same camera file as the original, gate, road records, 238 attachments, 1,651 low plants, 3 saved groves and 34 active trees in the 128 m square. The installed bindings match the tested preview byte for byte. |

## Work and limits

The user authorized scoped development admission for this landscape and the related vegetation fix with matching game views, normal placement, road and tower access, save restoration and recorded costs. This is a one-site decision. Wider timing, export and hardware qualification remain open. No GPU settings, other native extensions, player saves or original building resources changed.

* The protected studio bake at `reports/places_studio/alder_run/20261230T212525854362Z` checked two independent bakes and the saved sheet. The earlier `20261230T212442198660Z` exposed a typing issue in the baker. The 24,469-byte sheet proposes 1,653 roots. Native surface checks accepted 1,651 here, comprising 482 ferns, 1,054 grass clumps, 50 bushes and 65 hazel plants.
* The private native build was `c3ac0fce0bc2c68d47aa` under `.build/places_integration/vegetation/`. Both Windows targets use the project toolchain and the normal build plan. Compiler cache growth was 24,364,680 bytes. The private overlay is a test instrument. Its ZIP mount time and memory are part of the test harness.
* On the matched island the audit called the real candidate function for 1,024 cells and 36,864 candidate positions per pass. The two unplanted controls took 9,645 and 9,953 µs. The same reader with the three circles took 9,929 µs. All 7,989 wild IDs, positions, rotations and scales survived. All 29 additions lay inside the circles. This measures the extra scatter work on one seed. It cannot establish an engine-wide speedup or a GPU cost.
* For the road walk, 25 planting batches used 218 µs for setup, 935 µs for requests, 7,330 µs for surface work, 2,504 µs of worker time and 387 µs for publication. The largest callback was 500 µs. Motion took 397,749 µs across the route. Worker and main-thread intervals can overlap. The camera visit had different pacing and batching. The counters and timings describe this test only.


* The final installed capture recorded 25 planting batches with 243 µs for setup, 841 µs for requests, 7,315 µs for surface work, 2,786 µs on workers, 482 µs for publication and a maximum 454 µs callback. Static memory peaked at 1,005,204,886 bytes for the browser visit and 989,745,567 bytes for the original direct read-only visit. These two launch paths differ. The figures include the rest of the game. There is no isolated GPU timing or allocation attribution. FPS and HUD tree totals vary with streaming.
* Both installed DLLs match the verified build and source signatures. The debug library stayed the same size, release grew 512 bytes. The game used the installed Windows debug library. Final integration storage used 19.46 MiB of reports and 468.28 MiB of private space including 114.47 MiB of world data, within the agreed limits.


## Verification scope

The installed camera and map pass used the ordinary game with no overlay. [The studio check](../../reports/places_studio/alder_run/20261230T215045919313Z/console.log) confirmed all four rotations and the restored prefab. All 147 Places tests and three protected-launch policy tests passed. The compiler checked all 56 entries and two world recipes. With the unrelated working edits excluded, the startup graph is unchanged from the tracked index. The shared checkout also reported stale startup entries for zombie style, zombie world and developer spawn during this review. Their owner should regenerate that shared index with the corresponding scripts and rerun `author.py check`.

The player found this version too open. See [the denser forest](ALDER_RUN_FOREST.md) for the next revision. Recheck the gate and canopy on additional seeds before making a wider claim. Keep the existing design and vehicle limitations from the [original admission](ALDER_RUN_DEVELOPMENT.md). For another site use the [authoring guide](../../addons/addon_places/AUTHORING.md#woodland-around-a-place) and a fresh scoped review. This run establishes placement and restoration on the matched seed only.
