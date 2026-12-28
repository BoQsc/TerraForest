# Hollow Yew in Places

**28 December 2026 · Design approved · Isolated contact trial passed · World placement blocked**

[Authoring record](../../../addons/addon_places/next/hollow_yew/place.json) ·
[Approved R3](../../../reviews/cemetery/approval.json) ·
[Initial terrain failures](TERRAIN.md) · [Paired survey data](places_contact.json)

The Places browser lists Hollow Yew first under Next generation as a reference.
The [design gallery](gallery.html) remains the visual authority. The isolated
changes below need a new in-world review. No live registration, shape upgrade
or save conversion is part of the library.

## What changed in the fixture

The original 1,956 cells and 103 attachments are unchanged on disk. A native
block query found two of the four gate lamps already standing on paving.
Terrain alone could not detect this. Four additional paving cells support
the other two lamps. A stone extension under each of the 33 grave markers
reaches 180 mm below its base in local model space.

The first rebuild cleared attachments when configuring the new cell array
(`20261228T171341007528Z`). The revised copy explicitly restores and compares
all 103 attachments. The 50 mm footing attempt (`20261228T171410661293Z`)
still missed 54 support samples per site. The deeper footing resolved these
samples. Neither attempt changed the approval archive.

In the isolated build the resulting 1,960-cell prefab opened in a native
authoring document. Its exported in-memory copy retained the records,
object identities and transforms. The test placed the candidate at a local
origin and used native rotated masks and transformed probes at 12 terrain
sites. It did not stream 12 buildings into a running game.

## Repeated evidence

Each of two private-desktop runs made 3,756 checks on generator 19 with
seeds 1703, 42 and 0, each in four orientations. The complete site results
matched after excluding elapsed time. Each fresh TerrainCore replay matched
20,190 sampled densities. The block sample under each lamp used the same
local structural geometry in all orientations.

| Per site | Samples | Misses |
|---|---:|---:|
| Grave footing | 5,049 | 0 |
| Lamp base on blocks | 32 | 0 |
| Exposed surfaces | 5,554 | 0 |
| Buried roof contact | 2,376 | 0 |
| Soil over crypt | 198 | 0 |
| Gate, stair and nave clearance | 3,000 | 0 |
| Six side routes | 1,440 | 0 |
| Ordinary surface rule, including the roof | 7,930 | **2,376** |

The last row overlaps the others. The ordinary rule expects air over every
surface it selects, including the roof that needs soil over it. Every failure
fell within the authored roof spans. Removing that soil would expose the
crypt. The stock validator still runs unchanged. The trial reports the
conflict and cannot authorize placement.

The local reproduction command is `py -3 -B tools/block_capacity/places_fit.py`
in the integration workspace, with the existing hash-pinned trial fixture,
local survey scripts and storage admission. The native experiment and helper
are uncommitted. The paired evidence records input hashes and receipts
`20261228T171520127861Z` and `20261228T171615597003Z`. The source check in
[Places](../../../addons/addon_places/README.md) verifies that this evidence
still matches the approval and trial record without needing the build.

## Return criteria before another next-generation site

1. Give the generation planner explicit ownership for covered faces. Validate
   soil on the designated roof, air on exposed surfaces and interior headroom.
   Reject a missing roof, soil in a passage or an obstructed stair. Re-run
   both ordinary and covered designs on the same terrain and prove the other
   sites and reservations stay correct. Check water, roads and the outer blend.
2. Prove compatible packing, cost and save round trips for profiles 37, 38
   and 512 and the five finishes. The design has 68 cells using these
   profiles. Register all 16 prop types with stable identities, collision,
   interactions and damage. Do not silently drop unsupported objects.
3. Exercise the actual controller in both directions. Check lighting, loot,
   destruction, streaming out and back, and restore in a fresh process. Match
   deterministic work, CPU, GPU and memory against the unchanged generator
   twice before enabling world generation. Preserve the existing save path.
4. Review the real generated site and new contact geometry against R3 before
   promotion. Hollow Yew is first in line. Alder Run has no entry or spawn.
