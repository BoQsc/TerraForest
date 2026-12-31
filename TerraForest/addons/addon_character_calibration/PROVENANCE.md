# Character calibration source

[The multiplayer motion library](anatomy/firearm_motion.res) is a compiled
derivative of existing CC0 equipment and motion in `addons/characters/runtime`.
[The sampler](../../authoring/survivor_controls/firearms.gd) reads the R11
carbine surfaces and action trajectories and the PX9 item mount. The
[R11 handoff](../characters/runtime/px9/reference/Human_R11_HANDOFF.md),
[PX9 notices](../characters/runtime/px9/THIRD_PARTY_NOTICES.txt) and
[Ranger dedication](../characters/runtime/assets/Ranger.LICENSE.txt)
retain the source terms. The check verifies the complete SHA-256 values
stored in the motion library for these inputs.

| Input | SHA-256 prefix |
|---|---|
| assets/Human.r11.glb | `0dc8fdbcfac451f6` |
| px9/Human.px9_eclipse.res | `38cc90ee77a8136b` |
| px9/item_px9.json | `38efa6c6305e939b` |
| px9/PX9_Eclipse_FP.glb | `ae41ea1651ba958d` |

TerraForest contributors with OpenAI Codex wrote the adapter and checks
under 0BSD. New grip placement data and Godot renders are CC0-1.0.
The compiled weapon movements contain no player skin or body meshes.

TerraForest contributors with OpenAI Codex authored the diagonal and
wide grip pickaxe motion in `anatomy/haft.gd` and `anatomy/pickaxe.gd` and the comparison
in `tests/pick_drive.gd`. Original code is 0BSD and the original motion
is CC0-1.0. The comparison uses the existing pickaxe, hand meshes,
stone and impact sounds under their existing terms.

TerraForest contributors with OpenAI Codex authored the shovel poses,
soil geometry, debris and three synthesized digging cues in
`anatomy/spade.gd`, `anatomy/pickaxe.gd` and `anatomy/soil_bed.gd`,
and the paired choreography in `tests/shovel_study.gd`. Original code
is 0BSD. Original motion, procedural art and sound are CC0-1.0.
The existing shovel, hands, actors and impact and vocal recordings
retain their existing terms. No new external material.

TerraForest contributors with OpenAI Codex authored the supporting wrist
motion in `anatomy/haft.gd` and `anatomy/pickaxe.gd` and the paired grip
review in `tests/pick_drive.gd`. Original motion data is CC0-1.0 and
code is 0BSD. The trial uses the existing sliding hand fits, tools and
yard sound cues under their existing terms. No new external material.

TerraForest contributors with OpenAI Codex authored the two-handed
diagonal axe motion, grip timing and material responses in
`anatomy/haft.gd` and `anatomy/pickaxe.gd` and the paired choreography
in `tests/pick_drive.gd`. Original motion data is CC0-1.0 and code is
0BSD. The trial reuses the lab axe, hands, survivor, Zombie A, Stillwood
cuts, timber break and contact sounds under their existing terms.

The first-person arm reference and matched stance checks are original
TerraForest work with OpenAI Codex. New code is 0BSD and the test
choreography in `tests/pick_drive.gd` is CC0-1.0. The comparison uses the
existing gestures, fitted hands, clothing, equipment and impact effects.

TerraForest contributors with OpenAI Codex authored the working crouch,
two-handed full-body pickaxe movement and paired view choreography in
`anatomy/crouch.gd`, `anatomy/pickaxe.gd` and `tests/pick_drive.gd` as
original CC0-1.0 motion data. New code is 0BSD. The trial reuses the
existing arm renderer, fitted survivor, sliding grips, pickaxe and
material sounds under their existing terms. No new external assets.

TerraForest contributors with OpenAI Codex authored the three experimental
first-person stances in `anatomy/crouch.gd` and the paired camera choreography
in `tests/pick_drive.gd` as CC0-1.0 motion data. New code is 0BSD. The
comparison uses the existing survivor and both tools under their existing terms.

TerraForest contributors with OpenAI Codex authored the material contact
trial. The log, splinters, sparks and four synthesized contact sounds
in `anatomy/pick_stone.gd`, rebound motion and `tests/pick_drive.gd`
comparison choreography are original CC0-1.0 material. Code is 0BSD.
The existing granite, wood and stone damage table, tool models, hand
fits, pick sounds and Zombie A vocals retain their existing terms.

