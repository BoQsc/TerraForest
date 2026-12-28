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

## Reopening the regional archive

The fresh Godot process in 20261228T191257549839Z passed 187 checks
with the same checkpoint and build. A corrupt archive was refused. The
rotated approach, stair descent, six side galleries and return take
1,579 simulated physics ticks. Collision retires and reloads. The
replayed structure bytes and map marker match the generated survey.

The independent replay in 20261228T191656530145Z passed 169 checks.
It uses generated terrain, production materials and the shared four-light
pool, with a review camera and sky. Its peak was 1,530,761,216 private
bytes and 663,052,288 dedicated GPU bytes. Each view has 32 samples.
CPU and GPU medians are renderer timings in ms, excluding world creation.

| Replay view | CPU | GPU | Draws | Active lights |
| --- | ---: | ---: | ---: | ---: |
| [Grounds](../../../reports/checks/20261228T191656530145Z/grounds.jpg) | 0.818 | 2.629 | 319 | 0 |
| [Court](../../../reports/checks/20261228T191656530145Z/cemetery.jpg) | 0.846 | 2.780 | 330 | 4 |
| [Stairs](../../../reports/checks/20261228T191656530145Z/descent.jpg) | 0.829 | 4.311 | 477 | 4 |
| [Crypt](../../../reports/checks/20261228T191656530145Z/nave.jpg) | 0.412 | 2.673 | 49 | 4 |

### Game scene

The process-local descriptor pack makes both script preloads and direct
extension-manager requests use the same three native components. The
first attempts (20261228T191713059408Z and 20261228T192526543087Z)
registered duplicate classes. After matching the resource paths, the
game restored the region, but 20261228T192707510090Z timed out.
20261228T193015478632Z identified the visual preparation stall. The
inline checkpoint has no regional index. A read-only archive can open
without one, but the paging worker cannot start with a null store.
Use the native store to initialize an empty companion catalog in the
private fixture. All inline records must remain in the original file.
Never fabricate a missing catalog for a checkpoint with external records.

With the catalog, 20261228T193711627043Z and 20261228T193954775783Z
both reached gameplay at (1788, 49.82136, 1011). The actual
demo/world.tscn prepared 152 collections, 103 model records and 16 mesh
pages. The world marker resolves to the gate. The production lighting
pool has eight sources and a four-light limit. Vegetation, boulders,
terrain, HUD and terrain collision are active. The first detached crypt
camera exposed the normally hidden first-person body. Retain that
[rejected framing](../../../reports/checks/20261228T193711627043Z/crypt.jpg).
The second run uses the player's camera at three stops, with temporary
relocation for the stairs and crypt. Its peak was 3,982,413,824 private
bytes and 1,493,438,464 dedicated GPU bytes. The loading artwork emits
an existing raw PNG warning about export. These are source-project runs.

| In-game views, seed 1703 | What to check |
| --- | --- |
| [Gate](../../../reports/checks/20261228T193954775783Z/player.jpg) | First-person approach from four metres outside |
| [Courtyard](../../../reports/checks/20261228T193954775783Z/courtyard.jpg) | Detached view of the graves and mausoleum |
| [Grounds](../../../reports/checks/20261228T193954775783Z/grounds.jpg) | Detached view of the visible rectangular clearing and grass transition |
| [Stairs](../../../reports/checks/20261228T193954775783Z/stairs.jpg) | First-person threshold above the buried roof |
| [Crypt](../../../reports/checks/20261228T193954775783Z/crypt.jpg) | First-person arrival under the vault |

### Publication alongside other buildings

20261228T194214465404Z ran the expedition planner with its candidate
default, the game catalog and the same lot selection function used by
the world creation task. It placed 50 settlement lots and the cemetery
in one transaction sequence, for 84,573 cells and 103 cemetery props.
Two watchtowers have a separate publication step. Only the original
settlement lots are passed to household, reinforcement, lighting and
parking generation. The 490,563-byte structure snapshot restored exactly.
The private process peaked at 616,669,184 bytes. Validation used 82,508
microseconds and publication 1,026,094 microseconds on that run.

Keep the rejected 20261228T193741148530Z. A canonical DLL path in the
cache key identifies the installed library even when the descriptor
points to a private build. The follow-up reproduces that raw digest,
then changes only the structures DLL hash in a copy of the key and checks
the entire serialized plan against the original private planner. Both
runs have the same structure digest. 20261228T194131899825Z caught a
test script variable collision before the successful rerun.

### Temporary world creation

20261228T194518915842Z ran generate_world_task.gd from a cold plan to
the validated starting area with Hollow Yew enabled for that process.
Use expedition defaults, terrain generator 35 and seed 1703. The task
graded 6,398 edits, baked 15 lakes, placed 51 lots and two watchtowers,
stocked homes and published navigation. It finished with 18 places and
3,608 roads. The marker points at the gate. All 103 props are present.
The gameplay screenshots above come from a separate run. This headless
test creates the populated world in memory and closes it without saving.
The survey cache, identity, placement and arrival records live under
scene_review/generation/<receipt> inside the private fixture.

The task uses the normal planner, offline earthworks and native placement,
with a private survey folder and an uncached plan. Browser save, location
reset baselines, map cache handoff, Last World and later live switches
remain outside that test. Generation and gameplay on one populated save
still need a matched end-to-end comparison.

### Whole generation comparison

The two installed controls and the private candidate use the same
seed, options and temporary world creation task. Comparing their stored
outputs after excluding profiling fields gives identical contact checks
for all 50 settlement lots, home sleepers, parking, exploration sites,
lighting, outdoor placements, door reinforcement and lock assignments.
The 3,608 roads and the original 17 map entries also match after removing
only point 7200. The cemetery adds one map entry, 1,960 cells and 59
terrain edits.

| Receipt | Buildings | CPU s | Grading ms | Placement ms | Peak private bytes | Peak Godot bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 20261228T194854280510Z | 52 | 59.33 | 3764.61 | 1178.26 | 1482391552 | 1103757984 |
| 20261228T195034456193Z | 52 | 61.00 | 4992.55 | 1092.44 | 1473458176 | 1103742616 |
| 20261228T195156586780Z | 53 | 90.33 | 6944.44 | 1375.46 | 1661775872 | 1249986188 |

CPU is full child process kernel plus user time. Grading and placement
are native worker and publication elapsed times. Godot allocation before
the task was 68,095,354 bytes for each control and 212,272,839 bytes on
the candidate. The process-local package mount had already completed.
The controls started without that mount. This makes the whole-process
comparison unsuitable for attributing the difference to the site.
Concurrent Godot work also affected the wall times. The next repeat was
refused before launch at 4,632,771,641 shared report bytes. Retain the
failure and use identical loading paths for the next pair. These are
headless checks. GPU and populated gameplay route costs remain open.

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
py -3 -B tools/block_capacity/yew_game.py --control
py -3 -B tools/block_capacity/yew_game.py --control
py -3 -B tools/block_capacity/yew_game.py --generate
py -3 -B tools/block_capacity/yew_game.py --generate
py -3 -B tools/block_capacity/yew_game.py --batch
py -3 -B tools/block_capacity/yew_game.py --isolated-render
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

The earlier disk shortage delayed the fresh process and render checks.
The reopened archive now passes those separate checks. Confirm the marker,
entrance, doors, repair, damage and stream-out on a populated route.
Repeat on other supported recipes, including island water and shore
checks. Validate ordinary creation, addon switching, older real saves,
Last World and release binaries. Resolve the combined-render memory
failure and collect matched CPU, allocation, GPU and frame evidence
before enabling or committing the runtime.
