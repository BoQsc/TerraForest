# Town & Yard in the native block palette

2026-12-28 · Local, opt-in block finishes. The user requested a separate
expansion alongside every existing texture. The [building gallery](BUILDINGS.md)
and [approval record](../../../reviews/block_materials/town_and_yard/approval.json)
are the visual decisions. The rejected green tile is source history only.
No current building, player save, prefab or default surface set was changed.

## Use

Equip a building material, hold **Alt** and click **Prefabs / detailed settings**.
In **Building**, keep the prefab on **Single blocks**. Choose a shape and a
structural material, then open **Appearance** and pick a **Town & Yard** swatch.
Close the panel and right-click to place. Select **Original material** for the
current base texture. Placed blocks keep their own finishes. Prefabs use their
authored choices. Material still determines payment, strength and salvage.

| Review | Native appearance | Surface |
|---|---:|---|
| 01 | 8 | Lichen fieldstone |
| 02 | 9 | Tarred pine |
| 03 | 10 | Granite setts |
| 04 | 11 | Corrugated iron |
| 06 | 12 | Oak parquet |
| 07 | 13 | Oxide linoleum |
| 08 | 14 | Steel tread plate |

![Appearance picker with separate Town & Yard section](../../../reports/checks/20261228T144545635226Z/palette.jpg)

[All 19 surfaces](../../../reports/checks/20261228T144545635226Z/mixed.jpg)
show the four active base layers and six E2 layers on the top row. Two more
E2 finishes and the seven new ones occupy the bottom row.
[The seven wall and floor samples](../../../reports/checks/20261228T144545635226Z/town_yard.jpg)
use the same layer order as the menu. These are isolated Godot 4.7.2 Forward+
captures of actual block meshes and the real construction control, outside
the player HUD. See [evidence hashes](images/integration.json).

## Compatibility and resources

The [catalogue](../../../addons/structures/textures/town_and_yard/catalog.gd)
is append-only. The [bake](../../../tests/bake_town_yard.gd) checks the source
manifest and each approved PNG against the decision record. It uses exactly
the reviewed 512 px RGB8 mip chains and 32 px swatches. The addon ships the
two prebuilt resources with [provenance](../../../addons/structures/textures/town_and_yard/provenance.json)
and a CC0 notice in offline credits. No runtime import of review files.

The [native codec](../../../addons/structures/native/block_word.hpp) uses previously
invalid words in 0x0800–0x3fff and 0xe000–0xffff, reserving low bits 111.
All 25,344 previous combinations keep their exact two-byte encodings.
Seven finishes × four structural materials × 704 shape orientations add
19,712 unique combinations across all 36 shapes. Snapshots containing these
blocks use TFBL v4. **Earlier builds cannot load those snapshots.** Existing
v1–v3 snapshots remain readable and keep their original format on a round trip
when already encoded at the minimum required version.

The native material binds a separate seven-layer array when the first
corresponding mesh is published. The existing base set and E2 layers keep
their own samplers. A flat render code distinguishes the new array and the
existing plate joint in one surface. Near and distant mesh publication share
the same material. Map colours use the means of the approved repeat regions.
Corrugated roofs drain along the local slope through all mounting rotations.

## Verification

The local checkout was based on `4a49708d`. All Godot checks below recorded
private desktop isolation. Render checks used a 1920 × 1080 viewport on the
RTX 4050 Laptop GPU. No saved world was opened and no export was built.

- [Asset bake](../../../reports/checks/20261228T143405726152Z/run.json)
  verified the approved inputs and both runtime bundles.
- [Inventory](../../../reports/checks/20261228T143846284124Z/run.json)
  passed 26 checks including all 60 finish and material combinations.
- [Building contracts](../../../reports/building_standards/20261228T144706249648Z/run.json)
  passed 497 checks each against the debug and release structures and player
  extensions. The same receipt covers 50 source package checks on the nine
  E2 buildings and 23 native checks including the full 16-bit space, mixed
  chunk and storage restore, downgrade rejection, undo, prefab rotation,
  pending destruction, support and 336 roof placements. The release fixture
  is a minimal headless project. The full export suite remains separate.
- [Original controls](../../../reports/checks/20261228T143116411415Z/results.json)
  and [integrated controls](../../../reports/checks/20261228T144545635226Z/results.json)
  matched raw pixels and snapshot bytes. All 67 integration checks passed,
  including selection IDs, swatches, all three texture arrays, every mip
  chain, live base-set switching, and a single shared material. The
  [first pass](../../../reports/checks/20261228T143951615991Z/results.json)
  produced identical images. A [failed instrumentation run](../../../reports/checks/20261228T144504028084Z/run.json)
  after moving UI loading outside the measurement used an untyped array
  for the palette. Passing an explicit Array[Resource] fixed the test.
