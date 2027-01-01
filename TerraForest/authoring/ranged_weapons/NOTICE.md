# Ranged weapon motion study

The [weapon hand catalog](weapon_hands.json) is CC0-1.0 authoring data
by TerraForest contributors with Codex. The linked assets keep their own
terms below. The offline assembly builder and check are 0BSD.

## VORAN and KORVEN publication

The [runtime notice](../../addons/addon_clyoan_weapons/NOTICE.md) identifies
the derivative scenes, inputs and terms. The publisher excludes the studio,
effect layers, audio and guides. The gameplay and authoring scripts are
0BSD. Original interactive motion is by TerraForest contributors with
Codex, CC0-1.0. No new external material.

## Reload trials

TerraForest contributors with Codex, 2026-12-30. The original timing,
joint motion and scene arrangements in `KORVEN_Reload.tscn`,
`VORAN_Reload.tscn` and `reload_action.gd` are CC0-1.0.
The source scenes are [KORVEN K20 Iron](#korven-rig-and-action) and
[VORAN Motion](#voran-rig-and-action). Each reuses the Clyoan magazine,
fitted hands and the corresponding `audio/load_rifle.wav` or
`audio/load_pistol.wav` cue under the existing terms below. No new
external assets. Code in `reload_scene.gd`, `reload_action.gd`,
`reload_review.gd`, `reload_angles.gd`, `reload_review.py`, `verify_reload.py` and
`reload_movie.py` is 0BSD. FFmpeg and ffprobe are external review tools.

## VORAN rig and action

TerraForest contributors with Codex, 2026-12-30. The two skeletons,
skin weights, action keys and scene arrangement in
[VORAN_Motion.scn](VORAN_Motion.scn) are CC0-1.0.
SHA-256 `a798c18820d376c106a3b8fb18bd4ec216d3a2f1e9d740d4526cc48648caddf6`.
The [source fit](#voran-fitted-hands) supplies the meshes, Clyoan VORAN,
skin, shader, camera and studio lighting. The existing effect cards,
brass and the two local cues `audio/sidearm.wav` and
`audio/pistol_field.wav` retain the credits and terms below.
No reference photograph is embedded. The scripts `voran_rig.gd`,
`voran_action.gd`, `voran_motion.gd`, `voran_motion.py`, `voran_movie.gd`,
`voran_movie.py` and `verify_voran_motion.py` are 0BSD. FFmpeg and ffprobe
are external review tools.

## VORAN fitted hands

TerraForest contributors, with Codex, fitted both hands and thumbs to
the [pistol guides](#voran-grip-guides) on 2026-12-30. The meshes use the
same CC0 survivor, F267 wrist transforms and Clyoan VORAN listed below.
The paired guide OBJ has SHA-256
`287ce0804ab90472729bc340f0064a517b28a3edae304a8c562089126ad62dc4`.
The original fitted vertices, normals and contact values in these
wrist-local OBJs are CC0-1.0.

| Fitted asset | SHA-256 |
| --- | --- |
| `voran_left_fit.obj` | `b95c903423935d7c67964a0752133ba83b05512aa5488a62d1d055bb5a3cfaee` |
| `voran_right_fit.obj` | `181267701316264cf319d062a4dec2a641626ca50e2674a6fd25fcdcbe3baab6` |
| `voran_web_guide.obj` | `c1af2d40f40e964a03d7d1acf9b738ae6aa710fdaeadbaa367ff35f56e2271b2` |
| `VORAN_Fitted.scn` | `99ac0716f18566a960a797092d08515502f1fc976fb3e52a4b519ce2a61b477e` |

The right hand includes a second CC0-1.0 pass over the thumb web and
index base, made by the same contributors from the existing fitted
topology and guides. The first right mesh, SHA-256
`a00aa15c649a2e0075fb04627d4945d78475ffbfbd3a51f2058aeb2db815c3cf`,
is retained locally for the [web comparison](../../issues/ranged-hand-rig/README.md#voran-right-thumb-web).
The added 0BSD shader changes use the same maps and fitted coordinates.

The CC0-1.0 outer knuckle revision by the same contributors uses the
web fit, SHA-256
`f83d38bb67c654f83518510d727a0e13a3bc2806a3fcdb8408a654cc129769b5`,
as its [control mesh](../../reports/voran_knuckle/20261230T165612162302Z/voran_right_fit.obj). It moves only the
right index base and adjacent hand surface. The loader retains the
existing topology and skin charts. The fitted skin code is 0BSD and
uses no new textures. See the [knuckle comparison](../../issues/ranged-hand-rig/README.md#voran-outer-knuckle).

The [right profile revision](../../issues/ranged-hand-rig/README.md#voran-smooth-right-profile)
by the same contributors is CC0-1.0. It uses the [rounded right hand](../../reports/voran_side_fit/20261230T174628120769Z/voran_right_fit.obj),
SHA-256 `7735d502af2f42eddbf82b1a3dd1699f218be4b8c1545da07f0345ea41b5f803`,
and keeps its topology and UVs. The changes affect the back of the hand,
the top of the index base and their local normals and ambient occlusion.
Both thumbs and the support hand are unchanged.

The [straight index](../../issues/ranged-hand-rig/README.md#voran-straight-index)
by the same contributors uses the [smooth right hand](../../reports/voran_index/20261230T184002668180Z/voran_right_fit.obj),
SHA-256 `850f6565d5ee210ca6f0f442a36a19f45295a5188d1aedeefd7c5bd2fbcee338`.
The new CC0-1.0 data includes the right index positions, normals, local
occlusion, centreline and two joint contours. The rest of the grip and
the source construction guides are unchanged.

The [lowered index](../../issues/ranged-hand-rig/README.md#voran-lowered-index)
by the same contributors uses the [straight right hand](../../reports/voran_index_shape/20261230T185710096917Z/voran_right_fit.obj),
SHA-256 `3dbfd3d6e4da6d5207b34d37370f0934755f20db16ef650cfc128d64fcdbfc3b`. The tapered
index and adjoining back of the hand, updated surface attributes
and three fitted curves are CC0-1.0. No new external material was added.

The [back of hand](../../issues/ranged-hand-rig/README.md#voran-back-of-hand)
revision uses the [lowered index](../../reports/voran_dorsum/20261230T193109097605Z/voran_right_fit.obj),
SHA-256 `a9b7828745b548272f3f5f04c2468372c06f9faac0d48cec7a0ba219a9c9f4c0`.
The [level grip](../../issues/ranged-hand-rig/README.md#voran-level-grip)
uses the [preceding hand](../../reports/voran_level/20261230T193705239073Z/voran_right_fit.obj),
SHA-256 `feed85fc91f12c95428a27f6a42e6dd1159a6fe300bc6907eb07062c84f27b09`.
The same contributors adjusted the right web, thumb base and adjoining
surface with its normals and ambient occlusion under CC0-1.0. The shader
removes the flat colour overlay and uses the existing survivor maps.

For the [thumb skin revision](../../issues/ranged-hand-rig/README.md#voran-thumb-skin),
the same contributors smoothed normals and occlusion on the
[level hand](../../reports/voran_thumb_skin/20261230T195154368504Z/voran_right_fit.obj),
SHA-256 `422aecd006412c7ce48ee061dcbf8cc23a37ae02721c7e0425cc04ddcbac6fba`.
These CC0-1.0 attributes keep the fitted positions and topology. The
0BSD shader remaps existing survivor skin. No new texture was added.

The [rear frame fit](../../issues/ranged-hand-rig/README.md#voran-rear-frame)
by the same contributors uses the [prior thumb skin](../../reports/voran_rear_frame/20261230T200729832178Z/voran_right_fit.obj),
SHA-256 `a884574e64b9379aa6d88d13bb1ce882af3da0a271fb96d952a4216d406d4233`.
The adjusted right hand, local web coordinates and ten wrist-local
polylines in [the previous guide file](../../reports/voran_web_contact/20261230T205214062326Z/voran_web_guide.obj) are CC0-1.0.
The guides sample the fitted mesh and its texture coordinates. The
0BSD loader and shader reuse the existing survivor maps.

The [web contact revision](../../issues/ranged-hand-rig/README.md#voran-web-contact)
by the same contributors uses the [rear frame hand](../../reports/voran_web_contact/20261230T205214062326Z/voran_right_fit.obj),
SHA-256 `b185677f5ae1cc2b8de9bbbe4782ebaedc6cbf94e65f13db35ddbcbe93de7324`,
and its guides, SHA-256 `5dc33e5762d5b7505ab7abe4a97bd0878036230d9e8c9b78a7bb6e7c7c86ca6f`.
The adjusted right web, unfolded coordinates and updated
[surface guides](voran_web_guide.obj) are CC0-1.0. The 0BSD shader
adds procedural grain in three dimensions. There are no new source maps.

The [skin detail pass](../../issues/ranged-hand-rig/README.md#voran-skin-detail)
by the same contributors changes the 0BSD skin shader embedded in the
[web contact scene](../../reports/voran_web_contact/20261230T210346868105Z/VORAN_Fitted.scn).
The [previous shader](../../reports/voran_skin_detail/20261230T211039968123Z/voran_skin.gdshader)
has SHA-256 `86c972b7e99e3e1c15c99412562939df5c9bf998f079e134a6002169a47c8e6a`.
The joint folds and skin detail use fitted coordinates. Both hand meshes,
their source textures, the guides and the pistol are unchanged.

The portable Godot scene bundles the CC0 hand and pistol data, all 77
curves, the camera and lights. It embeds the 0BSD skin shader. The
survivor skin and palm maps use lossless compression at native size.
Only the embedded 2K pistol maps are resampled to 1K and compressed
with loss. The source GLB and hand maps remain unchanged.

The added code in `check_voran_fit.py`, `voran_fitting.gd`,
`voran_surface.gd`, `voran_bake.gd` and `voran_skin.gdshader` is 0BSD.
The nail, crease and hair adjustments use the existing skin maps and
procedural shading. The reference guided the shapes and lighting. No
pixels from it are used on the model. The comparison sheets stay private.

## VORAN grip guides

TerraForest contributors, with Codex, authored the VORAN construction
curves and placement data under CC0-1.0 in `voran_guide.obj`,
`voran_left_guide.obj`, `voran_right_guide.obj` and `voran_guide.py`.
The code in `voran_guide.py`, `voran_view.gd` and `review_voran.py` is
0BSD. The 2026-12-30 request was to match both hands and both thumbs
to the supplied pistol reference using 3D guides like the KORVEN study.

The source is the existing F267 pair in `weapon_poses.gd`, the CC0 VORAN
model listed below and the Supply227 charts of the installed fitted
survivor at SHA-256
`aa1b99408b9987e8efe1ff7dc8c86a004b2f7bb024ad51be5ec76d4cbba87b2f`.
The local 1672 × 941 reference at SHA-256
`d255f8c1030bcd97de3afe097e2a3802a7ca5ce18da7693ace70b9f23c7759ea`
guided the camera, silhouettes, thumbnail shapes and overlap. The original
image and comparison boards remain private. The OBJ sets contain original
construction curves only. No photographs, skin textures or source meshes
are embedded.

## KORVEN rig and action

TerraForest contributors, with Codex, created the K20 bone bindings,
weights, camera path, recoil and pose keys for this isolated action
under CC0-1.0. The source is the [fitted hand](#korven-left-hand-mesh)
and `korven_palm.obj` at SHA-256
`054f05506563dcdbabcf34ec2c7035839a3e3ba0919f65d669d45c91de1a08ff`
with the six local guides and 6.5% taper. The prop, bolt curve, cases
and materials use the two CC0 KORVEN files recorded below. The take
reuses this study's effects and `audio/burst.wav`. No new external
assets were imported. FFmpeg and ffprobe remain external review tools.

The two editable PackedScenes below are the approved Godot 4.7.2
authoring sources for the iron and Holo versions. They contain the CC0
hands, Clyoan model, materials, effects, performance and audio. Embedded
shaders retain their 0BSD notices. Neither scene includes reference art.

| Scene | SHA-256 |
| --- | --- |
| `KORVEN_K20_Iron.scn` | `2e10560820aa6d3245c93b01de08d5616ea716f40f449ce218a1285daae05df8` |
| `KORVEN_K20_Holo.scn` | `bc473855f4b162c9e0efc4ca547d4c2f4e82fe9484ea4ebba347d27363797243` |

The added code in `korven_take.gd`, `korven_skin.gd`, `korven_action.gd`,
`korven_sequence.gd`, `korven_bake.gd`, `korven_replay.gd`,
`korven_check.py`, `korven_movie.py` and `verify_korven.py` is 0BSD.

## KORVEN left-hand mesh

TerraForest contributors, with Codex, reshaped the CC0 survivor's fitted
Round left hand for the static KORVEN comparison. The new geometry in
`korven_left.obj` is dedicated under CC0-1.0. Its source is
`authoring/lab_survivor/survivor.glb`, SHA-256
`aa1b99408b9987e8efe1ff7dc8c86a004b2f7bb024ad51be5ec76d4cbba87b2f`.
The OBJ contains hand geometry only. The original skin, UVs and nail
material come from the installed GLB. The reference guided the sculpt
and supplies no textures or geometry. The authoring scripts
`left_sculpt.gd` and `palm_trial.gd` are 0BSD.

The follow-up mesh review uses the user's 256 × 308 thumb-side crop
(SHA-256 `16e7b4cf0340e852c78c16d8570ab135f4948a9a001893506bd7dc8843218335`)
for registration against the supplied KORVEN sheet. Both images remain
external review inputs. The updated OBJ retains the fitted topology.

The palm and thumb surface revision starts from the local CC0 mesh
`93dde51597aacbadad6c2dcf8fca1773a6b234d552082533201d7c8b200177e2`.
It reshapes the palm sections and rounds the thumb around the same
centreline. That pass left the nail vertices, finger geometry and UVs unchanged.

The wider tip and palm definition pass started from the local CC0 mesh
`cd6971a51ffd49bef00902573beaaf371d181bd3a8545dca27ee7c6fe573dc4e`.
The subsequent thumb-only pass started from
`507389ab67460c57f6619e741434b5dda85bd6cc1458caaa24278ace2d64243d`.
It moved the rigid nail plate with the distal skin and kept every vertex
outside the thumb fixed. Both revisions retain the CC0 dedication and
use the same GLB materials.

The 2026-12-30 3D guide study starts with the local CC0-1.0 surface
`5687bb09737e3589d3e41bbdb67248dfa9fa2e35a7c359a3d7346df6d7930722`.
TerraForest contributors with Codex made the editable wrist-space curves
in `korven_guide.obj` and the subsequent surface changes in `korven_left.obj`
under the same CC0-1.0 dedication. The curves use the K20 assembly and
the above fitted GLB. The finger names were corrected to match the fitted
chart without moving the curves. NumPy was an external authoring tool.
`guide_view.gd` and `guide_distance.py` are original 0BSD review tools.
The supplied rifle sheet (`b103d764d40f17d9a16084897ce933ef141508aa9e4a7c09ed7c25b3e8066c3c`)
informed volume, spacing and lighting. Its pixels appear only in the
private comparison board, never on a surface or in a game resource.

On 2026-12-30 TerraForest contributors with Codex made the static palm
surface and six local thumb-pad curves under CC0-1.0. Their parent is the
local K20 left hand in `korven_left.obj`, SHA-256
`f6be462335dc5a854d90694c3dc7b19bd5522d64306ad12c72e0c7c0ee220b78`,
with the same fitted survivor source and grip. The files are

* `korven_palm.obj` at SHA-256
  `054f05506563dcdbabcf34ec2c7035839a3e3ba0919f65d669d45c91de1a08ff`.
  The refined surface retains the fitted UV chart, with angle-weighted
  normals and grayscale vertex occlusion sampled in 78 directions against
  the local hand and rifle. Python and NumPy were offline authoring tools.
* `korven_thenar.obj` at SHA-256
  `93353b4e9c01a9268d6ac7b8ba404562bd99b04e0a528da69d3ff7e9e94a0d9d`.
  The 258 points follow sections through the narrowed 3D surface.

The maintainer's marked 383 × 326 crop, SHA-256
`d2dce6817d6776da0057d5461e4d2646d4f0a474fee8ea5a1ce1345649d6806f`,
located the adjustment by the sight and receiver. Its pixels remain
outside the assets and repository. New code in `palm_surface.gd`,
`palm_skin.gdshader`, `thenar_width.gd`, `check_thenar.py` and the
corresponding review tools is 0BSD. Existing source terms are unchanged.

## Wrist and thumb comparison

New `weapon_hand.gd` and `review_pair.gd` code is 0BSD. Original joint
calibration, arm directions and poses created with Codex are CC0-1.0.
The two maintainer-provided PNGs are used only in local comparison
reports under the review allowance. The comparison receipt records
their local paths and SHA-256 identities. Do not ship the photos or
comparisons. No reference pixels were mapped onto the hand or weapon.
The survivor source, material and shared reader remain unmodified.

## Fitted handling revision

The two images supplied on 2026-12-29 guided camera framing, grip and
finger placement. The later local comparison sheets include both references. New
pose data and key times in `weapon_poses.gd` and `fitted_motion.gd` were
authored with Codex for this review under CC0-1.0. New code including
`fitted_movie.py` is 0BSD. FFmpeg and ffprobe are external review tools.
The fitted survivor, Clyoan meshes and earlier audio retain their terms.

## Fitted survivor static review

On 2026-12-29 the maintainer requested a fresh static fitting of the
three Clyoan models below using the approved survivor. Contributors
worked with Codex to author the hand placements, angles and camera views
in `weapon_poses.gd` and `fitted_review.gd`. Original pose data is CC0-1.0.
New code, including `fit_surface.gd`, is 0BSD. The poses use the fitted
survivor's own Relaxed and Cup captures. The source GLB and the three
weapon files keep their original provenance. The earlier reference notes
below informed the poses. No photo assets are included.


## VORAN static study

The original pose in `still_pose.gd` and inspection views in `still.gd`
were authored with Codex in response to a request for a fresh static
two-hand pose using real photographic references. New pose data is
CC0-1.0, new code 0BSD. The mesh, skin and prop retain their existing
provenance. No photographs, tracings or sampled textures were imported.

External visual references viewed on 2026-12-28 include
[Civilian Gunfighter](https://civiliangunfighter.wordpress.com/2018/01/25/back-to-basics-get-a-grip/) (paired views IMG_7507
and IMG_7515), [Police Magazine](https://www.policemag.com/articles/perfecting-your-handgun-grip) (side silhouette),
[Palmetto State Armory](https://ads.palmettostatearmory.com/blog/a-beginners-guide-to-gripping-a-handgun-and-stance.html) (stagger of the fingertips)
and [Lucky Gunner](https://www.luckygunner.com/lounge/use-semi-automatic-pistol-part-2/)
(unobstructed knuckles). Rights remain with the respective owners.
## Clyoan · Public Edition 01

[Release v2026.12.26](https://github.com/Federic20-collab/Clyoan-3D-Assets/releases/tag/v2026.12.26)
by Clyoan, via Federic20-collab. Checksums verified before intake.

* Clyoan-3D-Assets.7z · e64976b0fedf702839b8150b40bdad51be06a165b67118e137c0d424247648f4
* 03 - PUBLIC RELEASES/Weapons/Guns-R1-Public.zip · 8e0506aa0f22f41c81964eb8d04514c22288396aecf61fa86496048a9c640f19
* Guns/VORAN/Voran_Animated.glb → clyoan/voran.glb · c9961008b9d254f1da5b524410b3b57d0d19148e0d76e3ecb6085dd47b4be866
* Guns/KORVEN/Lite/KORVEN_KSR-7_R6.6_Animated.glb → clyoan/korven.glb · c4c01ec8802f264ecfa2630007f86298616368d772b917153a13f9545f942e68
* Guns/KORVEN/Lite/KORVEN_KSR-7_R6.6_Holo_Animated.glb → clyoan/korven_holo.glb · f38b900f05dafaaf68bb4f3d090039b5814dbc119416adebbec836239fef2695

These are unmodified CC0-1.0 game models with embedded materials and motion.
The adjacent clyoan directory preserves the package LICENSE.txt, PROVENANCE.txt,
LICENSES/CC0-1.0.txt and the applicable rows of MANIFEST.csv. The upstream
dedication covers only rights held. It excludes third-party rights, software,
marks, names and reference art. The fictional names here identify the sources.
No reference images, external tools or verification scripts are included.
The linked package also contains the editable Blender scenes.

## TerraForest contributions

SPDX-License-Identifier: CC0-1.0

To the extent they hold copyright and related rights, the contributors
dedicate this study's original poses, timings, effects, cue data and recordings
under audio/ to the public domain under [CC0 1.0 Universal](https://creativecommons.org/publicdomain/zero/1.0/legalcode).
This follows the maintainer's explicit direction for this work. New source
code is 0BSD. Original performances and effects were authored with Codex for
these two models. OpenAI Sound generated the foley and shots from the original
prompts in audio/prompts.json and audio/field_prompts.json. No reference recordings, speech, sound library
or music were supplied. Generated output can overlap other work.
[Tool terms](https://openai.com/policies/terms-of-use/). The source data is
for standalone authoring only, outside game imports and the runtime package.

The same contributor dedication covers the original hand profiles, grip
trajectories, joint limits and surface detail in this study and the
[shared hand rig](../hand_rig/README.md). They use the
existing TerraForest survivor mesh, skin and shader as the local reference.
Those source assets and their notices are unchanged. No external hand rig,
hand textures or motion captures were imported.

The same CC0-1.0 dedication covers effects/ignition.png, effects/jet.png,
effects/puff.png and effects/drift.png, the original flash and smoke motion,
the brass model, and the light settings. TerraForest contributors created
these with Codex in response to a request for more realistic PS3-era game
effects. effects.py uses seeded noise and analytic shapes. No photographs,
other games, stock textures, source effect pixels or samples were used.

The revised Sound performances audio/pistol_field.wav, audio/rifle_field.wav,
audio/rifle_auto.wav, audio/pistol_steel.wav and audio/rifle_steel.wav use
the same contributor CC0-1.0 dedication and original text-only workflow.
See audio/field_prompts.json. The descriptions of recording situations are
instructions for generated effects. No field or studio recording was imported.
The same CC0-1.0 terms cover the edited cues audio/sidearm.wav, audio/burst.wav,
audio/load_pistol.wav and audio/load_rifle.wav. Rebuild them with
`soundtrack.review_cues()`. The film uses the same cuts and two additional
variations from the same five inputs. All earlier sound takes are retained for
comparison only.

Source Sound WAV files and their SHA-256 identities follow.

* audio/pistol_field.wav · 3b0d5d72303fa4d5dea4104747f16567045d36f9b3374cb35d59652dffd9272e
* audio/rifle_field.wav · c004b32ff8572e7e84f399c49b7d0505f9ecf4226a88ab92b22987a3566e1532
* audio/rifle_auto.wav · ae12cfc6e1e40a6a5f798214ed6773674ca557c4b162df953806e5581cc35ae4
* audio/pistol_steel.wav · fadafa1a6acb685f16cffc2bc1d4fe4c8b51963a8124c596601957b906469a1e
* audio/rifle_steel.wav · 22e4bc49c9b3ff414c494bef822793da46f92128b94aea40ab1e2e53aa1c6682

Earlier Sound WAV files retained for comparison follow.

* audio/voran.wav · ca4555d0c639818638675887c8f126af6c4f59e4e44864865ed821bfa1724846
* audio/korven.wav · d942c6a93bf4a380039defec803ca967a2bb706c926dc77291de3d484a9068a6
* audio/handling.wav · 64e47b8c446cbd13b1d58d4ebba5d33feb25b851de8baca7832131f60556d903

## Timber Heavy

TerraForest contributors with Codex, 2027-01-01. The same CC0-1.0
dedication, to the extent of the contributors' rights, covers the
original Sound performances, text prompts, edit `audio/timber_heavy.wav`
and derived `addons/addon_clyoan_weapons/timber_heavy.res`. No external
recording, game excerpt or music was used. The field recording descriptions
in [the source record](audio/timber_sources.json) are prompts.

The maintainer selected C2 from the KORVEN shooting comparison. The
32 kHz mono edit keeps Timber's forest reflections, layers its pitched
attack with the short bass impact from Hammer (including Steel's snap),
and rounds only the highest peaks. Source WAV SHA-256
`977db8f5d2e53d4343beb1f6724336de523cd5f94e4153ce6af4dbe888d06a63`.
The specialist bake derives three non-looping voices from this edit.

## Redwood and Quarry

TerraForest contributors with Codex, 2027-01-01. The contributors dedicate
their rights in the original Sound performances, text prompts, edits,
`audio/redwood_quarry.wav` and `addons/addon_clyoan_weapons/redwood_quarry.res`
under CC0-1.0. These effects use text prompts only. No external recording,
game excerpt or music was used. The [source record](audio/redwood_sources.json)
identifies the three original performances, both selected edits and the
32 kHz mono master. The automatic fire preview is a listening reference.
Only the single shot is baked. The player's KORVEN uses three prepared
variations. Timber Heavy remains the nearby spatial report.
