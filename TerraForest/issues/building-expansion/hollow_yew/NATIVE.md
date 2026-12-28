# Hollow Yew · Regional integration

**28 December 2026 · Isolated generation verified · Normal activation withheld**

In the expedition recipe with seed 1703 and generator 35, the planner selects
a roadside cemetery at (1767, 50, 1010), rotation 3. Map point 7200 sits at
the front gate (1784, 50, 1011). Candidate 12 needs 2.5784 m of cut and
1.7589 m of fill. Both repeat plans retain the other 52 buildings, all 6,322
previous grade commands and the existing roads and markers byte for byte.
The site adds one lot, 59 earthworks and one marker. The region still has
17 mineral deposits. Mineral positions and the surrounding ecology need
a separate review.

The local integration is disabled in the main checkout.
The normal game has no enabled cemetery and no modified installed binaries
from this experiment. No player save or Last World selection changed.
Alder Run remains deferred.

## Terrain and runtime

The earlier [contact trial](PLACES.md) found the roof treated as paving.
A prefab declaration now assigns an explicit buried cube and a
lower air limit to each covered top. The compiler checks sort order, actual
shape, depth and obstruction. Another 28 cubes already sit under blocks.
For each of 264 exposed roof cubes the validator requires nine contacts
at the face and soil 25 cm above its centre. Separate air probes cover
the rooms below. Only the exposed surfaces generate paving cuts. The
ordinary rule still applies to every undeclared block. The published lot
passes 560 foundation, 560 deep support, 550 clearance, 6,634 surface and
interior, and 2,640 soil probes. Missing soil and a blocked gallery both
fail before publication. Removing the declaration reproduces the original
failure at (726.001, 56.98, 1118.001).

The native planner reserves both the approach and the shoulders, rejects
overlap with reserved sites and earlier earthworks, and surveys 1,668
samples per evaluated candidate. A bounded independent RNG samples road
verges and interior points. A region with no qualifying site omits the
optional cemetery. The candidate adds no resident, parking or house recipes.
The preview, generation and shared host catalog use one Places package.
The runtime switch in site.gd remains false. Preserve the authored R3
prefab and [approved views](README.md) unchanged.

The compact layout maps trial shapes 37, 38 and 512 to 37, 38 and 39.
These are the sloping sill, chamfered pilaster and bevelled lintel. New words
occupy 0xa000 through 0xb1ff in TFBL 6. The wide trial version 5 is rejected.
All earlier encodings remain 16-bit. No trial texture ID 199 is installed.
The candidate site contains 1,960 cells including four lamp pads.
Its 103 placements use 16 registered model identities, with collision,
durability, salvage definitions and room for up to three light sources in
the existing four-light resident pool. Gate wings and door leaves remain
fixed in the open pose. The chest-shaped tomb is a stone sarcophagus.

## Provenance and checks

Original integration code is 0BSD. Original authoring data and meshes are
CC0-1.0, derived locally from the approved cemetery layout and model source.
The same game texture arrays supply the material channels at runtime.
The three marker variants have an 18 cm buried base. No external assets
were added. The compact prefab SHA-256 is
`94149428368a7ef4e650823ef8674539447f2a1b156525ce0c83d08cf51ea437`.
The prop archive from 20261228T175804718999Z has SHA-256
`9aaf68f8bb65381940bf1fc646c7db589c043484502b2a6f13f9c70854ceb934`.

Receipts are retained under reports/checks. World checks used the
protected runner and private desktop. No visible launch or external input.

- 20261228T175615512019Z, 20261228T175804718999Z and 20261228T181722652987Z
  give identical structure hashes for all 12 seed and rotation pairs on
  generator 19. The last run also checks native destruction of a sill,
  removal of a grave marker and restoration of the altered archive.
- 20261228T180432272800Z reopens the earlier local fixture, walks the real
  player down and up the stairs and through both sides of all three
  cross-aisles, then retires and reloads distant collision. The 1,579-tick
  walk ends 3.3 mm above the surveyed ground. Earlier failures
  20261228T175943683017Z and 20261228T180041282116Z identified the needed
  gameplay collision mask and the difference between paving and natural
  ground. The earlier image set 20261228T180004569388Z used review lighting
  and a plain terrain material. It is not the final regional appearance.