- [Furnished buildings](../../../reports/checks/20261228T145109308001Z/review.json)
  passed 143 checks. Seven catalogue placements contained 18,298 cells and
  324 model attachments. Changed the finish of 2,855 temporary cells, restored
  each mixed building through native storage, inspected both cameras, then
  restored the base snapshot. Every stock and approved view matched the
  [historical run](../../../reports/checks/20261228T141658272015Z/review.json)
  for camera, raw frame SHA-256, draw calls and primitives. This covers all
  28 context and detail frames for the seven approved entries. The separate
  warehouse roof study and rejected shop were outside this comparison.
- Offline credits match all 34 notices. Three launcher policy checks and
  four fixture retention checks passed.

## Measured scope and remaining work

The small control used 84 cells across six chunks, 25 synchronous bake and
snapshot cycles per row, 36 warm-up frames and 32 measured frames. All rows
had 12 draw calls, 312 primitives, 156 mesh triangles and six collision
chunks. Times below are medians, with the first bake excluded from warm work.

| Run | Warm bake ms | Snapshot µs | Viewport CPU ms | GPU ms |
|---|---:|---:|---:|---:|
| Before A | 42.453 | 58.5 | 0.300 | 1.031 |
| Before B | 47.061 | 56.5 | 0.296 | 0.984 |
| After A | 28.012 | 40.5 | 0.197 | 0.967 |
| After B | 28.477 | 43.0 | 0.217 | 2.544 |
| Seven new finishes | 27.608 | 41.0 | 0.210 | 1.573 |

The first bake with the new array took 51.919 ms including placement and
synchronous mesh work. Normal gameplay publishes asynchronously. First
publication still loads the bundle synchronously. The array added 9,805,824
reported texture bytes on first use and remained resident. Controls kept
292,568,576 texture bytes. Buffers stayed at 27,856,804 bytes. Live object
counts were stable during each sample window. Engine static peak in the
block-only windows was 157,689,525 bytes before and 158,614,907 after.
Whole-process working set peaks were 625,442,816 and 659,857,408 bytes.
Only the latter process also captured the menu, read back textures and
encoded images. Do not assign the whole process difference to the pack.

The furnished comparison used 14 views × 32 frames per group. Every group
had 1,906 draws summed over views. The stock and finished scenes had
63,532,034 and 63,532,264 primitives respectively, matching the corresponding
review groups. Viewport CPU/GPU medians in ms for the two original controls
were 0.413/5.174 and 0.443/5.315, compared with 0.339/5.134 and 0.352/5.589
on the integrated build. Approved gallery finishes measured 0.373/5.280,
and the same native finishes measured 0.363/5.397. Native finished p95,
p99 and worst frame intervals were 17.062, 17.652 and 18.977 ms. No net live
object growth within those windows. The native furnished run peaked at
966,201,344 working-set bytes and 930,676,736 dedicated GPU bytes.

These are functional and visual checks. GPU variation and unmatched process
work preclude a performance conclusion. Keep the local changes uncommitted
and leave all default assignments untouched. Before promotion, measure
transient allocations and first publication, then repeat matched populated
travel, streaming, damage and restore under comparable load. Verify the
exported package separately before distribution. Existing player saves
must remain intact. Watch recognizable long repeats in stone and linoleum.

## Reproduction

Run from TerraForest with current structures and player_runtime binaries.
Run the control before modifying the codec for a true before comparison.
The standard export gate is unchanged.

```powershell
py -3 -B tools/run_godot_check.py bake_town_yard --headless --require "TOWN_YARD_BAKE verified"
py -3 -B tools/check_building_standards.py --town-yard
py -3 -B tools/run_godot_check.py construction_inventory --headless --require "CONSTRUCTION_INVENTORY"
py -3 -B tools/run_godot_check.py town_yard_integrated --isolated-render --timeout 200 --require "INTEGRATED checks=" -- --ty-before
py -3 -B tools/run_godot_check.py town_yard_integrated --isolated-render --timeout 200 --require "INTEGRATED checks=67" -- --ty-after
py -3 -B tools/run_godot_check.py town_yard_buildings --isolated-render --timeout 200 --require "TOWN_BUILDINGS checks=" -- --building-native
```

Compare the native review.json runs by texture ID, stock/new and scene/detail
against the raw hash manifest. The test only retains hashes and timing data.
