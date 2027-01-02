# Digging in planted terrain

Updated 2 January 2027. Bracken House is the reproduction site. The
player reported vegetation flashing on impact, early changes in tall
shrubs and stone impacts on a grassy lawn. Player review remains open.

## Reproduce

Start at Bracken House, take the shovel in the loft and walk down to
the lawn. Watch a distant shrub while digging beside the path. Back up
through its detail transition. Check both the sound and the inventory
after a shallow dig, then dig down to stone. Save and return.

Watch the rim and bottom of the hole from both directions. The original
finish selected grass separately on each triangle and reapplied it on
flat cut floors. In the wild, the old mesh channel saturated after just
65 cm, so even shallow soil looked like quarried gravel.

## Changes and verification

* In `a0e200cf` the [Places planting adapter](../../addons/addon_places/runtime/landscape.gd)
  keeps the previous batches until the native root survey finishes. A
  map reset still clears them. The [woodland shader](../../addons/world_ecosystem/woodland.gdshader)
  gives enlarged shrubs longer detail transitions.
* The [render check](../../tests/ground_cover_reuse.gd) uses the published
  1,875-root Bracken plan on a controlled surface. Both original runs hid
  the plot on 12 of 12 edits. Both revised runs hid it on zero. All 16
  moving views matched the unedited control at the same wind phase.
  Removing support under a single root removed one plant. These are
  automated comparisons. There are no player-approved stills for this issue.
* [Terrain grading](../../addons/volumetric_terrain/native/core.cpp)
  filled the entire site with material 1. The ground finish covered it
  visually. The [native start test](../../tests/place_starts.gd) recorded
  a pick sound and one stone on each of three shallow digs in both
  original runs. The new site bed uses the same topsoil ID as ordinary
  digging over the top two metres. The road landing keeps hard fill.
  On seed 1703 at the test origin (736, 53, 1220), the revised site
  returned one topsoil and the digging sound at all three contacts.
  Three deeper probes returned stone. The saved field round-tripped
  byte for byte. Across 15 repetitions of the same 18 packets, median
  grading took 2.62 ms against 2.60 and 2.82 ms in the two original runs.
  The measured change in Godot static memory was 16 bytes in each run.

## Surface depth

The [terrain mesher](../../addons/volumetric_terrain/native/core.cpp)
stores signed distance below the original height in the existing vertex
colour alpha channel. Zero depth is encoded as 0.5. The range is four
metres either side of the undisturbed surface. This affects derived meshes
only. Their cache identity already includes the terrain library hash.

The [shared shader](../../addons/volumetric_terrain/terrain.gdshader)
blends from surface cover through brown soil to rock around the two-metre
material boundary. It uses the existing aggregate texture for grain.
The [Places adapter](../../addons/addon_places/runtime/landscape.gd) sends
the pad and approach from the existing survey, including their shoulders.
These adjust the undug reference once per vertex in the same order as
grading. Excavation rows such as the crypt are intentionally excluded.
Future sites using the same banks inherit this behaviour. Keep the surface
finish responsive to the shared reserved weight, including on flat floors.
The shovel contact, collision mesh positions, material IDs, sound and
host-authoritative rewards use their existing paths.

The [native root survey](../../addons/world_runtime/native/place_grounds.cpp)
used to find a replacement surface as much as 2.82 m below an authored
plant. A 60 cm cut left the test root in the hole on both control runs.
Inside the level part of either surveyed bank, a root now needs support
within 15 cm of its original height. The search uses three vertical samples
there. The outer metre and the sloped woodland keep their original search
range. Filling the hole to its former height restores support.

### Reproduction checks

Run the protected checks from TerraForest.

```powershell
py -3 -B tools/run_godot_check.py ground_cover_reuse --isolated-render --require GROUND_COVER_REUSE
py -3 -B tools/run_godot_check.py place_starts --headless --require "PLACE_STARTS failures=0"
py -3 -B tools/run_godot_check.py terrain_contact_mining --headless --require "TERRAIN_CONTACT_MINING checks="
py -3 -B tools/run_godot_check.py road_surface_paint --headless --require "ROAD_SURFACE_PAINT failures=0"
```

