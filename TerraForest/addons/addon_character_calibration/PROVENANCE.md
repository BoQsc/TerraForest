# Character calibration source

The supplied `TerraForest_v0.17_R3_OneRecorder.zip` has SHA-256
`1529b214329045f71c8b68741c7cce945d850c1ff9ab2daa6b099871bd066814`.
The original TerraForest character restart work was prepared with OpenAI
ChatGPT on 20 December 2026. See [the supplied rights record](RIGHTS.md)
and [0BSD text](LICENSE-0BSD.txt).

From `TerraForest_017_R3/addons/character_calibration/`, this development
addon keeps the H01 mannequin, presentation, geometry, scale, course,
field data definition, bench, motor, yard scene and their resource identities.
Scripts are 0BSD. Original scene data, geometry, poses, UIDs, dimensions
and text are CC0-1.0. The yard controller and course paths are adapted
for this project. The field is built from the supplied generator. The
standalone recorder, Windows tools, project configuration and launcher
remain in the supplied archive.

The R3 yard's camera, stance, arm and foot probes, pose publication
and interpolation now live in `player_view.gd` and `player_view.tscn`.
The yard and the in-world toggle instantiate this same component. The
standalone motor can attach to the existing world capsule. The new scene
data and original measurements are CC0-1.0. Integration code, settings,
tests and yard changes are 0BSD, prepared with Codex for the request to
compare the entire lab player with the original TerraForest character.
No production character mesh was copied into the lab.

The 2026-12-21 ladder and item stations reference TerraForest's existing
`addons/structures/prefabs/ladder_model.tres` and the models resolved by
`addons/player_runtime/item_models.gd` under their existing terms. See
[current tool sources](../player_runtime/art/drops/CURRENT_TOOLS_PROVENANCE.md).
The rack contains no duplicated tool assets. Original fixture dimensions,
the hand pose and studio reference setup are CC0-1.0, with 0BSD code.
The T-pose image renders H01 in Godot with its existing shell materials.

The additional `survivor.res` is a CC0-1.0 character with embedded
0BSD arm, neck and eye shaders. The [source record](../../authoring/lab_survivor/README.md)
identifies the original GLB, all four texture inputs, their hashes, the
user's CC0 design reference, authoring process and build commands.
The new model shares the lab's pose markers. H01 remains available.
