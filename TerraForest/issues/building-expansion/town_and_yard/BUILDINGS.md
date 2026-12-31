# Town & Yard on furnished game buildings

2026-12-28 · [Player decision](../../../reviews/block_materials/town_and_yard/approval.json).
Seven approved as shown. The user rejected both 05 bottle-green tile and
its shopfront application. The two shop pairs below are rejected evidence.
Keep the stock brick. Project defaults, catalogue and player worlds are unchanged.

The user asked to evaluate atmosphere and continuity on actual structures.
[Fixture](../../../tests/town_yard_buildings.gd) uses the current furnished
prefabs from the expansion catalogue and the city factory. Each is placed
with NativePrefabPlacement on a fixed patch of terrain with project spruce,
ground and understory assets. This is a staged comparison, independent of
world generation. There is no save or seed. Lighting and camera are matched
within each pair, with fixed transforms, no input and no wind. Both passes
use Godot 4.7.2 Forward+, 4x MSAA and SSAO at 1920 × 1080.

The original is rendered directly. The study loads the pack via its own loader,
selects mip 1 of the 1024 albedo and uses the native 512 appearance array.
Only temporary appearance selectors change. The in-memory cell edits preserve
the block shape, orientation and physical material. The warehouse uses its
existing zinc channel, shared by eight stair rail pieces outside the views.
Other appearance layers retain their original bytes. Baseline texture array
and storage snapshots restore exactly. An appearance boundary can split a
merged face without changing the solid shape.

## Matched renders

[Image hashes and receipts](images/buildings.json) · [Source art](../../../reviews/block_materials/town_and_yard/pack.json).
Each row shows the same pose, first stock then proposed. View the original
JPEGs for fine repeats. These are local receipt files under retention.

| Site and view | Current | Town & Yard |
|---|---|---|
| Church · Nave and tower walls · Coursed limestone to Lichen fieldstone | ![fieldstone scene stock](../../../reports/checks/20261228T141658272015Z/fieldstone_scene_stock.jpg) | ![fieldstone scene new](../../../reports/checks/20261228T141658272015Z/fieldstone_scene_new.jpg) |
| Church · close-up | ![fieldstone detail stock](../../../reports/checks/20261228T141658272015Z/fieldstone_detail_stock.jpg) | ![fieldstone detail new](../../../reports/checks/20261228T141658272015Z/fieldstone_detail_new.jpg) |
| Cottage · Exterior walls · Aged brick to Tarred pine | ![tarred_pine scene stock](../../../reports/checks/20261228T141658272015Z/tarred_pine_scene_stock.jpg) | ![tarred_pine scene new](../../../reports/checks/20261228T141658272015Z/tarred_pine_scene_new.jpg) |
| Cottage · close-up | ![tarred_pine detail stock](../../../reports/checks/20261228T141658272015Z/tarred_pine_detail_stock.jpg) | ![tarred_pine detail new](../../../reports/checks/20261228T141658272015Z/tarred_pine_detail_new.jpg) |
| Town hall · Entrance paving · Coursed limestone to Granite setts | ![granite_setts scene stock](../../../reports/checks/20261228T141658272015Z/granite_setts_scene_stock.jpg) | ![granite_setts scene new](../../../reports/checks/20261228T141658272015Z/granite_setts_scene_new.jpg) |
| Town hall · close-up | ![granite_setts detail stock](../../../reports/checks/20261228T141658272015Z/granite_setts_detail_stock.jpg) | ![granite_setts detail new](../../../reports/checks/20261228T141658272015Z/granite_setts_detail_new.jpg) |
| Warehouse · Pitched roof · Patinated zinc to Corrugated iron | ![corrugated_iron scene stock](../../../reports/checks/20261228T141658272015Z/corrugated_iron_scene_stock.jpg) | ![corrugated_iron scene new](../../../reports/checks/20261228T141658272015Z/corrugated_iron_scene_new.jpg) |
| Warehouse · close-up | ![corrugated_iron detail stock](../../../reports/checks/20261228T141658272015Z/corrugated_iron_detail_stock.jpg) | ![corrugated_iron detail new](../../../reports/checks/20261228T141658272015Z/corrugated_iron_detail_new.jpg) |
| Village general store · Lower shopfront · Aged brick to Bottle-green tile | ![kiln_tile scene stock](../../../reports/checks/20261228T141658272015Z/kiln_tile_scene_stock.jpg) | ![kiln_tile scene new](../../../reports/checks/20261228T141658272015Z/kiln_tile_scene_new.jpg) |
| Village general store · close-up | ![kiln_tile detail stock](../../../reports/checks/20261228T141658272015Z/kiln_tile_detail_stock.jpg) | ![kiln_tile detail new](../../../reports/checks/20261228T141658272015Z/kiln_tile_detail_new.jpg) |
| Two-storey house · Sitting room floor · Weathered timber to Oak parquet | ![oak_parquet scene stock](../../../reports/checks/20261228T141658272015Z/oak_parquet_scene_stock.jpg) | ![oak_parquet scene new](../../../reports/checks/20261228T141658272015Z/oak_parquet_scene_new.jpg) |
| Two-storey house · close-up | ![oak_parquet detail stock](../../../reports/checks/20261228T141658272015Z/oak_parquet_detail_stock.jpg) | ![oak_parquet detail new](../../../reports/checks/20261228T141658272015Z/oak_parquet_detail_new.jpg) |
| School · Classroom floor · Coursed limestone to Oxide linoleum | ![linoleum scene stock](../../../reports/checks/20261228T141658272015Z/linoleum_scene_stock.jpg) | ![linoleum scene new](../../../reports/checks/20261228T141658272015Z/linoleum_scene_new.jpg) |
| School · close-up | ![linoleum detail stock](../../../reports/checks/20261228T141658272015Z/linoleum_detail_stock.jpg) | ![linoleum detail new](../../../reports/checks/20261228T141658272015Z/linoleum_detail_new.jpg) |
| Factory · Central loading bay · Concrete to Steel tread plate | ![tread_plate scene stock](../../../reports/checks/20261228T141658272015Z/tread_plate_scene_stock.jpg) | ![tread_plate scene new](../../../reports/checks/20261228T141658272015Z/tread_plate_scene_new.jpg) |
| Factory · close-up | ![tread_plate detail stock](../../../reports/checks/20261228T141658272015Z/tread_plate_detail_stock.jpg) | ![tread_plate detail new](../../../reports/checks/20261228T141658272015Z/tread_plate_detail_new.jpg) |
| Warehouse · eaves | ![corrugated_iron scene stock](../../../reports/checks/20261228T141922942303Z/corrugated_iron_scene_stock.jpg) | ![corrugated_iron scene new](../../../reports/checks/20261228T141922942303Z/corrugated_iron_scene_new.jpg) |
| Warehouse · ridge | ![corrugated_iron detail stock](../../../reports/checks/20261228T141922942303Z/corrugated_iron_detail_stock.jpg) | ![corrugated_iron detail new](../../../reports/checks/20261228T141922942303Z/corrugated_iron_detail_new.jpg) |

