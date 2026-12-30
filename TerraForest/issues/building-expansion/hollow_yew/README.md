# Hollow Yew cemetery and crypt

**Next-generation POI · Design approved 28 December 2026 · Enabled in development on 30 December 2026**

[Native regional integration](NATIVE.md) now passes the buried roof
checks and the full temporary expedition creation task on seed 1703.
The [entrance comparisons](NATIVE.md#the-complete-entrance-including-the-road)
show the previous and revised banks in the running game with all 53
buildings loaded from temporary expedition data. The [walking test](NATIVE.md#entrance-banks)
checks both banks and all six crypt galleries. [Installed game checks](PLAY.md#installed-development-world)
cover Inhabited Island seed 1703. See the [development decision](DEVELOPMENT.md)
for the remaining timing and visual review. The original contact failures
below describe the earlier design review.

[Seven in-game comparisons](entrance.html#district) ·
[Design decision](../../../reviews/cemetery/approval.json) ·
[Author another Place](../../../addons/addon_places/AUTHORING.md) ·
[Art direction and block techniques](../../../docs/NEXT_GENERATION_POIS.md) ·
[Terrain findings](TERRAIN.md) ·
[Places integration and footing trial](PLACES.md) ·
[Sources and terms](../../../reviews/cemetery/PROVENANCE.md)

![Approved approach through the gates](images/approved/cemetery.jpg)

The player chose the [masonry bay](images/reference.jpg) as the starting
point for a cemetery with a medium underground area. The approval covers
Hollow Yew's third pass. The fieldstone cottage and green shopfront remain
rejected. The ordinary world generator does not place this site.

![Approved view along the crypt](images/approved/nave.jpg)

## [Open the six-view gallery](gallery.html)

These are private desktop Godot 4.7.2 Steam debug renders. The script assembles
the native prefab in memory, restores it, then adds a temporary woodland
surround. No world seed. Spruce and grass staging seed 7185, grave layout seed
1862. Forward+, SSAO, 4× MSAA, no occlusion. Underground views switch off the
outdoor surround and directional light and use lower ambient illumination.
[Checksums and source records](images/manifest.json) cover every captured pass.

| View | First block application | Intermediate | Approved |
|---|---|---|---|
| The approach. Thirty-three graves line the walled grounds. A granite path leads from the open gates to the mausoleum. | [First](images/first/cemetery.jpg) | [Second](images/second/cemetery.jpg) | [Approved](images/approved/cemetery.jpg) |
| The mausoleum. Limestone pilasters frame tarred pine recesses. The two central doors stand open to the stairs. | [First](images/first/portal.jpg) | [Second](images/second/portal.jpg) | [Approved](images/approved/portal.jpg) |
| The cemetery. The enclosure measures 28 × 31 metres. The surrounding woodland is a flat review setting. | [First](images/first/grounds.jpg) | [Second](images/second/grounds.jpg) | [Approved](images/approved/grounds.jpg) |
| The descent. Twenty-four stone treads descend six metres between the two upper tombs. | [First](images/first/descent.jpg) | [Second](images/second/descent.jpg) | [Approved](images/approved/descent.jpg) |
| The central aisle. Paired arches open to the galleries. The last arch frames a candlelit memorial beyond the central sarcophagus. | [First](images/first/nave.jpg) | [Second](images/second/nave.jpg) | [Approved](images/approved/nave.jpg) |
| The east gallery. Both galleries have three stone coffins and two banks of burial niches. | [First](images/first/vault.jpg) | [Second](images/second/vault.jpg) | [Approved](images/approved/vault.jpg) |

The first pass obscured relief with mist and glare. The second corrected
gallery beam orientation, brought the fieldstone up to the coping and added
two stair lights. The final pass removes the magnified lantern silhouettes on
the piers. The overview, close façade and stair framing changed. Distant
spruce count, shadow casting and lighting changed too. The ground beyond
the walls is a flat presentation surface. It ends visibly in the overview.

## Native layout and checks

The [CC0-1.0 review prefab](../../../reviews/cemetery/hollow_yew.tres) is
authored by [churchyard.py](../../../tools/block_capacity/churchyard.py).
Its 28 × 31 m enclosure has 33 grave markers and a recessed entrance with a
2 m high doorway. The 2 m wide flight descends 6 m into an irregular plan
up to 20 × 17 m. Six lateral archways connect the nave to two galleries.
Nine stone coffins include two upstairs and seven below. Four niche banks
and two candle stands frame the burial and memorial areas. The gates and
doors are static open models. All building fabric, including arches,
sills, pilasters, lintels, steps, roofing and paving, uses grid-owned cells.

The [fixture](../../../tests/cemetery_review.gd) registers 16 original model
types with NativeStaticBatch, attaches 103 instances by native identity and
places them with the block structure in one NativePrefabPlacement transaction.
New original code is 0BSD and the original authoring layout and model designs
are CC0-1.0. Texture rights and provenance remain with TerraForest's existing
E2, Town & Yard, TerraForest base, ground and spruce assets. The two timber
bays use Tarred pine. The walls use Lichen fieldstone, the trim uses coursed
limestone and the main paving uses Granite setts. No new texture layer or
third-party download. The fixture uses trial shape IDs 37, 38 and 512 and
existing finishes. The ID 199 test does not run here.

The final render (`20261228T163217929370Z`) passed 105 checks and the headless run (`20261228T163251157611Z`)
passed 93. Block snapshot hashes matched. Both checked 5,340 floor and
clearance samples across 356 positions, plus prop overlap queries at each
position. The placement checker rejected collisions before publication.
All model batches and v5 block snapshots round-tripped in memory.
14 chunks, 14 collision chunks, 7,643 block triangles, 28 jobs completed
across placement and restore. The 68 experimental cells require 10 high
planes. Total cell storage is 192 KiB. No outstanding worker or dirty chunks.

## Measurement and history

Timestamps below identify local checks under `reports/checks/`.

First pass (`20261228T162848778352Z`) and unchanged repeat (`20261228T163002584860Z`)
had identical image hashes. Timings for placement / bake / capture / restore
with second flush were 1.020 / 140.768 / .137 / 58.190 ms and
.884 / 140.518 / .134 / 60.642 ms. Second design (`20261228T163100133286Z`) and the final one
had identical block snapshots. Final times were .915 / 123.477 / .180 /
72.346 ms. Native allocation call counts and separate worker CPU time were
not measured. Net objects during placement and checks increased by 81.
The final process peaked at 635,707,392 working-set bytes. No net object
growth in the measured windows. Each receipt has adjacent results.json
with intervals, operation counts and memory samples.

| Final camera | Median viewport CPU ms | Median GPU ms | Draws | Max interval ms |
|---|---:|---:|---:|---:|
| Approach | .805 | 4.865 | 557 | 17.99 |
| Entrance | .647 | 4.921 | 407 | 18.84 |
| Overview | .689 | 5.572 | 442 | 18.37 |
| Stair | .647 | 5.559 | 608 | 17.55 |
| Aisle | .467 | 5.257 | 156 | 17.56 |
| Gallery | .231 | 2.729 | 15 | 17.28 |

Each view has 28 settling frames and 32 samples. The initial approach's
two GPU medians were 14.942 and 6.230 ms with different pass counts despite
matching pixels. The final design has different work. No gameplay performance
verdict. The first registration check (`20261228T162413034320Z`) exceeded the
per-batch streaming limit and lacked a door leaf mesh. Subsequent
placement (`20261228T162450062092Z`), rotation (`20261228T162537620806Z`),
block diagnostics (`20261228T162630815464Z`), prop (`20261228T162656817429Z`)
and niche diagnostics (`20261228T162716950655Z`) exposed overlaps.
Adjustments moved the upper and lower tombs, niche clearance, grilles,
plaque and vigil stands. The first route check (`20261228T162744762403Z`)
exceeded 4,096 samples per call. Batching then exposed a rear pier conflict (`20261228T162817071334Z`).
The final approach passes inside that pier beside a narrower central tomb.

## Reproduce and resume

From the TerraForest directory, check the authoring output, decision,
model counts, surface sources and archived views with standard Python.

    py -3 -B tools/block_capacity/verify_cemetery.py

The following two additional commands require the locally retained
engineering lab on Windows. The lab, native trial and experimental runtime
are deliberately outside the published design archive. Use the pinned
project 339bf5349a9129850458 and build da0ca3575b2da3889ade.
[Storage rules](../../../docs/DEVELOPMENT_RETENTION.md) apply. The runner
checks every input hash before and after the protected Godot process.

```powershell
py -3 -B tools/block_capacity/cemetery.py --headless
py -3 -B tools/block_capacity/cemetery.py --isolated-render
```

Before normal play, qualify the block format and ship an object registry,
interaction and lighting policy. Resolve the terrain failures, then test player
movement in both directions, physical doors, destruction, navigation, streaming
and fresh-process persistence on matched populated-world routes. The isolated
probe checks do not prove any of those integrations.
