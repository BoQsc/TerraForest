# Bracken House

**Next generation · Starting location** · `place.next.bracken_house`

In Addons enable **Scene workshop** and **terraforest.places**. Open
**Esc → Authoring → Scene workshop → Places…** and choose Bracken House in
the next generation collection. **Open structural copy** loads the blocks
and registered objects. Save edits as a variant to keep the original intact.

## First entry

In **Create world → World**, look under the seed for **Starting location**.
Choose **Generate & play** with **Bracken House - Loft** selected. Wake on
the fourth floor facing the rear window. Walk to the shovel on its right
and press **E** to collect it. The stairs are to the left as you face
the window. Descend three flights to reach the porch.

Choose **Bracken House - Bedroom** for the original second-floor start.
Both start with empty hands, one apple on 8, the Field manual on 9 and
five coins on 0. Either room sets the initial shelter. Only a new world
receives the house supplies. Continue and Last World keep the saved pose,
inventory and collected items. A guest shares the one world shovel and
uses the existing multiplayer character inventory rules.

For the previous upstairs start, choose **Frontier expedition** and then
**Frontier House**. **Regional road** (or **City arrival** on a city layout)
keeps the original outdoor start. Changing the trader quest is independent.
If the survey cannot place the selected house, change the seed or start
before generation. The game won't move an existing save into this house.

## Walk the house

The 13 × 14 m timber shell faces +Z. The front path starts at Y = 0.
The raised porch opens into the sitting room, with the kitchen at the rear.
A brick chimney runs from the cellar through the roof. The return passage
beside the stairs connects the floors.

| Floor | Local standing height | Details |
| --- | --- | --- |
| Cellar | −2 m | Half-blocked approach, workshop bench, shelving and storage |
| First | 2 m | Porch, hearth, kitchen table and rear door |
| Second | 6 m | Bedroom, wake beside the bed, bathroom and landing |
| Third | 10 m | Study and spare bedroom |
| Fourth | 14 m | Default wake, shovel, crates and chest |

The [first-day brief](CONCEPT.md) explains the intended mood and progression.
The original workshop forest and sun are studio scenery. The
[world recipe](world.json) defines the actual terrain pad, woodland and
road approach. The [starting locations](starts.json) share one belt.
[Encounters](encounters.json) deliberately leave the interior peaceful.
New houses have an unlocked cellar workshop chest with one pickaxe, two
hatchets and 12 cartridges each for the carbine, Ranger and handgun. The
loft chest keeps its usual loot roll. Loading a save preserves both chests.

## Woodland and the walk to the road

A private **Resume** of the same island can compare both the added trees and the understory.
Leave the grove coordinates and the house marker unchanged. The saved
tree owners still decide which mature trees stand or have been felled.
Use a matched new island only when changing the grove table.

- [Woodland layout](landscaping.json) records the stable tree slots within
  fourteen saved groves. Stems pass through the normal native surface,
  collision and harvest system. Preserve the slot numbers during revisions.
  Keep the approved `landscape` section of `world.json` in sync.
- The [planting plan](planting.gd) uses the shared [woodland kit](../../kits/woodland.gd).
  Tall hazel clusters screen the shoulders. The shorter drifts beside
  the steps keep the front door visible. Preserve both landings and the
  full 3 m corridor to the road.
- The [ground finish](ground.gdshaderinc) blends the existing grass and
  aggregate into the old gravel apron. The live road survey controls
  whether the footpath joins the pavement.
- After editing the planting plan, run the following from TerraForest.
  Verify the published planting role, the source digest and the Places
  admission against the reviewed sheet before enabling it.

```powershell
py -3 -B tools/run_godot_check.py bracken_house --headless --timeout 100 --require "BRACKEN PLANTING PASS" -- --planting
```

Check the **verge** camera from the top of the steps, **path** looking
back, **porch** facing the house and **overhead**. Verify the survey
reports a connected road on reload. A hidden road still needs an open
walking route.

## Woodcraft exterior