For matched 1080p captures, use the installed Bracken House island
[review](../places-library/BRACKEN_HOUSE_DEVELOPMENT.md) with seed 1703.
Use its private profile as the child process's APPDATA and its slot as
`$slot`. [The mining driver](../../tests/mining_saved_target.gd) refuses
ordinary profiles and checks the source hash again on exit. It loads
the game read-only and uses the equipped shovel's terrain targeting,
inventory and collision publication. One of eight lawn rays missed in
both builds. The path and wild-ground cuts each had eight contacts.

```powershell
py -3 -B tools/run_godot_check.py mining_saved_target --isolated-render --timeout 265 --require "MINING_SAVED_TARGET failures=0" -- --excavation-review --lab-exclusive-runtime --gameplay-source-slot=$slot
```

The paired reference uses commit `383f0877` with the same capture driver
mounted by the protected runner. Compare `path_surface.jpg` before any
strikes at that spot, `path_cut.jpg` beside the steps and `wild_cut.jpg`
outside the site. On this island the first two cuts together returned
15 topsoil. The wild cut brought the total to 23. Deep stone can show
at the base of the path cut. Older islands with a stone bed still yield
stone. No changes were made to saved materials.

### Local evidence on 2 January 2027

* Installed island recreation `20270102T160119963021Z` used the ordinary
  browser, verified the approach, collected the shovel and saved. Both
  versions then reopened that same private island without saving.
* Compare `reports/checks/20270102T161043974492Z` and
  `reports/checks/20270102T161614345264Z` for the six frames above.
  Repeats `20270102T161135455957Z` and `20270102T161722938649Z` agreed on
  all 23 hit coordinates and the one miss. In the undug lawn rectangle
  (807,240) to (1001,500), mean absolute RGB differences from the first
  control were 0.031 and 0.073 on a 0–255 scale for the two revised runs.
  This is a local visual check. Wind and moving shadows still vary.
* The old native depth channel failed the three-band depth test. The
  revised mesh covered all three bands with maximum error below 0.1 mm
  in the near-flat test patch before GPU quantization. The contact,
  accounting and pavement checks passed 137, 18 and all road assertions
  respectively. The startup and movement probes retain their own coverage.
* The earlier survey (`161356917928Z`, `161434157682Z`) had 312 batch
  requests per 12 refreshes. The new survey (`163413647688Z`) made 288.
  Median refresh took 1.178 ms against 1.358 and 1.924 ms. All 1,875
  uncut roots remained present, with zero visibility gaps and 16 matching
  moving views. The 60 cm lawn test now removes one plant while the same
  height change on the woodland slope retains its plant. In-process
  multiplayer checks covered host rewards and terrain replay, including
  catch-up. Separate machines and other graphics presets remain unreviewed.
* Saved-pose and flats sprints `20270102T161920375388Z` and
  `20270102T162435661756Z` recorded 1,561 and 3,564 frames. Both diagnostics
  were valid, with streamed occlusion off and no occluder uploads. Neither
  met the separate full-game capacity target. The walking policy suite
  passed 40 tests and the town sign test passed 28 checks.
* The first two control views averaged 6.29 and 6.30 ms across six
  viewport GPU medians each. Two installed runs varied between 6.22
  and 6.66 ms. An alternating check repeated the same hits on the same
  island. Discard the first timing pair (`162717483661Z`, `162824483986Z`)
  because the RTX 4050 switched from above 2 GHz to below 1 GHz.
  In the second pair (`162917580037Z`, `163011428163Z`), at the lower
  clock range, the mean of the three post-dig viewport medians was
  2.197 vs 2.157 ms CPU and 14.829 vs 14.611 ms GPU. Each view used
  24 measured frames after 12 warmup frames. All four runs added
  2, 0 and 3 draws relative to their own uncut views. Godot peak growth
  across digging varied from 14,493,314 to 14,498,656 bytes. Total process
  peaks varied with initial residency (930–963 MiB of Godot static memory).
  The change adds no vertex channels, new textures or render passes.
  These observations support unchanged digging cost at the resolution
  of these checks. They do not establish a speedup or a frame budget.

## Remaining review

Any future migration must distinguish the original fill from subsequent
player edits. Inspect long digging streaks for delayed retirement of
unsupported roots and confirm tall shrub transitions in a shared world.
The contact tests cover the level cores of surveyed banks. On slopes
and in the outer metre of a bank, plants still follow the live surface.
The visual change leaves the one-metre terrain lattice and collision
geometry in place, so the outline of a deep cut can still be angular.