- Installed writer controls 20261228T181947736292Z and 20261228T182021466995Z
  and candidate readers 20261228T182202652140Z and 20261228T182253326856Z
  preserve all 45,056 legacy combinations and leave the new model sets
  empty. The full candidate checks 49,664 combinations and invalid words.
  Ordinary-project load check 20261228T182500808152Z keeps 36 shapes.
- The independent regional archive 20261228T182326003246Z contains four
  real sections, with terrain, structures, generated_region and world_recipe_v1.
  The 36,169,006-byte file passed an independent header, digest and section
  check. Only Hollow Yew was published into that structure store. The
  surrounding districts are planned and graded. This fixture is not a
  fully populated game save.

## Cost and rejected evidence

| Private receipt | Planner ms | Grading ms | Peak private bytes | Existing lots plus cemetery |
| --- | ---: | ---: | ---: | ---: |
| 20261228T181746823969Z | 60371 | 3788 | 207237120 | 52 |
| 20261228T181940392800Z | 90819 | 4991 | 208150528 | 52 |
| 20261228T181357880639Z | 62598 | 3791 | 206958592 | 53 |
| 20261228T182202783953Z | 61743 | 5794 | 207417344 | 53 |

Planner and grading columns are elapsed worker microseconds converted to
milliseconds. These comparisons use the same staged binaries with the site
disabled or enabled. The native lot validation took 2.535 and 3.788 ms,
publication 2.703 and 2.721 ms. Static peak allocation for the two controls
was 109,629,474 bytes and the second candidate reached 109,842,689 bytes.
Other jobs overlapped. Grading exceeded the control range in one repeat.
There is no isolated allocator trace or comparable populated-route GPU cost.
These numbers do not clear the frame gate.

Rejected regional fixture attempts 20261228T180913350245Z and
20261228T181121335683Z exposed missing pack assets and rail resources.
The repaired fixture validates its dependencies. The first pair of logs
exceeded the run estimate and is counted in the approved storage ceiling.
A 16 m vertical test request failed at 20261228T182340043677Z and
20261228T182357376414Z. The corrected test requests aligned 32 m slabs.
The combined planning and graphics run also hit 11,158,118,400 bytes
private commit and 4,248,862,720 GPU bytes. Keep that failure visible.
The runner now separates headless planning from rendering a prior archive.
The combined run exceeded the RAM gate of 6 GiB. Investigate planning with
the full game renderer before using this path in regular generation.

## Resume in the same checkout

Run from TerraForest with the [storage limits](../../../docs/DEVELOPMENT_RETENTION.md).
The private ABI build is c86ed8c766dc28f8b563 and the active fixture is
cb41154e3f0620bb713f. The native lab and unqualified integration changes
remain local. The read-only verifier needs the pinned receipts.

```powershell
py -3 -B addons/addon_places/tools/check.py
py -3 -B addons/addon_places/tools/compile_hollow_yew.py
py -3 -B tools/block_capacity/verify_yew_native.py
py -3 -B tools/block_capacity/yew_check.py c86ed8c766dc28f8b563 reopen --prior 20261228T182326003246Z
py -3 -B tools/block_capacity/yew_check.py c86ed8c766dc28f8b563 replay-view --prior 20261228T182326003246Z
py -3 -B tools/block_capacity/yew_check.py c86ed8c766dc28f8b563 restore --prior 20261228T181722652987Z
```

Rebuild by hash with `py -3 -B tools/block_capacity/yew_build.py` only if
inputs changed. For a fresh measurement use the resulting key and modes
ordinary, baseline twice, region twice, island, survey and create. The save
mode refuses to overwrite an existing regional checkpoint. The original
installed writer is invoked with
`py -3 -B tools/run_godot_check.py hollow_yew_bench --headless --require "HOLLOW YEW PASS legacy"`.
Pass its receipt to the private check with `legacy --prior <receipt>`.

## Release decision

The disk fell below the 2 GiB hard reserve before regional replay. No
cleanup was authorized. Resume with the saved archive above once the
reserve is available. Verify the fresh process, the rotated walk, native
lights, vegetation and terrain transition views. Confirm the marker,
entrance, doors, repair, damage and stream-out on a populated route.
Repeat on other supported recipes, including island water and shore
checks. Validate ordinary creation, addon switching, older real saves,
Last World and release binaries. Resolve the combined-render memory
failure and collect matched CPU, allocation, GPU and frame evidence
before enabling or committing the runtime.
