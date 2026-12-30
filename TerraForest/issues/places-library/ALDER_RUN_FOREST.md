# Alder Run · a clearing in the forest

Next generation · revision 6 · 31 December 2026 · marker 7201

[Compare the seven game cameras](alder_run_comparison.html) · [Wide overhead](alder_run_comparison.html#district) · [Original study](alder_run.md) · [Authoring guide](../../addons/addon_places/AUTHORING.md#making-a-clearing-feel-enclosed)

The player saw the [previous depot](ALDER_RUN_WOODS.md) as a building in a field. In the entrance view the meadow was visible through the gaps between three isolated stands. From above the tree line barely reached the far side of the yard. The revised forest continues past both sides of the frame. The truck pull-in, shed, stairs, dispatch porch, loading apron and road stay open.

## How to build this kind of edge

Keep the inner stands and overlap larger woodland groups at different distances behind them. Here 11 new groups bring the total to 14 of the existing 32 circles available across the world. The native scatter still uses the same spacing and probabilities per candidate. More land qualifies as woodland. There are no extra tree models in the building prefab and no global density change. The stand behind the lookout obscures the distant buildings from the gate. There is still space between individual crowns from above.

Draw short bands of [thickets](../../addons/addon_places/kits/woodland.gd) in the lee of the tree line. Each off-centre clump has a taller woody core, shorter stems, grass and ferns. Occasional dry stems break up the greens. The [local finish](../../addons/addon_places/next/alder_run/ground.gdshaderinc) uses the existing grass and gravel samples for moss, muted patches of needle litter and surviving grass. The light verge stays visible between the forest and the road. This surface is authored around the clearing and stays in place after felling.

## Matched game evidence

Godot 4.7.2, Forward+, isolated desktop, 1920 × 1080. The gallery uses unedited gameplay images, with identical camera recipes, generator 38 and Inhabited Island seed 1703. Differences in the HUD, time and moving characters are expected. Open a receipt under `reports/places_integration/<stamp>` for the exact command, inputs, checks and output hashes.

| Measurement | Three groves | Forest |
| --- | ---: | ---: |
| Active native trees in the 72 m square | 12 | 22 |
| Active native trees in the 128 m square | 34 | 77 |
| Active ground plants | 1,651 | 2,012 |
| Tall hazel plants | 65 | 300 |
| Packed planting sheet | 24,469 B | 29,777 B |
| Saved woodland and shore packet | 4,672 B | 4,804 B |

The original 34 active tree IDs and positions are retained. The depot still has 2,067 native cells, 238 attachments and its 12 m lookout. The map pixels and entrance (1516, 48, 1519) match. A binary comparison confirmed identical shore data, all 6,966 road records and all 29 marker records including Hollow Yew. The two earlier private islands and their sidecars were fingerprinted before and after each visit. No player saves were used.

* [Before](../../reports/places_integration/20261230T215030743180Z/yard.jpg) and [overhead](../../reports/places_integration/20261230T215030743180Z/district.jpg) show the three modest stands of revision 5, committed in `38d80943`.
* [First forest pass](../../reports/places_integration/20261230T215754701954Z/district.jpg) records the one new island created through the browser. The taller woodland was visible, but the lawn between trunks looked uniform. This was the only new island needed for the review.
* [Private studio bake](../../reports/places_studio/alder_run/20261230T220143043032Z/console.log) checked 2,014 deterministic roots and their bounds. [Reloaded forest](../../reports/places_integration/20261230T220521709185Z/district.jpg) used this sheet and the draft finish on the same island. Native placement accepted 530 ferns, 1,102 grass clumps, 55 bushes, 25 dry stems and 300 hazel plants.
* [Road and tower walk](../../reports/places_integration/20261230T220727009190Z/results.json) checked the three approach lanes and 61 targets. The player reached the 12 m cabin by all four flights and returned to the original road in 2,858 physics ticks, the same as revision 5. Motion took 543,930 µs. During the walk, the planting layer made 29 batches, with 245 µs setup, 1,025 µs requests, 10,692 µs surface work, 7,632 µs worker time and 351 µs publication. Its slowest callback was 2,616 µs versus 500 µs on the revision 5 walk. One sample cannot establish steady-state performance. The fresh graphics visit recorded a maximum of 558 µs. These counters cover different parts of streaming and may overlap.
* The first [installed reload](../../reports/places_integration/20261230T221037958169Z/results.json) matched the forest, plants and map. Its stills all used the player's own view, so they are retained as failed camera evidence. The review tool now reclaims the camera before each draw and checks its active pose and field of view before saving. The [installed retake](../../reports/places_integration/20261230T221437681534Z/run.json) passed all seven views, including the [entrance](../../reports/places_integration/20261230T221437681534Z/yard.jpg) and [wide overhead](../../reports/places_integration/20261230T221437681534Z/district.jpg). The mounted candidate files from the earlier walk and preview matched the installed files byte for byte.

## Costs and limits

During the matched graphics visits, peak reported memory rose from 1,005,204,886 to 1,017,716,617 bytes. Plant placement went from 25 to 33 batches and the longest callback went from 454 to 468 µs. Surface work rose from 7,315 to 8,167 µs, worker time from 2,786 to 3,200 µs and publication from 482 to 779 µs. These are whole visits on a shared machine. Review storage across the family reached 35.06 of 40 MiB for reports and 571.36 of 768 MiB for private work, including 171.70 of 288 MiB for worlds.

The player authorized development use of this revision after the scoped placement, visual, access and fresh reload checks, even with timing uncertainty. No Windows native binaries, tree spacing, global ecosystem settings or save format changed. Stands are created on eligible new worlds. Existing saves keep their mature grove table. The new low growth and forest finish follow an existing depot marker. No change was made to the reserved vehicle bay or the workshop lock.

Alder Run now uses 14 of the 32 native grove slots for all Places together, leaving 18. The tree grid still evaluates 36,864 candidate positions across 1,024 cells. The audit found the same 7,989 wild candidates plus 210 inside the authored areas, compared with 29 additions for the earlier three groves. These are candidates over the full island before road, building, water and harvest filtering. The local figures above count published trees after filtering. All wild IDs, transforms and rotations survived. Two controls with the grove table cleared took 23,943 and 24,987 µs. Scattering the same grid with the table restored took 26,302 µs.

The reviewed understory covers a larger area than the first pass. The sheet uses 2,014 of 2,048 root entries. The terrain finish reuses the same three texture samples over a wider area, with additional blending arithmetic. The comparison does not isolate GPU cost or per-allocation overhead. The user authorized this content change for development. It does not establish a general performance guarantee.


## Verification scope and reuse

The [woodland kit](../../addons/addon_places/kits/README.md#woodland-edges) now supports thickets. The protected studio can produce a private planting sheet and the reviewer can mount that sheet alongside a candidate finish. The reviewer checks its source, receipt, sheet hash and site, and confines the overlay to a landscape review. The admission record fingerprints the resulting runtime assets. Keep the earlier saves as read-only controls for the new island. The gallery can also compare revision 4 directly with revision 6.

The Places checks passed for all 149 tests and the three protected launch policy tests. The initial source check identified an expected difference between the staged recipe and installed revision 5, resolved by publishing revision 6. The isolated catalogue contains 56 entries, nine collections and two world recipes. With concurrent edits excluded, the tracked startup dependency graph remains valid. During the review the shared working directory had stale entries for zombie style, zombie world, character portrait and developer spawn. The corresponding change should synchronize its own index and rerun `author.py check`.

Visual acceptance is open. The stronger coverage is verified on seed 1703. Before generalizing to other locations, inspect the actual heights, adjoining settlements and road clearance there. The mature woodland uses the existing native ecosystem and its spacing limits. Existing foliage and surface assets retain their original terms. New code is 0BSD and the original planting layout is CC0-1.0 to the extent rights are held. See [the Place provenance](../../addons/addon_places/next/alder_run/README.md#provenance).