The material trial also plays the project's existing [Stillwood recordings](../stillwood/NOTICE.txt)
from `addons/stillwood/library.res`. It reuses the CC0-1.0 `work/chop`,
`work/beam` and `work/hammer` groups. The chop skips the
first 228 ms in memory to align the cut with contact. Synthesized timber
sounds remain available if the bank is missing or incompatible.
The held stroke and body impact
checks use original TerraForest choreography with OpenAI Codex (CC0-1.0)
and 0BSD code.

The [timber break](anatomy/foley/NOTICE.txt) combines a new OpenAI Sound
recording of a broken post with the project's CC0-1.0 pine impact,
kindling snap, tree fall and beam recordings. The [edit](../../authoring/lab_survivor/timber/cut.py)
renders a 1.4 s, 48 kHz mono WAV with room for the tool impact at the start.
The original prompt, source hashes and master are under
`authoring/lab_survivor/timber`. The lab uses the rendered WAV directly.

The F8 pickaxe downswing, shorter shoulder release, unopposed recovery,
impact timing and `tests/pick_drive.gd` choreography are original TerraForest work with
OpenAI Codex. The code is 0BSD and the motion is CC0-1.0. The lift,
grip, tool and audio use existing project material.

The revised first-person hatchet and pickaxe curves and the choreography
in `tests/flow_study.gd` are original TerraForest work with OpenAI
Codex (0BSD code and CC0-1.0 motion). They use the existing tool models,
grip and sound data without bringing in external material.

TerraForest contributors with OpenAI Codex authored the F8 pickaxe
and axe performances, the finger motion in `anatomy/survivor_hands.gd`
and the choreography in `tests/haft_study.gd`. Code including
`anatomy/haft.gd` is 0BSD. Original pose and movement data is CC0-1.0.
The existing power grip, axe model, pickaxe and audio are reused in
place. No imported motion, meshes or recordings.

