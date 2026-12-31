# Isolated native block capacity trial

This is a historical engineering experiment for TerraForest. The installed addons,
their activation, generated buildings, inventory and player saves stay untouched.
Only a disposable Godot project loads the two experimental debug extensions.
The [review](../../issues/building-expansion/block_capacity/README.md) records
the tested build and the remaining work. There is no installation step.

## Compatibility with the installed runtime

The 31 December checkpoint preserves the trial and the evidence readers.
The source overlay expects the intermediate Town & Yard layout with 36
shapes. Commit `6900d705` integrated a 39-shape layout for Places. On that
tree `build.py` stops at `block_word.hpp:1` before compilation. Keep this
guard. The parent of that commit also lacks part of the intermediate layout.
Use the [Places tools](../../addons/addon_places/AUTHORING.md) for current
work. Before rerunning the trial, recover its matching source inputs or
review and rebase all 12 patch targets, then repeat the compatibility and
cost checks. No new trial binary is included.

The following checks read the retained local evidence without building or
opening a world.

```powershell
py -3 -B tools/block_capacity/verify_cemetery.py
py -3 -B tools/block_capacity/verify_yew_native.py
```

## Historical reproduction commands for the matching inputs on Windows

Use the matching installed native debug build and SDK. The first command checks
both installed builds under the native lease. It reuses the matching experiment
or prints the directory of a new one. Use the printed hash in place of the one
below if the inputs have changed. A patch context mismatch stops the build.

```powershell
py -3 -B tools/block_capacity/build.py
$trial = "da0ca3575b2da3889ade"
py -3 -B tools/block_capacity/check.py baseline --headless
py -3 -B tools/block_capacity/check.py $trial --headless
py -3 -B tools/block_capacity/check.py baseline --isolated-render
py -3 -B tools/block_capacity/check.py $trial --isolated-render
```

For a timing comparison, repeat the controls and alternate versions serially.
Pass stamps of the same mode to `compare.py`, installed first. For the existing evidence
this needs no new build, graphics work, or report space.

```powershell
py -3 -B tools/block_capacity/compare.py 20261228T152123987744Z 20261228T152151427267Z 20261228T152222374675Z 20261228T152242805891Z
py -3 -B tools/block_capacity/compare.py 20261228T152355672325Z 20261228T152411530958Z 20261228T152430034909Z 20261228T152447683790Z
```

The [driver](../../tests/block_capacity.gd) uses the protected check runner,
a temporary slot, in-memory cell arrays and a fixed camera. The tiny project
contains extension descriptors, debug DLLs, the base and expansion arrays and
nine E2 prefab resources. There is no main scene, saved game or attached model
population. Receipt identifiers cover the engine, script, binary pair and inputs.
Check [retention](../../docs/DEVELOPMENT_RETENTION.md) before allocating output.

## Implementation

- `native.patch` applies to exact original lines in memory. The builder emits
  the changed translation units and their altered include paths under the
  admitted build directory. It links the normal objects wherever dependencies
  are unchanged. Both structures and player_runtime use the same word decoder.
  Do not apply this patch to the checkout or deploy either test binary.
- `capacity_word.hpp` calls the original codec for old values. An extended
  value has bit 24 set, shape minus one in bits 0–8, rotation in 9–13,
  physical material in 14–15 and finish plus one in 16–23. A base material
  uses finish −1. IDs 0–14 keep their meanings and 15–254 are available
  separately. A canonical re-encode rejects aliases. Only registered shapes
  are valid. Define their geometry in `capacity_shapes.inc` and update
  `known_shape` together. The three examples use the native convex clipping,
  rotations, selection, preview and solid tests.
- `capacity_cells.hpp` retains the 4,096 low words. A chunk adds a private
  high plane on its first extended edit and releases it after the last removal.
  Copies own their data. Existing chunks use the original 8 KiB cell payload.
  The trial adds metadata, wider job inputs and larger history records.
- Original-only snapshots keep TFBL versions 1–4. In v5, a reserved 0xffff
  word in a run precedes one little-endian 32-bit value. An initial zero run
  indicates a dense 4,096-word chunk when run encoding would exceed 16 KiB.
  The 34 MiB bound and checksum still apply. Edit patches use v1 for compact
  data and v2 for 32-bit data. **Never send v5 or v2 edits to the live game.**
- `capacity_surfaces.inc` binds a fixed list of unique extra IDs, 512 × 512
  RGB8 mip chains and metal flags once per empty visual world. Its GPU array
  is sized to that list. Existing packs keep their samplers and IDs. Mesh
  simplification temporarily maps extended finishes to available local codes.
  Publication maps the permanent IDs to actual GPU slots, preserving the plate
  joint flag. The diagnostic grid reverses the binding order and checks both
  mesh codes and all 200 GPU layers. It creates no reusable artwork.

## Limits

This tests the block engine. The caller must supply a complete binding list.
An unbound finish can be stored but its mesh cannot publish. Before any normal
use, validate missing packs before placement and restore, assign stable asset
identities, provide map and UV rules and test load, unload and palette changes.
Keep the trial isolated until the visual and performance reviews are complete.
