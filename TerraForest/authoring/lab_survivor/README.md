# Lab survivor

The original model, hand poses and texture in `survivor.glb` and the
corresponding `addons/addon_character_calibration/survivor.res` are
dedicated to the public domain under CC0-1.0 by the TerraForest contributors.
Original generator and integration code are 0BSD.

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

The current editable GLB is the [model study](../../issues/h01-world-controls/README.md#survivor-shape-and-workwear).
The installed `survivor.res` remains the preceding head turn model. The
study is original CC0-1.0 work by TerraForest contributors with OpenAI
Codex, using the existing four sources and procedural flannel, twill
and leather swatches embedded in the GLB. The model, inherited lab scene
and studio renders carry that dedication. The builder, shaders and
verification changes are 0BSD. No new reference assets were imported.

| Study asset | SHA-256 |
|---|---|
| `survivor.glb` | `bf26a93b83b239469d0c8eea3d06331f62d7b1e1fbc1b33450c92117b08fce02` |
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

Keep `face.png` and `detail.png` next to `survivor.glb` when copying the editable model.
The GLB opens in a T-pose. Its joint-local axes match the lab's poses.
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
hashes the GLB, both PNGs and three shaders, and skips unchanged inputs. The lab library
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