The [F6 comparisons](infected/README.md#melee-swing-candidates) add
original curves in `anatomy/swing_arc.gd`, a model built from original
sections in `anatomy/long_axe.gd` and the performance in
`tests/swing_study.gd`. TerraForest contributors with OpenAI Codex
authored the code under 0BSD and the motion, geometry and finishes
under CC0-1.0. Other tools, hands, stone and effects retain their
existing terms. The two comparison movies use the project's local
FFmpeg workflow. No external reference or motion data was imported.

The [F1 pickaxe study](infected/README.md#two-handed-pickaxe) reuses the
project's pickaxe, survivor grip, stone geometry, granite shader, fracture
meshes, rush, pull and contact sounds under their existing terms. TerraForest
contributors with OpenAI Codex wrote the motion, grip, stone fixture,
in-engine effects and replay in `anatomy/pickaxe.gd`, `anatomy/pick_stone.gd`
and `tests/pickaxe_study.gd`. New code is 0BSD. Original pose data,
choreography and synthesized stone effects are CC0-1.0.

The [F5 voice](infected/README.md#zombie-a-vocals) uses original
nonverbal creature effects created with OpenAI Sound. See the
[asset notice](infected/vocals/NOTICE.txt) for the CC0 dedication and
[edit record](../../authoring/lab_survivor/vocals/source.json) for the
prompt, master hashes and cut points. The emitter and checks are 0BSD.

The [F1 hatchet impact study](infected/README.md#one-handed-hatchet)
adds a short directional burst and a stain on the original pickup.
TerraForest contributors with OpenAI Codex authored the effect for the
player's request for visible contact. New code in `anatomy/hatchet_contact.gd`,
`anatomy/hatchet_spray.gdshader` and `anatomy/hatchet_residue.gdshader`
is 0BSD. Original particle shapes, motion, stain pattern and diagnostic
captures are CC0-1.0. No external assets or textures were used.

The [playable rig comparison](../../docs/HUMANOID_RIG.md) extracts the
existing study hierarchy from `anatomy/human.gd` into `humanoid_57.gd`.
TerraForest contributors with OpenAI Codex adapted the existing survivor,
clothing, eye shader, contact shapes and joint data in response to the
request for a shared rig and a playable lab comparison. The adapter,
profile and checks are 0BSD. Original pose data and diagnostic renders
are CC0-1.0. No external model, animation or new artwork was imported.
The independent gait, stance, landing, stair, climbing and swimming motion
in `anatomy/survivor_locomotion.gd` and the reusable actor setup were
authored in the same collaboration for the lab comparison. The driver
and actor code are 0BSD. Original motion curves and pose data are CC0-1.0.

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

The current [presentation package](anatomy/presentation.res) is generated
from the [authoritative GLB](../../authoring/lab_survivor/survivor.glb)
by the [existing body exporter](../../tests/character_calibration.gd) and
[hand extractor](../../authoring/survivor_controls/hand_bake.gd). It uses
the same TerraForest CC0-1.0 body, textures, hand shapes and action data,
with the existing 0BSD joint, lower, eye, neck and grip shaders. The source
and construction hashes travel with the resource. No external material
was added. See [publication](../../authoring/survivor_controls/README.md#publish-the-playable-survivor).

The earlier [anatomy/survivor.res](anatomy/survivor.res) is the existing
CC0-1.0 survivor study by TerraForest contributors with OpenAI Codex,
SHA-256 `8c768682bcea637bc7c24275f7effbe4fe8f3cd97a5b67560e5b9c070bcdaa5a`.
The accompanying `anatomy/{joint,lower}.gdshader` sources originate
in `authoring/lab_survivor/` under 0BSD. Keep that license on runtime
revisions. There are no new third-party materials.

The 0BSD [grip shader](anatomy/grip.gdshader) adapts the project's
[shaft shader](../../authoring/lab_survivor/grip.gdshader). TerraForest
contributors with OpenAI Codex added weighted finger flex for the
paired hands and reused the existing palm and skin textures.

The 2026-12-22 [anatomy trial](anatomy/human.gd) uses this library, also
available for isolated bake checks at `.build/survivor-study.res` in the
[source record](../../authoring/lab_survivor/README.md). It reshapes the
existing CC0 surfaces, reuses their original textures and facial shader
and binds them in memory. The skeleton, skin weights, poses, shoulder
and hand geometry, palm and nail shading design,
[studio scene](anatomy/studio.tscn) and original renders
in `.build/survivor-anatomy/<receipt>/` are dedicated to CC0-1.0.
GDScript and shader code are 0BSD. TerraForest contributors with OpenAI
Codex made this study at the user's request to rebuild the lab human
and examine both hands, arms and uncapped standing poses. No external
character model, animation or rig was imported.

The [grey upper body](anatomy/upper_body.gd) is an original control
mesh from neck and waist to wrists, authored by TerraForest contributors
with OpenAI Codex on 2026-12-22. It uses the above study skeleton and
the two articulated hands from a short wrist margin onward. It imports
no anatomy scan, garment, material or texture. The new data, pose
corrective and studio renders are CC0-1.0. Code is 0BSD.

The shoulder girdle variant in the same file and its two-pose renders
are original CC0-1.0 work by TerraForest contributors with OpenAI Codex,
derived from the above grey study at the user's request to rebuild the
shoulder anatomy. The studio controls and verification code are 0BSD.
No external model, image or rig was added.

The subsequent inner arm and shoulder tip revision and the matching
vest and flannel fit use the same local study resources. TerraForest
contributors with OpenAI Codex authored the updated geometry and
animated comparisons at the user's request to see the revised torso
in motion. The new data and captures are CC0-1.0, with 0BSD code.

The [textured walking study](anatomy/workwear.gd) fits the existing
survivor flannel and hand textures to the above upper-body surface.
The head, eyes, vest, trousers and boots come from the same local
study library. TerraForest contributors with OpenAI Codex authored the
cloth fit, skeleton poses, floor marks and multi-angle captures at the
user's request for a textured walk. The new data and original renders
are CC0-1.0, with code under 0BSD. No outside animation or new texture
library was imported.

For the [posture comparison](../../issues/h01-world-controls/README.md#relaxed-posture),
TerraForest contributors with OpenAI Codex posed that same local
skeleton in `anatomy/workwear.gd`. The standing pose, walk cycle and
original Godot renders are CC0-1.0. The studio controls, procedural
pose code and checks are 0BSD. No external motion data was used.

TerraForest contributors with OpenAI Codex built the
[jaw, neck and forearm fit](anatomy/joint_fit.gd) in response to the
user's annotated studio still and request for textured walking views.
The source is the same local survivor mesh, skin and flannel with
original procedural edits. The new shape data, flexion correctives
and [Godot renders](../../issues/h01-world-controls/README.md#jaw-neck-and-forearms)
are CC0-1.0. Code and tests are 0BSD. No new artwork was imported.

The user requested new cheek, eye socket, nose, lip and chin forms
and uncapped camera comparisons. TerraForest contributors with OpenAI
Codex authored [the sculpt](anatomy/face_fit.gd) against the same
local jaw fit, matching the existing portrait texture and eyelid travel.
The [perspective refinement](../../issues/h01-world-controls/README.md#perspective-face-refinement)
continues that work with original nose sections and adjustments to the
brow, sockets, cheeks, mouth and jaw using the same rig and textures.
The new shape data and [Godot renders](../../issues/h01-world-controls/README.md#face-and-camera-comparison)
are CC0-1.0. Code and tests are 0BSD. No new assets were imported.

For the [restored portrait](anatomy/survivor_portrait.gd), TerraForest
contributors with OpenAI Codex measured the project's own CC0-1.0
`authoring/lab_survivor/survivor.glb` in `8cc709fd` (Git blob
`f8bb180fd375f149581bf6607bd9cb04d56f0a88`) and `95f5e04e` (blob
`82066ab1806d219cb8b7cebf47af1b3a21927984`). The earlier version already
has separate eyes and is the geometry reference closest to the earlier
uncapped portrait. The depth samples, restored shape and [new renders](../../issues/h01-world-controls/README.md#survivor-facial-identity)
are CC0-1.0. The fitting code, tests and adaptation of the lab's
`authoring/lab_survivor/neck.gdshader` lid motion are 0BSD. The
studio reuses the current texture, eyeballs, eyelid loops and rig.

For [05B empty hands](anatomy/hand_rest.gd) TerraForest contributors
with OpenAI Codex used the existing CC0-1.0 survivor study hand surfaces.
The user selected 05B from a concept sheet generated in this conversation
with OpenAI ImageGen. The prompt varied the height and finger curl of
pose 05 on a forest trail, with a lowered right hand and a sliver of left
knuckles. The top right concept was used as a visual reference only
(sheet SHA-256 `4464bf401d6cc8daa4e1b213027c781a64c2106e2bd343ad43ba27ec7266b9aa`).
The thumb and middle-finger revision remaps the existing Bare hands
texture from the same survivor study onto the fitted hand in memory.
No image pixels or new external material were imported. Original pose
parameters and the [yard captures](../../issues/h01-world-controls/README.md#05b-empty-hands)
are CC0-1.0. Code and tests are 0BSD.

TerraForest contributors with OpenAI Codex fitted the [hatchet carry](anatomy/hatchet.gd)
to the existing rack mesh (item 2), study survivor hand and TerraForest
toolbelt. The [grip socket](anatomy/hatchet_grip.gd) locates the
hand on the shaft. The [wrist study](../../issues/h01-world-controls/README.md#hatchet-wrist-alignment)
uses original finger curves, palm deformation and elbow placement
in [the existing rig](mannequin.gd). The [shared thumb patch](anatomy/index_fit.gd)
reuses the study survivor's corrected 05B mapping and vertex tints on
the hatchet and the ordinary closed grip. All use the same Bare hands texture.
Original pose, mapping and movement data are CC0-1.0 and original code
and tests are 0BSD. The [in-engine previews](../../issues/h01-world-controls/README.md#hatchet-carry)
show those existing resources with their original terms.

The [right-hand study](anatomy/hatchet_hand.res) adds a dedicated palm,
thumbnail and curled finger texture to the hatchet. TerraForest contributors with OpenAI
Codex and ImageGen created the [source images](../../authoring/lab_survivor/hatchet_reference.md)
and offline pose. That record identifies the exact inputs, hashes, prompts
and sampled regions. The [contact shading](../../authoring/lab_survivor/grip_light.gd)
uses the posed hand and the existing item 2 shaft. The revised palm and
finger folds use the same source sheet with additional procedural creases
along the curled joints. The [thumb revision](../../issues/h01-world-controls/README.md#hatchet-thumb-tip)
uses that sheet for the knuckle and nail, with an authored cross section
and procedural nail outline on the existing hand. Original references,
hand texture, geometry, pose and baked shading data are CC0-1.0. The bake,
shader and verification code are 0BSD. Other items retain their previous
materials.

For the [05B carry comparison](../../issues/h01-world-controls/README.md#05b-hatchet-grip),
TerraForest contributors with OpenAI Codex used the existing survivor's
open right hand, including the revised index and thumb, for the finger
profiles, wrist and palm. The fit and skin bake use the same local item 2
and references above. The new pose and fit data are CC0-1.0. The bake,
shader and comparison code are 0BSD. The side-by-side previews are Godot
renders of the lab assets. No new external material was added.

The [palm-first grip](../../authoring/lab_survivor/bake_hatchet.gd) follows
the player's request to seat the existing item 2 against the 05B palm
before closing the fingers and thumb. TerraForest contributors with OpenAI
Codex refitted the hand from `1fec190c` using the existing CC0-1.0 survivor
and texture charts. The authored pose and [baked mesh](anatomy/hatchet_hand.res)
are CC0-1.0. The [thumb base and palm](../../issues/h01-world-controls/README.md#thumb-base-and-palm)
use original cross sections on that mesh. The player’s marked screenshot
identified the side view to reproduce. The [finger placement study](../../issues/h01-world-controls/README.md#hatchet-little-finger)
uses the saved grip from `b3d0e712` and the existing skin atlas. The
lower edge of the player’s marked box set the target for the little
finger in first person. The [thumb shape study](../../issues/h01-world-controls/README.md#hatchet-thumb-shape)
uses new thumb sections and a revised nail outline on the existing
05B hand. No pixels were imported.
The refitted pose and original Godot renders are CC0-1.0. The fitting
and test code are 0BSD.

For the [right straight](anatomy/right_straight.gd), TerraForest
contributors with OpenAI Codex authored the fist shape and motion using
the same survivor study hands. The first row of the ImageGen punch
sheet selected by the user served as a visual reference only
(SHA-256 `e04603d598ff2324200797de999d96180e54f00146cfa3334481e3fe0ea5e730`).
No pixels were imported. Original shape and motion data and the
[Godot renders](../../issues/h01-world-controls/README.md#right-straight)
are CC0-1.0. Original code and tests are 0BSD.

For the [05B index comparison](anatomy/index_fit.gd), TerraForest
contributors with OpenAI Codex built a new profile, nail plate and
texture layout around the restored pose in `7b18285c`. The shape, UV
data and original [studio and first-person renders](../../issues/h01-world-controls/README.md#rebuilt-index-finger)
are CC0-1.0. The fitter and test code are 0BSD. The skin uses the same
CC0-1.0 [Bare hands source](../../authoring/lab_survivor/README.md)
embedded in the survivor GLB. No new external artwork or dependency
was added. The fitted mesh exists only in the study session.

The [standing survivor comparison](../../issues/h01-world-controls/README.md#standing-survivor-at-station-1)
uses the existing study rig and materials. TerraForest contributors with
OpenAI Codex authored the Godot comparison views as CC0-1.0 and the
pose initialization and regression checks as 0BSD.

The [thumb study](../../issues/h01-world-controls/README.md#thumb-texture)
uses the same Bare hands atlas and the index mesh from `42071601`.
TerraForest contributors with OpenAI Codex remapped the thumb in
[index_fit.gd](anatomy/index_fit.gd) and matched the tone at the nail.
The new UV coordinates, tint data and paired Godot captures are CC0-1.0.
The code is 0BSD. No pixels from the player's screenshot were imported.
The continuous thumb-base mapping on `d2e4ef78` uses that same atlas.
Its UV coordinates, edge tints and Godot captures have the same authorship
and CC0-1.0 terms. The fitter and rendered contrast check are 0BSD.

The [upper torso gaze study](anatomy/torso_gaze.gd) uses the same
restored survivor and adapts the lab mannequin’s gaze response and
blink timing to the skinned studio rig. TerraForest contributors with
OpenAI Codex authored the fixation sequence, torso motion and
[Godot renders](../../issues/h01-world-controls/README.md#upper-torso-gaze)
as CC0-1.0 data. New code and checks are 0BSD. No external motion
or model assets were introduced.
