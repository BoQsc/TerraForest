# Lab survivor

The original model, hand poses and texture in `survivor.glb` and the
corresponding `addons/addon_character_calibration/survivor.res` are
dedicated to the public domain under CC0-1.0 by the TerraForest contributors.
Original generator and integration code are 0BSD.

## Fitted survivor source

Git LFS stores the editable GLB. If the file contains a short text pointer,
install Git LFS and run the following from the repository root.

```sh
git lfs pull --include="TerraForest/authoring/lab_survivor/survivor.glb"
```

Gameplay loads the packaged resources in the addon and does not read the GLB.

Open [survivor.glb](survivor.glb) directly. The default scene has one
TerraForest.Humanoid57.v1 skeleton, a T-pose with the current 05B hands
and 34 pose targets plus a fitted-mesh switch per hand. There are
133 animations, including 61 first-person clips. The base geometry,
poses, movements, camera and
carried models are self-contained. No yard session or comparison hotkey
is required. Preserve the original file when editing it in a generic
application. Re-exporting can strip the recovery data.

For Godot's GLTFDocument, call `generate_scene(state, 60., false, false)`.
This preserves contact samples and constant joint keys. In the editor,
use 60 Hz and disable removal of immutable tracks. If they are stripped,
a previous action's pelvis or foot rotation can survive a clip switch.

* For first person select the **FirstPerson** camera and play an animation
  with the **FP_** prefix. Start with **FP_Ready**, **FP_Punch**,
  **FP_PickWide**, **FP_AxeChopLow** and **FP_ShovelDigLow**. The latter
  looks down over the player's left knee and boot. Each two-handed stance
  has its own lens track. The hands stay in the optical frame.
* For third person use the editor's scene view and select a body clip
  such as **PickWide**, **AxeChopLow** or **ShovelThrust**. The right
  wrist has an animated ToolSocket. The equipment is already attached.
  Each clip keys its own selection. The unequipped character starts
  with each prop scaled below a tenth of a millimetre. Explicit scale
  keys clear all inactive items even after a clip change.
* The authored hand targets keep the supply grips, gesture shapes and
  independent left-hand cradle, pinch, support and point. Slide blends
  between PowerGrip and Feed. The original 16-sided closed index is
  resampled on 05B's denser index for editable body morphs. For actions
  in both views the wrists share the original open and closed meshes.
  The Fitted morph folds the regular skinned hand to the joint centres
  during playback of the wrist attachment. The 30 finger joints retain
  skin weights. The two sets of rotations are never applied together.

### Starting a new weapon grip