Bracken House is the first example of the [Woodcraft kit](../../kits/README.md#woodcraft-expansion).
Bracken uses 26 of the 28 construction parts in the separate
[pack](../../../structures/packs/woodcraft/NOTICE.md). The structural floors,
stairs, walls, gables and main roof stay on the existing block grid.
The dormer opens through the roof. The 32 main wall and gable windows
and the dormer use individual divided casements. Four cellar windows
retain the original small window.

The Smoke revision uses finely planed, grey-brown horizontal siding,
continuous corner boards and shallow floor trim. Keep the house free
of shutters, including the loft and rear wall. The two optional shutter
models remain available for other buildings. The existing base block
palette is unchanged.

The [raised porch](../../kits/README.md#raised-porch-and-stair-finish)
closes the old gaps below the deck with coursed limestone. The cap runs
around the foundation, stops on either side of the rear stone flight and
leaves all four cellar windows intact. The vents are decorative grilles.
Keep the six native stair blocks beneath the timber treads. The interior
stairs retain their existing finish.

### Workshop measurements · 1 January 2027

| Bracken House | Original | Woodcraft warm | Woodcraft Smoke |
| --- | ---: | ---: | ---: |
| Structural cells | 2,466 | 2,164 | 2,164 |
| Registered attachments | 223 | 486 | 446 |
| Restored snapshot in bytes | 32,035 | 46,981 | 44,741 |
| Stops reached | 31 | 31 | 31 |
| Movement ticks | 1,231 | 1,231 | 1,231 |
| Player movement (µs, two runs) | 148,486 / 165,442 | 149,107 / 175,390 | 146,369 / 147,410 |
| Native placement, four rotations total (µs) | 4,911 / 8,116 | 10,963 / 12,424 | 10,688 / 9,317 |
| Peak Godot static memory (approx. MiB) | 157 | 165 | 165 |

Smoke removes 28 shutter leaves and replaces the 24 short corner boards
with 12 continuous boards. Both walks restored the assembly in memory
and reached all stops. Placement still took longer than the original
block draft. These headless checks cover access. Terrain fit, gameplay
rendering costs and live startup remain unqualified.

The original recipe is in commit `360deaa5`. Local receipt IDs follow.
All three versions use the same camera transforms, sun and scenery.

| Receipts | Original | Woodcraft warm | Woodcraft Smoke |
| --- | --- | --- | --- |
| Walk 1 | `20270101T151914023787Z` | `20270101T160103354972Z` | `20270101T170057789423Z` |
| Walk 2 | `20270101T152020209114Z` | `20270101T160420032185Z` | `20270101T170408378832Z` |
| Approach, porch and rooms | `20270101T145915071497Z` | `20270101T160029637089Z` | `20270101T170022570372Z` |
| Upper floors, window, joint, gable, eaves and roof | `20270101T152313488289Z` | `20270101T155955677154Z` | `20270101T165947225786Z` |

Keep the camera key `shutters` for direct comparison with previous
captures. The high roof view shows a lighter timber strip on the warm
version. Smoke covers it with a slate return that still looks slightly
darker than the main roof at high angles.

The Woodcraft probe checks the offline builder, mesh data, icon coverage,
part identities and published roles. The house probe checks the assembly
against the Places library and rejects either shutter model. The registry
and storage probes cover the shared object paths.

### Raised porch review · 1 January 2027

The two entrance captures use the same six Godot cameras, lighting and
scenery. Compare `20270101T175456039136Z` (Smoke snapshot `0f29d8df`) with
`20270101T181517944591Z` (raised porch). The earlier cap extended into the
rear steps. The placement check rejected that layout in `20270101T175654320863Z`.
The corrected opening fits the actual two-block rear flight.

| Workshop check | Smoke snapshot | Raised porch |
| --- | ---: | ---: |
| Structural cells | 2,164 | 2,171 |
| Registered attachments | 446 | 493 |
| Restored snapshot in bytes | 44,741 | 47,798 |
| Placement across four headings (µs) | 9,692 / 9,955 | 10,059 / 8,607 |
| Original 31 stops (ticks) | 1,231 / 1,231 | 1,231 / 1,231 |
| Original route (µs) | 153,358 / 131,960 | 123,071 / 153,064 |
| Peak static memory (bytes) | 172,680,253 | 174,260,361 |

Walk receipts are `20270101T174915406826Z` and `20270101T175017907395Z`
before, then `20270101T181556233939Z` and `20270101T181639972580Z`.
After the original walk each revised run climbed on the left, crossed
the landing and descended on the right in 115 additional ticks. The
timings vary and the attachment count and memory grew. This workshop
review does not establish a performance improvement or qualify world
placement.

## Reproduce the draft

From TerraForest, use the protected runner. Build the [pack](../../../structures/packs/woodcraft/NOTICE.md)
first when its art or geometry changes. Bake the house when changing
its source layout. Then refresh the source and prefab hashes in the
[asset catalogue](../../../../authoring/assets/catalog.json) and follow
[publication](../../../../docs/ASSET_PIPELINE.md).

```powershell
py -3 -B tools/run_godot_check.py bracken_house --headless --require "BRACKEN PASS" -- --bake
py -3 -B tools/run_godot_check.py bracken_house --headless --require "BRACKEN PASS"
py -3 -B tools/run_godot_check.py places_library --headless --require "PLACES PASS"
py -3 -B tools/run_godot_check.py bracken_house --isolated-render --require "BRACKEN PASS" -- --views
py -3 -B tools/run_godot_check.py bracken_house --isolated-render --require "BRACKEN PASS" -- --views --details
py -3 -B tools/run_godot_check.py bracken_house --isolated-render --require "BRACKEN PASS" -- --views --entrance
```

The check compares the catalogue copy with the recipe, places it at four
headings, restores the unrotated assembly in memory and walks it with the
native player motor and opened doors. The render check writes six views in
its own receipt folder. Neither check needs a saved world.

For world placement use [Starting locations](../../AUTHORING.md#starting-locations-and-first-spawn).
See the [world checks](../../../../issues/places-library/BRACKEN_HOUSE_DEVELOPMENT.md)
for the browser, terrain cut, first wake and return.

## World authoring notice

The [prefab notice](NOTICE.md) covers the original workshop asset.
The Places compiler consumes that same published `prefab` role for the
starting house. Selection and world admission are separate metadata.

The original `world.json`, `starts.json`, `encounters.json` and `review.json`
were authored with Codex for the maintainer's forest bedroom brief and
are dedicated under CC0-1.0. The terrain finish reuses TerraForest's
existing grass and gravel system and shared road survey. The shader and
generated bindings use 0BSD. No external assets were imported.
