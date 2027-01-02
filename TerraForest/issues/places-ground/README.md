# Digging in planted terrain

Updated 2 January 2027. Bracken House is the reproduction site. The
player reported vegetation flashing on impact, early changes in tall
shrubs and stone impacts on a grassy lawn. Player review remains open.

## Reproduce

Start at Bracken House, take the shovel in the loft and walk down to
the lawn. Watch a distant shrub while digging beside the path. Back up
through its detail transition. Check both the sound and the inventory
after a shallow dig, then dig down to stone. Save and return.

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

Run the protected checks from TerraForest.

```powershell
py -3 -B tools/run_godot_check.py ground_cover_reuse --isolated-render --require GROUND_COVER_REUSE
py -3 -B tools/run_godot_check.py place_starts --headless --require "PLACE_STARTS failures=0"
```

## Remaining review

Old worlds retain their original materials. Replacing everything inside
an old pad could alter player construction. Any future migration needs
evidence distinguishing the original fill from subsequent edits. Inspect
long digging streaks for delayed retirement of unsupported roots and
confirm tall shrub transitions in a shared world. The automated views
cover the authored planting layer on a controlled surface. Wild tree
transitions and other graphics presets need separate evidence.