The [current survivor GLB](survivor.glb) is the hand reference for new
items. Use [the fitted reader](fitted.gd) as the [paired workbench](../hand_rig/pose_session.gd)
does. Relaxed, Cup and Slide describe postures of the same survivor.
Relaxed and Cup use the 3,087-vertex open layout. Both PowerGrip and Slide
use the 2,170-vertex shaft layout. Determine the layout from the requested
pose. The same item can use a different layout on each side.
Each layout has its own indices, skin chart and fitted finger sections.
Resolve anatomy with [the shared layout](../hand_rig/fitted_layout.gd).
Both hands already include the [outer palm repair](../../issues/h01-world-controls/README.md#shared-palm-surface-and-hand-playback)
and the [shared thumb, wrist and forearm](../../issues/h01-world-controls/README.md#shared-thumb-wrist-and-forearm).
Take them directly from this file. No item script, preview adjustment
or cached resource supplies a missing part. The open layout carries
the same eight signed thumb nail samples as the shaft thumb. Each has
its own texture coordinates. Match the grip to the actual shape and
move the nail with the distal thumb. Never bend it for camera coverage.
The [input audit](../survivor_controls/bind_audit.py) measures section
lengths and triangle intersections before posing. Use a matching grip
with clean contacts. Preserve Point, LeftPoint and Fist as authored
animation targets. Their centre lines change length and cannot serve
as neutral binds for a new item. Compare the posed mesh to the actual
input selected on each side. Include the wrist and the web where the
thumb joins the palm, even when the grip hides them.
The old construction buffers and split display meshes have different indices.

```gdscript
var hands := preload("res://authoring/lab_survivor/fitted.gd").new()
if not hands.read_current():
    push_error("Missing fitted survivor")
    return
var relaxed := hands.hand(true) # 3,087 vertices
var support := hands.grip_reference("FP_PickWide", 38, false)
var main := hands.grip_reference("FP_PickWide", 38, true)
# The shaft has 2,170 vertices. Its Feed shape shares the same topology.
var held: ArrayMesh = main.mesh
```

The reference includes the mesh, wrist transform, wrist-local mount,
feed amount and both bend quaternions. Use the GLB animation itself for
playback. The reference gives an author the inputs for a new pose. The
open and closed surfaces are separate, so map by anatomy before transferring
constraints. A weapon supplies its contact points, orientation and timing.
Keep hand shape in the shared source. Use the actual posed web, thumb
root and wrist as seating references. A matching origin does not mean
the thumb web lies in the same place. Keep anatomical measurements in
the shared controls.
For a new pose compare the actual assembled hand with its fitted input
and check the forearm with the elbow and shoulder in view. The
[paired hand standard](../../docs/PLAYER_VIEWS.md#paired-hand-standard)
and [hand comparison](../survivor_controls/README.md#compare-fitted-hands-to-the-calibration-lab)
describe the checks. The current weapon study still applies its own
wrist and thumb adjustments. Its contact check cannot certify arm posture.

### What the checkpoint covers

| Area | Stored performance | Live inputs and limitations |
|---|---|---|
| First person | Ready, B Grounded punch and shove, stone recoil, misses, hatchet and torch Heave, hammer, assembly placing, pickup and interaction | Fixed samples of the foreground and camera response. No HUD or depth override in glTF |
| Two-handed tools | Both pickaxe candidates, long axe, straight shovel dig and thrust. Standing and low body actions, misses and alternate contacts | Standing and crouched versions include alternate impacts and misses. Surface selection, moving aim and continuous transitions stay in the game |
| Inventory | Scoop, pour, pail, sample water level, all eight supply uses, moving pages, portions, finger contacts and sixteen embedded models | Inventory state and transactions remain in the game |
| Body | Idle, walk, crouch, crouch walk, sprint, jump, stairs, ladder and swim. Capsule positions are saved separately | Sampled in place. Terrain adaptation and input-driven IK remain interactive |
| Studio | Posture, walk, gaze, blink and portrait morphs. Separate fitted arms, elbow and workwear data | The fitting study stays independent of the playable anatomy |
| Feedback | Sampled resistance, release and recovery | Collision detection, target damage, sound, particles and physics are gameplay systems |

`FP_Ready` is a stationary hold. The player's moving sway, inertia and
procedural breathing respond to live state. The wrist and elbow bends use glTF
morphs fitted to the sampled joint rotations, inner crease and finger trail.
Both views include corrected sleeves. The body vest uses corrective shapes
in bind space, preserving the existing skin and skeleton. Both arm transforms remain in the
source data. The optical legs are fixed planted stances. ViewVest follows the
sampled belt and collar using separate position and normal matrices
to preserve shear in each frame. The exporter
evaluates the lab's trouser and boot vertex function in isolation and
saves its triangles, with the camera motion keyed separately.

Godot's in-memory import preserved COLOR_0 but left vertex albedo disabled.
[finishes.py](finishes.py) groups face tints into standard PBR materials
over the original textures. Indexed flat-colour props use embedded swatch
textures. Hands instead use embedded colour and roughness textures baked from
the original signed charts, including the palm blend, pressure and nail mask.
Chart filtering, the reduced morph basis and fabric tints are approximations. The conversion adds surfaces and import work. Normal play still uses its packaged library and
existing solvers. This is a local authoring checkpoint.

### Recovery and verification

Read the active fitted packet with [fitted.gd](fitted.gd) in Godot or
`pack_survivor.fitted` in Python. Use `previous` only for explicit recovery.
Re-recording movement takes the hand block from the current file, including
the original flex weights for each gesture. The normal motion publisher
rejects a different fitted block so an older lab, construction bake or prop
capture cannot silently replace the hands. For an intentional hand edit use
the [hand publication checks](../survivor_controls/README.md#publishing-an-authored-hand-change).

Version 4 preserves the 106-clip optical checkpoint with
`expand.prior_profile(packet)` as well as the 101-clip performance and
original fitted checkpoint. Use `expand.prior_performance(packet)` to
recover the preceding GLB. The compressed archive shares its embedded
fitted GLB with the new file and verifies the recovered SHA-256.
The previous fitted GLB is embedded byte for byte. Import
`previous` from [expand.py](expand.py) and call `previous(packet)`
on the file bytes to recover it with a SHA-256 check. The new
`performanceZlib` view stores the animation capture and studies using
the same framing as `fittedZlib`. Use `verify_survivor.performance(packet)`
for its directory and payload. The offsets are relative to the concatenated
fitted and performance payloads. Each action frame contains 89 floats.
The last three values after the two finger weights are horizontal and
vertical camera offsets and prop visibility. The new FP wrist transforms
are already camera relative. Pose data is sampled from the isolated yard,
including the current Heave and B Grounded settings.

Each fitted frame has 34 additional floats in `joints`. For left then
right, read two wrist quaternions, two sleeve quaternions (xyzw) and
one sleeve root offset. Original topology and parameters are preserved
in the recovery data. [correctives.py](correctives.py) evaluates the
captured poses, removes the existing garment skin transform and fits
standard morph targets. `terraForest.fit` records per-surface residuals
in millimetres, measured over all fitted vertices before import. Position
residuals are in local space. The camera check measures placement and
slide separately.

For comparable impacts, play **AxeChop**, **AxeChopStone** and
**AxeChopFlesh**. Add **Low** before the surface name for the crouch
or **FP_** at the start for the optical camera. **ShovelDigStone**
stops on hard material. **ShovelThrustSoil** keeps the original strike
time and extends the recovery to lift and spill. The current third-person
pick uses one resisted stop for stone and body contact. The two
first-person pick responses differ.

In the root extras, `terraForest.construction` references the original
construction GLB in a buffer view. `constructionSHA256` checks for accidental changes
to the original bytes. The embedded images share those bytes.
The `fittedZlib` view stores a zlib stream with a little-endian uint32
length, UTF-8 JSON directory and binary payload. Its uncompressed checksum
is `fittedSHA256`. Use `pack_survivor.fitted(packet)` to read it. Array
references are byte offset and length in the payload. Mesh data is in
Godot surface order, with right wrist coordinates before reflection unless
the shape specifies left. Each tool view/body frame stores seven 3D
transforms in order, left upper arm, forearm and wrist, then the right
chain, then the wrist-local tool. Each transform is three basis columns
and origin. Two feed weights follow, left then right, all 86 float32 values.
The original 86-float capture shares the standing optical track between
stances. For the new low contacts, read the 89-float performance records
with their own stance and lens references.

For offline Godot authoring use [fitted.gd](fitted.gd). Its reader restores
wrist-local surfaces, including UV cuts, palm texture and signed shader
coordinates, directly from these embedded buffers. It never runs the fit
or reads a MeshLibrary. For example, inside a protected editor check

```gdscript
var source := preload("res://authoring/lab_survivor/fitted.gd").new()
if source.read_current():
    var support := source.hand(false, "Slide")
    var view := source.sample("PickWide", 38, true)
    var camera_pose := source.pose("FP_PickWide", 38)
```

The sample holds the upper arms, forearms, hands, tool and feed values
for that tick. The older `sample` includes the original lens frame.
`pose` returns the new camera-relative capture and offset. The expanded scene includes a glTF camera. The HUD and foreground
depth pass remain in the game.

Run these from TerraForest. The reproducible packet uses the original
Python 3.15 encoder with zlib-ng. Set `TERRAFOREST_SURVIVOR_PYTHON` to a
Python interpreter with NumPy and Pillow for the in-memory chart and morph
worker. The verified worker uses Python 3.12.16, NumPy 2.3.5 and Pillow 13.0.0.
These are offline development tools. Floating-point libraries and PNG
encoders can affect byte-level reproduction. The last check compares
against a new capture in memory, including the
current Godot imports and the old MeshLibrary construction inputs.
The [capture](snapshot.gd) reads the fitted hands and their signed
charts directly from the current GLB. The motion publisher checks this
block so a recapture cannot restore the old palm or copy the last
gesture's weights. For an intended shape change follow the separate
[hand review](../survivor_controls/README.md#publishing-an-authored-hand-change).

```powershell
py -3 -B authoring/lab_survivor/check_hands.py
py -3 -B authoring/lab_survivor/verify_survivor.py
py -3 -B tools/run_godot_check.py humanoid_rig --godot "$env:GODOT_EXE" --isolated-render --timeout 600 --require "HUMANOID failures=0" -- --rig-source-check
```

For a new fitted snapshot, use the same protected check with
`--rig-source-control` twice, then `--rig-source-review` for the
[paired views](../../issues/h01-world-controls/README.md#fitted-survivor-source).
Use `--rig-source-stage` to stage a changed file within the
[storage allowance](../../docs/DEVELOPMENT_RETENTION.md). Confirm the
isolated receipts passed and the candidate SHA matches the review. Run
`verify_survivor.py --publish CURRENT_SHA256 REVIEWED_SHA256` with the two
full digests and repeat the check. Before publishing, use
`--rig-source-framing --review-staged` to check the staged candidate
against the live player. Omit the second flag to compare the saved file. Publication consumes the single
`.build/survivor-profile.glb.part` by atomic replacement. The older
`build.py --check` compares the embedded construction model and refuses to
flatten this checkpoint. The two adjacent PNGs are still construction inputs.

This file uses the existing TerraForest survivor, 05B, shaft fits,
supply shapes, portrait, workwear and motion solvers. The prop sources
are player_runtime item models, held supplies, the current tool drops,
the volumetric water bucket and the lab's own long axe and spade fit.
The tool drops retain their [character provenance](../../addons/characters/LICENSE.txt)
and [inventory scope](../../docs/LICENSE_INVENTORY.md#gap-002-verified-character-import-link-2026-12-08).
Original samples and geometry by TerraForest contributors with OpenAI
Codex are CC0-1.0. Inherited material retains its existing terms. The
authoring and verification scripts are 0BSD. No external models or
motion sources were added.

The study yard also uses a [one-handed grip](hatchet_reference.md).
The [bake instructions](hatchet_reference.md#regenerate-the-grip) cover
the finger joints, thumb saddle, palm texture and contact shading for the
existing TerraForest hatchet. After changing the hand or handle, recheck
the [pad contact and trail](../../issues/h01-world-controls/README.md#hatchet-palm-and-fingertip-contact)
and [thumb tip in grey and first person](../../issues/h01-world-controls/README.md#hatchet-thumb-tip).

The [yard tool poses](../../issues/h01-world-controls/README.md#shared-tool-poses)
reuse that hand bake, skin and the existing TerraForest pickup meshes.
[tool_sections.gd](tool_sections.gd) measures actual handle sections for
the seats in [hatchet.gd](../../addons/addon_character_calibration/anatomy/hatchet.gd).
The new motion and gesture data are original CC0-1.0 work by TerraForest
contributors with OpenAI Codex. The code is 0BSD. The previous player
supplies timing references in the check suite. Its geometry, skin and
animation tracks are never imported into the study hand.

The moving eyes revision uses new original CC0-1.0 globe and eyelid
geometry and motion authored for this survivor by TerraForest contributors
with OpenAI Codex. The procedural iris uses the existing portrait as a
colour reference. Lid skin comes from that same portrait. No external
eye model, animation clip or additional texture has been introduced.
The source atlas `detail.png` is the byte-identical third image from the
preceding GLB, now stored beside it for independent reuse.

The revised lid contours, inner canthi and UV mapping are original
CC0-1.0 additions for TerraForest made with Codex, with 0BSD generator
and shader code. They reuse the four existing image sources.

The fourth texture [face.png](face.png) and the corresponding baked face
are original CC0-1.0 work for TerraForest. OpenAI ImageGen produced the
unmodified 1,254 × 1,254 PNG on 2026-12-21 using this character's concept
and [uncapped studio renders](../../issues/h01-world-controls/images/survivor-head.jpg)
as references. The brief requested a straight-on, evenly lit close-up of
the fictional adult survivor, with hazel-green eyes, natural eyelids, a
defined nose, closed lips and light stubble. The source SHA-256 is
`f1440985eb669b69a43a3ca554045c07f8f06ca9765886d92f8416bc72e51854`.

The shoulder revision uses a third original CC0-1.0 albedo atlas generated
with OpenAI ImageGen for TerraForest on 2026-12-21. The prompt requested
three flat UV swatches for short dark chestnut hair tapering into neck
skin, an adult ear in profile, and worn olive canvas. The generated PNG
is stored unmodified in [detail.png](detail.png) with SHA-256
`887851dcd1b167c2003c793937b7763b247a57b795de4a882ef292d85a91cb36`.
The runtime material in `survivor.res` is derived from that source.

Created with OpenAI Codex for TerraForest on 2026-12-21. The user identified
their own v7/v8 vest comparison as CC0. The v8 panels guided a new image
generated in this conversation with OpenAI ImageGen. Brief for the texture
reference was a full-body T-pose with a friendly adult face, olive four-pocket
vest, rolled plaid sleeves, work trousers, boots and cap in a late PS3 game
style. The unmodified generated front image is embedded in the GLB with
SHA-256 `214f7391dc13da67ff3ae1d3e8416f7af4cfe34bc6a8faa31f8ba28cb8dfd0da`.
The original comparison sheet is not included. No mesh was extracted from
another character. Python and NumPy are external authoring tools.

The source has sixteen visible meshes and one alternate grip. The
front image supplies UV patches. A continuous canvas panel wraps around
the shoulders and back. The head and torso keep shared normals across
the material boundaries. Short hair follows the scalp down to the nape.
Both ears have a folded outer rim, inner ridges, recessed bowl and lobe.
The hands use vertex colours and an original dorsal hand texture generated
with OpenAI ImageGen for this model. Brief was for one adult right hand,
back facing the camera, with straight separated fingers on a neutral grey
background. The unmodified source is embedded with SHA-256
`ba9fdc510f05b1349eb5dccf88b36da656f90ce89f57c747cc841ac827b3916d`.
Only the baked mesh library is used in play. The first connected-hand
edition of the GLB has SHA-256
`e1a71ac30c8f51df5d33bc31a579665e4298a89a2ee0b3317e3aa2aed3da71d3`.
The matching Godot library has SHA-256
`741de969691b33dbed06cf4064edc1f087189de410d51a99af08f47569d14ec2`.

The [shoulder revision](../../issues/h01-world-controls/README.md#shoulders-nape-and-ears)
has GLB SHA-256 `3a0b8213d7c62e4896436333f36b8b168c76dc4bf057047969bd999447a0b635`
and Godot library SHA-256 `c76f50255c60f66fbefb5e5d05653d50ef251077f57f9b3a5725a39b7e9c4618`.

The [continuous head revision](../../issues/h01-world-controls/README.md#continuous-head-and-neck)
reuses the same three source images. The updated GLB has SHA-256
`2bd5593b975db5602c1941989e9c52bf54d80f67a3ae098194897b289fb24d7d`
and the library has SHA-256
`e6af7d7211c5387db3417e1c03fc1516fb93c9e8f57ab0da5ba936e67780ed47`.

The [dedicated face revision](../../issues/h01-world-controls/README.md#dedicated-face-texture)
has GLB SHA-256 `9ccc12b3b2cc14f67fb7c94ed85dbccd624b3031ae3a5b2208db838efedd22d7`
and Godot library SHA-256
`1584544bc6930ec07903c2261fbe9c3911d3f4c817d87bc656ac959b76bfd411`.

## Editing the survivor

The [moving eyes revision](../../issues/h01-world-controls/README.md#moving-eyes)
has GLB SHA-256 `44efab76b86212020ffc2fbc8212a463ed4610596602169efde29a05f7195c57`
and Godot library SHA-256
`92a14a7c1466fa8cf0c17caf811ea839e6861e37e91002c56755d43f2813c930`.

The [eyelid revision](../../issues/h01-world-controls/README.md#eyelid-and-inner-corner-revision)
has GLB SHA-256 `b8f6abd394e9b405cf1cbfc9b4f7ad5b09f2b309e04592dd7af39938665b9d4a`
and Godot library SHA-256
`c0982b30d973e0b76c307aa403b0dee461befee29273f4c4a69d828f6a9771d8`.

The [head turn trial](../../issues/h01-world-controls/README.md#head-and-neck-motion)
uses the same GLB, portrait, atlas and neck weights. Its Godot library
SHA-256 is `96e6df2bf6094c3ad4db77477a966f9eaeb8a993d76b8d97fb9be0e1a80ca204`.
The procedural motion and studio captures are original CC0-1.0 work by
TerraForest contributors with OpenAI Codex. The rig and shader code are
0BSD. No external movement data or assets were added.

### Survivor shape and workwear

The original construction mesh is the [model study](../../issues/h01-world-controls/README.md#survivor-shape-and-workwear).
The earlier `addons/addon_character_calibration/survivor.res` remains the head turn control. The
study is original CC0-1.0 work by TerraForest contributors with OpenAI
Codex, using the existing four sources and procedural flannel, twill
and leather swatches embedded in the GLB. The model, inherited lab scene
and studio renders carry that dedication. The builder, shaders and
verification changes are 0BSD. No new reference assets were imported.

The runtime [survivor](../../addons/addon_character_calibration/anatomy/survivor.res)
is the exact study library recorded below. Ship it with the original 0BSD
`joint`, `lower` and `grip` shaders in the same addon directory. The runtime
loads those resources directly. The authoring copies and ignored local
bake are inputs for development only. When publishing a replacement, verify
the source, update the packaged library and this hash, and test the world
and yard with the addon enabled and no feature arguments.

| Study asset | SHA-256 |
|---|---|
| `survivor.glb` performance source | `aa1b99408b9987e8efe1ff7dc8c86a004b2f7bb024ad51be5ec76d4cbba87b2f` |
| Embedded 106-clip optical checkpoint | `4c893a4d9ac30d324a0bb9c6754377c4bb470dc2f702104f6eb0db3d451ff190` |
| Embedded 101-clip performance | `16e795cfb51193131b6c1766c999bb310ce1de6f22592e076f445bb36a9d3bf0` |
| Embedded 05B checkpoint | `d388041b7dc577c6f1374db6aa3e10e26cee3ad11239bbb1a4a865e349040af7` |
| Embedded construction GLB | `bf26a93b83b239469d0c8eea3d06331f62d7b1e1fbc1b33450c92117b08fce02` |
| `.build/survivor-study.res` | `8c768682bcea637bc7c24275f7effbe4fe8f3cd97a5b67560e5b9c070bcdaa5a` |
| Foot placement control library | `a0f07fb4b65cdf92d7c651e1392ce08d186d2f00ba487c19449af35b1f780aea` |
| Knee control library | `4182eec4f600564ade55c7cfc99d83010c41d070ab2fd3c4c78a8bc0b45df2bb` |
| Lower shader embedded in the study control | `ebea0a7b829d0122bc62d007a3e541d6f6bba772baa6a35eb65fa7a3f7d5c14b` |
| [Study trouser shader](lower.gdshader) | `9dddf3dce55bb013dd0f04b02d027a296c2be4406b1e62cc1f309755e97f5f22` |
| Embedded trouser twill PNG | `dc315e70c207b3ab477b47e23cf6bda6e5b36820519b3c670504edbb2c239f8c` |
| Embedded boot leather PNG | `739a8e84d43ca81a953cb3e362428d7e884d633f3ba3b0e94fbbf8c1b6b87398` |
| Lower body control GLB | `37fd60c7f08e7fcbba879c5496395205ea4bf4e1eb6f1298797d74eaf612090c` |
| Lower body control library | `dde5c7862f6163257b4602701beb4fcee48f36346c3cb6261efb69f8b5d68b43` |
| Embedded woven plaid PNG | `de7fb24b63a56f1cc9a53572b2570c8e1349dc04dc21029e78d12db2c9fd7bd9` |
| Thumb and plaid control GLB | `fdce92dff6ff507b367203e01b0d54f1428bd3e16693e3e708c71a94230c9768` |
| Thumb and plaid control library | `5240d2dd7f7295d5af1bd8ef79a200a0bbf445134e2c6aad2bb2a7df0b8d4757` |
| Sleeve and hand control GLB | `a7d6dd7c5ba75b534c3214f188d090e711c324815bbc54ccda6bbef8fdbba9a6` |
| Sleeve and hand control library | `ca0bd05cca6626c47e9c5d6017b0080b6bbf89cf6207d78e5bae7976113a0b8f` |
| Arm control GLB, `f9cd39ab` | `fcaddc71b2889bb0135dc65d4638ddca2e7478dfb85f5af20fc40fec5aa4cb67` |
| Arm control library, `f9cd39ab` | `4095054bb8214a4d67a7a8f54ee3e97b1c72e4e5cf6870b5acfc225e33fb44cb` |
| Previous study GLB | `610b8ee11e93165e0282286ded964d99e396acdcb12e47e14341c61073ca2f07` |
| Previous study library | `7e98d3bbfcfad289487fde6384ed11c16de34d4cb5d8176ed77b6512fe9236e9` |

The [crouch and stair balance trial](../../issues/h01-world-controls/README.md#crouch-and-stair-balance)
applies the local shader to the study human's pelvis at selection time.
The study bake above stays unchanged for comparisons. The material uses
its twill texture and roughness. H01 and the boots keep their own materials.
The review manifest records both the library and the shader hashes.

The [sideburn and earlobe revision](../../issues/h01-world-controls/README.md#sideburns-and-earlobes)
uses the fine ends of the existing hair texture. The sideburn tapers toward
the cheek independently of the crown. Each ear keeps 392 vertices, with
more samples along the lower contour. The inner surface turns into the
head and blends into the same skin sample as the cheek and nape.

Build the study from the project directory, then run
[yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
with **F6**. Use **P** to switch between the human and H01. The station
**1** figure and the playable character use the same local resource.

```powershell
py -3 -B authoring/lab_survivor/build.py --check
py -3 -B tools/run_godot_check.py character_calibration --headless --require "CALIBRATION failures=0" -- --bake-survivor --study-survivor
py -3 -B tools/run_godot_check.py character_calibration --headless --require "CALIBRATION failures=0" -- --study-survivor --survivor --yard-steps --eye-tracking
```

The study changes the forehead, cheeks, chin, jaw and ears around
the existing eye centres. Crown shading blends into a swept top
projection. The vest uses a continuous canvas chart with raised armhole
binding. Each pocket and its turned flap are fitted against the actual
chest triangles. Vertex alpha on the workwear surface marks metal for
the zipper and press studs. The sleeve folds are oblique and the
forearm texture now runs in one direction from the wrist to the cuff.
The GLB contains the source colours and geometry. Inspect the material
response, neck, eyelids and bending joints in Godot.

### Mesh and rig

The [lower body study](../../issues/h01-world-controls/README.md#pelvis-trousers-and-boots)
uses [lower_body.py](lower_body.py) to generate the trousers, boots and
two seeded 128 × 128 material tiles. The trouser shell shares vertices
along the fly, seat and crotch. Its only open edge loop is under the vest
at the waist. The study library carries the `fitted_trousers` marker.
It keeps the four thigh and shin nodes as pose markers, with
[lower.gdshader](lower.gdshader) bending one garment from the visible pose.
The sole rocks around its tread and the cuff turns with the boot in swing.
The [knee study](../../issues/h01-world-controls/README.md#knee-folds-in-motion)
uses the same GLB. The shader bends the fabric about the thigh and shin
bisector, carries the side seam around the hinge during a deep crouch
and increases the diagonal compression folds with knee flexion. The
front stretches smooth over the kneecap. No new joint or texture is needed.
The [crouch and stair study](../../issues/h01-world-controls/README.md#crouch-and-stair-contact)
rotates the centre seam with both thighs in a squat and blends the gusset
into each leg. The `plant_boots` marker lets the study rig plant its soles
on the yard's fixed stair flights. Both changes use the same mesh and maps.
These original models, tiles and review renders are CC0-1.0 work by
TerraForest contributors with OpenAI Codex. The original code is 0BSD.

The embedded construction model needs `face.png` and `detail.png` beside the GLB for the legacy bake.
Its joint-local axes match the lab's poses.
Each hand, including the thumb and the entire forearm, is one closed
surface. The generator verifies each shared edge has two opposite windings
and checks the topology of each hand. The separate `GripR` mesh is outside
the default scene. The lab keeps the elbow nodes as pose markers and
uses [joint.gdshader](joint.gdshader) to bend the wrists and sleeves on
the GPU in Godot. As the upper arm lowers, the sleeve cap moves inward and down
relative to the torso. The rolled edge ends above the elbow. Three
extra loops on the forearm carry the upper arm rotation into the
sleeve, with a second bend centred 26 cm behind the wrist. Five
24-vertex sleeve loops were reassigned to three 40-vertex skin loops.
The equipped hand has the same extension in its alternative mesh.
The [arm study](../../issues/h01-world-controls/README.md#survivor-arms)
uses the local library's `tailored_arms` marker to select the adjusted
resting pose and gait for the unladen survivor. The H01 pose, previous
library and raised wrist targets remain available.

The [underarm and finger study](../../issues/h01-world-controls/README.md#underarms-and-relaxed-fingers)
uses the `relaxed_hands` marker. The inner sleeve uses vertex alpha for
vertical ease as the shoulder drops. On the hands the same channel
weights a small passive bend over the four finger joints at the palm.
The thumb has its own resting shape. The grip mesh is unchanged.
These original CC0-1.0 additions and renders by TerraForest contributors
with OpenAI Codex use the preceding arm study and its four textures.
The new generator, pose, shader and check code is 0BSD.

The [thumb web and shoulder plaid](../../issues/h01-world-controls/README.md#thumb-web-and-shoulder-plaid)
revision reuses the hand atlas. Three loops taper from the palm into
the thumb. The index edge has separate texture samples. The new
`SleevePlaid` material uses one 128 × 128 repeat shared across the
sleeves. In [build.py](build.py), `woven_plaid` generates its yarn
colours and weave, `sleeve_pattern` defines the flattened panels in
millimetres and `unwrap_sleeve` cuts the inner seam after smoothing.
The pattern follows the lowered shoulder with six 56 mm checks around
the sleeve. Geometry, textile, UVs and captures are original CC0-1.0
work by TerraForest contributors with OpenAI Codex, 2026-12-22.
The generator and studio changes are 0BSD. No external textile was used.
The generator checks the visible collar rings against the neck in the
neutral pose, allowing the underside of the binding to meet the skin.
There is no exported animation skeleton, per-finger animation or dedicated
palm texture.

The neck, chin, cheeks and full scalp form one closed surface on the eye
pivot. The ears are separate folds within the same mesh. The GLB keeps
`Cap` as a separate object on that pivot. The bake appends it to the
head as the third surface so it follows first-person shadow rules.
The lab's `Neck` node remains available as a pose marker for H01.

The portrait covers the front of the head. The closed lip seam sits
65.6 mm below the eye pivot. The generator cuts two sockets into the
portrait and sews the lid loops to the surrounding skin. `EyeL` and
`EyeR` are separate 14 mm radius spheres with centres 63 mm apart.
The lab attaches them to `Head` and rotates them about local origins.
[eye.gdshader](eye.gdshader) maps the lower part of each hazel iris
from the portrait, draws the pupil, shades the whites under the lids
and adds a view-dependent reflection. The expression below the eyes
is fixed. Hair, ears and cap retain their original texture sources.

[neck.gdshader](neck.gdshader) uses the second UV channel for the collar
weight and skin blend. On the lids, UV2.x above 1.5 encodes vertical
tracking and UV2.y gives the travel to closure in millimetres. The vertex
shader rolls these vertices along the curvature of the globe. The base
of the neck follows the vest after interpolation.
On the moving loops, vertex alpha selects how much skin to expose as
the lid closes. The shader maps that skin using the deformed position
at about eight source pixels per millimetre. The narrow lash band moves
with its edge. The nasal end of the opening rolls into a softly tinted
pad. Only the surrounding skin changes, keeping both globe pivots fixed.
The upper head carries the eyes. The lab rotates the skull around two
neck pivots and progressively cancels that rotation down to the vest.
The cap moves with the skull in play. Both texture regions use the same
rest-space coordinates for neutral skin near the jaw and hairline.
The bake preserves positions without per-surface quantization on this
mesh and checks matching positions, weights and normals along the split.
Use Godot to review the colour transition and deformation. A generic
GLB viewer shows the underlying textures without these shaders.

Run these commands from `TerraForest` with NumPy installed in the selected
Python interpreter. The generator reuses two embedded images and verifies
both adjacent PNGs. Keep all three source files while rebuilding. The bake
hashes the construction GLB, both PNGs and the shaders, and skips unchanged inputs. The lab library
bundles the shaders, lossless concept and hand textures, and compressed
copies of the detail atlas and portrait at quality 0.94.

```powershell
py -3 -B authoring/lab_survivor/build.py
py -3 -B authoring/lab_survivor/build.py --check
py -3 -B tools/run_godot_check.py character_calibration --headless --require "CALIBRATION failures=0" -- --bake-survivor --study-survivor
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --head
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --hand-detail
```

Append `--study-survivor` to the studio commands for the candidate.
Omit it on those checks for the installed character. On the bake command
omitting it replaces the installed library, which is pending review.
For close views of both ears add `--ear-detail` to `--head`.
Replace `--head` with `--eyes` to inspect six eye poses or `--eye-motion`
to record four seconds of the lab's blink and fixation controller.
Use `--eyes --lid-detail` for one eye at higher magnification. Use
`--eye-motion --full-face` for six seconds of the uncapped head.
Add `--eyes` to the latter for a still strip of the same sequence.
For head motion use `--eye-motion --torso`. Add `--full-face --eyes`
for a still strip with the same framing. A shader-only update can use
`--bake-survivor --refresh-neck` if the other bake inputs are unchanged.
The `--head` studio sheet shows six angles with the cap removed from
the studio instance. Append `--face` to that command for three tighter
angles. The game keeps the cap. Omit `--head` or
`--hand-detail` for the whole T-pose. Omit both studio flags for
the player camera, downward look and third-person view. Add `--abilities`
to that yard run for the pickaxe, ladder and pool.

For matched upper-body comparisons, replace `--hand-detail` with
`--torso` for the front, three-quarter and elevated profile views, or
`--torso --rear` for the rear three-quarter, back and high oblique views.
Each run uses one studio image slot. The left column holds the T-pose
and the right column uses the lab's standing pose with hands lowered.