## Verification

Run the protected launcher from TerraForest under
[the comparison allowance](../../../docs/DEVELOPMENT_RETENTION.md#town--yard-on-catalogue-buildings)
only with sufficient remaining capacity. Existing results are pinned.

```powershell
py -3 -B tools/run_godot_check.py town_yard_buildings --isolated-render --timeout 360 --require "TOWN_BUILDINGS checks=" -- --building-pairs
py -3 -B tools/run_godot_check.py town_yard_buildings --isolated-render --timeout 360 --require "TOWN_BUILDINGS checks=" -- --building-pair=3
```

[Initial layout](../../../reports/checks/20261228T141509926478Z/review.json) rejected the warehouse selection
because its roof starts at y=6, one row lower than expected. Both the guard and
capture count failed. Corrected the range and adjusted framing and lighting.
[Full review](../../../reports/checks/20261228T141658272015Z/review.json) passed 235 checks and
[roof joins](../../../reports/checks/20261228T141922942303Z/review.json) passed 32. All receipts confirmed
private desktop isolation. Every stock control pair matched its raw pixel
hash, each proposal changed the image, and all 36 full-resolution JPEGs
were checked against their recorded SHA-256. The additional roof poses were
captured after an unrelated terrain commit, without catalogue changes.

The 16 main poses used two control sequences and one candidate, with 36 warm
and 32 sampled frames per pose. Pooled median viewport CPU/GPU milliseconds
were 0.392/5.194, 0.425/5.324 and 0.358/5.281, respectively. All three
sequences summed to 2,116 draws over one frame per pose. Face splits added
582 submitted primitives across those 16 samples. Texture memory increased
by 11,206,656 bytes while the original and temporary arrays coexisted.
The process static peak reached 218,622,646 bytes. Live object counts stayed
flat within samples. Temporary switching plus GPU verification took 50–146 ms.
The two additional roof views recorded 208 draws per sequence and identical
primitive counts, with median GPU times of 4.194/5.060/5.174 ms. The data
do not qualify gameplay cost. Transient allocations and travel remain unmeasured.

## Observations retained with approval

The church shows a repeat of large stones. The warehouse flutes show a visible
break close to the ridge. On the house, the metre grid is also visible with
stock timber because shape 8 has native joint shading. These materials
were visually accepted with those details visible. Retain the separate
pack and the original catalogue. If selected
for integration, return to the [cost and verification requirements](README.md#cost-and-remaining-work).
