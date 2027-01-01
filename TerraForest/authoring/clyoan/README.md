# Clyoan source library

These are authoring inputs for the [migration register](../../docs/DEPRECATIONS.md).
Keep this directory outside Godot imports and exports. The live weapon
addon has its own [published assets](../../addons/addon_clyoan_weapons/NOTICE.md).

| Package | GLBs | Contents |
| --- | ---: | --- |
| [Furniture and props 04](props/PROVENANCE.txt) | 9 | Two doors and IRONVAULT in static and animated versions, bookcase, table and chair |
| [Vehicles 01](vehicles/PROVENANCE.txt) | 2 | SUV 06 static and animated |
| [Environment 03](environment/PROVENANCE.txt) | 13 | Twelve trees and a saguaro |
| [Animals 01](animals/PROVENANCE.txt) | 1 | Wolf 01, static and unrigged |
| [Weapons 01](weapons/PROVENANCE.txt) | 13 | VORAN and KORVEN variants, including the separate sight and three previously imported models |

## Review and migration

From TerraForest, run the [source check](../../tests/clyoan_sources.gd).
It checks licenses against recorded digests, opens each GLB with Godot's
GLTFDocument and compares imported animation counts with the GLB. The
rendered mode also captures a labelled sheet of eight static models.

```powershell
py -3 -B tools/run_godot_check.py clyoan_sources --headless --require "CLYOAN PASS"
py -3 -B tools/run_godot_check.py clyoan_sources --isolated-render --require "CLYOAN PASS"
```

In the [31 December source review](../../reports/checks/20261231T081452999738Z/run.json)
Godot loaded 38 GLBs. The [review sheet](../../reports/checks/20261231T081452999738Z/clyoan.jpg)
shows both doors, the bookcase, safe, table, chair, SUV and wolf at
independent scales. All eight were visible with their materials. The
wolf's coat appears speckled at this size. Motion playback, other angles,
forest and weapon visuals, collision and gameplay costs were outside this
review. The [old BG5 group](../../docs/evidence/bg5_runtime/preview_pack/closed.png)
shows the original five in their fitted sizes.

The [source log](../../reports/checks/20261231T081452999738Z/console.log)
gives the following closed bounds in metres, ordered width × height × depth.
Use the [published mesh checks](../../docs/WORLD_PROP_MIGRATION.md) and
saved keys for placement tests.

| Model | Source bounds | Integration work |
| --- | --- | --- |
| Weathered Door 02 | 1.104 × 2.204 × 0.203 | Separate the frame from the right hinge, six-board leaf, levers and spring latch. |
| Walnut Door 03 | 1.110 × 2.209 × 0.216 | Use its own right hinge and two-panel leaf. Both bounds include stationary casing. |
| Library Bookcase 04 | 1.456 × 2.250 × 0.486 | Fit the existing 1.2 × 1.8 × 0.4 bay and check each shelf. |
| Walnut Table 05 | 1.860 × 0.750 × 0.960 | Match the current 0.8 m top and check leg contacts. |
| Walnut Chair 01B | 0.474 × 0.944 × 0.510 | Verify the front and back at the 0.48 m footprint. |
| IRONVAULT M-420 | 0.560 × 0.708 × 0.528 | The wooden chest is 1.22 m wide. Keep the safe separate. The [cedar chest](../../addons/structures/props/PROVENANCE.md) retains the wood recipe and storage key. |
| SUV 06 | 4.677 × 1.879 × 2.112 | The long axis is X. Bind each wheel assembly and the front left door before rebuilding the parked prototype. |

The [Ranger controller](../../addons/tf_ranger/car.gd) looks for individual
meshes such as `Wheel_Front_Left` and `Door_Front_Left`. SUV 06 animates
`Roll | Front L` under a steering knuckle and `Door | Front L` as a group.
The offline builder combines the wheel groups and places the driver door,
its mirror and glazing on the gameplay hinge. The other doors and handwheel
stay at rest. The game controls steering, suspension, access and damage.

## Intake

Source is [Clyoan via Federic20-collab, public release v2026.12.26](https://github.com/Federic20-collab/Clyoan-3D-Assets/releases/tag/v2026.12.26).
The 7z SHA-256 is `e64976b0fedf702839b8150b40bdad51be06a165b67118e137c0d424247648f4`.
The [catalog](catalog.json) records each category archive and the GLB
rows from its MANIFEST.csv, including the original path, purpose, terms,
size, digest and destination relative to TerraForest. The three matching
[weapon inputs](../ranged_weapons/NOTICE.md#clyoan--public-edition-01)
remain at their existing paths. All models are copied byte for byte.
The upstream packages retain the editable Blender scenes.

Clyoan dedicates the original art and data under [CC0-1.0](LICENSES/CC0-1.0.txt)
to the extent of rights held. Each package's LICENSE.txt and PROVENANCE.txt
are preserved unchanged. The five identical legal texts share one copy.
Third-party rights, software, marks and names remain outside the grant.
The records describe generated design references, AI-assisted authoring
and procedural materials. No concept images, previews, tools, verifier
code or third-party software are included. Python and curl were external
intake tools. Original licenses remain in force. The credits identify the adapted art.

For an update, verify the release digest and category checksums against
the upstream tag. Check every model's manifest row and notice before
copying it. Recheck terms, provenance, all destinations and the
[contribution rules](../../CONTRIBUTING.md) for each new revision.
