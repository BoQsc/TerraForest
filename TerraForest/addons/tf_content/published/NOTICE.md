# Published model data

The two weapon resources, silhouettes and thumbnails are offline derivatives of
Clyoan's CC0-1.0 [KORVEN Lite and VORAN](../../addon_clyoan_weapons/NOTICE.md)
from public edition 01, v2026.12.26. The [catalog](../../../authoring/assets/catalog.json)
pairs the upstream GLB digests with the approved first-person takes. The
[receipt](../../../authoring/assets/publication.json) records the inputs and outputs.
The original fitting, outline and index data by TerraForest contributors with
Codex are dedicated under CC0-1.0. Preserve the upstream terms and notices.
The separate [Survivor action rig](../../addon_character_calibration/anatomy/firearm_action.scn)
preserves only the skeleton and clips of the existing [CC0 PX9 package](../../characters/runtime/px9/PROVENANCE.json)
for compatibility with the current movement tracks. Its source hash is stored
in the scene. The [specialist bake](../../../tests/bake_weapon_action.gd)
rejects a mismatch with the reviewed movement library and excludes all meshes.

These resources are game data. The build recipe and GLBs stay in the source tree.

The shared pickup batch combines the two weapon profiles with the existing
TerraForest apple and pouch. The seven supply meshes preserve the original
[procedural geometry](../../../tools/pickup_meshes.gd) formerly built in
`addons/player_runtime/item_models.gd` (revision da9bc15c). The existing
0BSD source terms are unchanged. New original baked data is CC0-1.0.
