# Clyoan weapons · First-person motion study

This folder contains the authoring sources. The separate [Clyoan weapons
addon](../../addons/addon_clyoan_weapons/README.md) consumes the published
VORAN and iron-sight KORVEN scenes. The standalone motion studies stay independent of gameplay.
See [the intake record](NOTICE.md) and [source manifest](clyoan/MANIFEST.csv).
The source folder is excluded from the editor scan.

## Weapon hands

The [source catalog](weapon_hands.json) pairs each weapon with its two
fitted hand surfaces. Keep the pair, grip offsets, materials and any
weapon-specific animation together when preparing the separate
[weapons addon](../../addons/addon_clyoan_weapons/README.md).
The [survivor](../lab_survivor/survivor.glb) supplies the base anatomy and
skin. Its empty hands, tool grips and body clips stay in the character.

The [offline builder](weapon_hand_assembly.gd) prepares a Godot
`PackedScene` per catalog entry in memory. It retains the prop, both
hands, wrist transforms, materials and any rig and motion tracks. It
removes review cameras, lighting, guides, sound and effects. The KORVEN
and VORAN clips play once on request. The original
review scenes keep their cameras and playback settings. The
[assembly check](check_weapon_hands.gd) exercises all three variants.
Ship prepared resources with the addon. A build must never read the
authoring folder or use these private review captures.

An authoring tool can prepare the assembly without entering the scene tree.

```gdscript
const WeaponHands = preload("res://authoring/ranged_weapons/weapon_hand_assembly.gd")

func prepare_grip(weapon: String, variant: String) -> PackedScene:
    return WeaponHands.prepare(WeaponHands.catalog(), weapon, variant)
```

| Weapon | Variant | Prepared content |
| --- | --- | --- |
| `korven` | `iron` or `holo` | K20 grip, two 18-bone rigs and one idle to recovery clip |
| `voran` | `standard` | Level grip, two 18-bone rigs and one three-shot clip |

An unknown item or variant returns `null`. The catalog pins the source GLB
digest. Run the headless check after a source change to catch stale fits.

On equip, the active character should show one pair of first-person hands
for a supported weapon. On unequip, a tool change or addon disable, cancel
weapon playback and restore the character's own presentation. A missing
or incompatible pair leaves the existing equipment view in charge. The
host keeps inventory, ammunition and action timing. See the [provider
contract](../../docs/PLAYER_VIEWS.md) and [normal activation checks](../../docs/ADDON_WORKFLOW.md#normal-addon-activation).
The [weapon publisher](bake_pistol.gd) uses this catalog at build time
and adds a silent copy of the reload keys. Both clips run on the same
two skeletons. Run the [saved-world launcher](check_game.py) with
`bake --korven --isolated-render` for the K20 iron-sight rifle.
The Holo model remains an authoring study.

## Reload trials

**Approved authoring snapshot, 2026-12-31.** The approval covers the
first-person magazine changes for KORVEN with iron sights and VORAN.
Both run for 240 frames at 60 Hz with the existing stereo cues. The
standalone scenes leave the character, equipment and gameplay unchanged.

The [KORVEN iron rifle](KORVEN_Reload.tscn) and [VORAN pistol](VORAN_Reload.tscn)
each inherit the weapon's approved firing scene. [The scene script](reload_scene.gd)
builds the [reload keys](reload_action.gd) in memory when the scene
starts. The player exposes `Handling/KORVEN_Reload` or
`Handling/VORAN_Reload` in its animation library at runtime.
The original scenes and the weapon catalog retain the firing actions.

The right hand keeps its grip. The left releases, reaches below the
frame and returns with a second instance of the source magazine. The
empty magazine falls away. The replacement seats at frame 133, then
the support hand clears the base and returns. These are magazine-only
studies. They omit a slide or charging-handle pull, pouch pickup,
body rig and ammunition logic.

From `TerraForest`, use the [protected launcher](reload_review.py).
Run `-play` to check the inherited scene or `-film` to watch a rendered
copy from the resulting receipt. The `-angles` comparison also needs
the fitted survivor identified by [the catalog](weapon_hands.json).
Substitute `voran` for `korven` to check the pistol. Use a completed
`trial` timestamp to run the NumPy geometry check.

```powershell
py -3 -B authoring/ranged_weapons/reload_review.py korven-trial --isolated-render
python -B authoring/ranged_weapons/verify_reload.py $trialTimestamp
py -3 -B authoring/ranged_weapons/reload_review.py korven-angles --isolated-render
py -3 -B authoring/ranged_weapons/reload_review.py korven-play --isolated-render
py -3 -B authoring/ranged_weapons/reload_review.py korven-film --isolated-render
```

The trial produces a 16-frame overview and captures the real skin
weights and transforms. The playback check runs the inherited scene
with its audio cue. Movie encoding uses FFmpeg and ffprobe. Use the
`-rest` and `-profile` modes twice each to compare the original firing
action and the reload across 240 samples each. These actions have
different outputs. See [measurements and remaining checks](../../issues/ranged-hand-rig/README.md#reload-trials).

## VORAN motion

Open [VORAN_Motion.scn](VORAN_Motion.scn) in Godot 4.7.2 and select
`AnimationPlayer` to scrub `VORAN_Idle_Aim_Fire_Recovery`. This self-contained
review loops for five seconds. The [fitted scene](#voran-fitted-hands)
remains the editable source for the rest pose, material and guides.
See the [movies, hand checks and timings](../../issues/ranged-hand-rig/README.md#voran-motion).

| Frames at 60 Hz | Action |
| --- | --- |
| 0–42 | Hold the fitted grip with slight breathing. |
| 43–110 | Align the sights and curl the right index into the guard. |
| 111–206 | Squeeze, fire and reset three times. Discharges fall on 124, 155 and 190. |
| 207–299 | Extend the index and lower the pistol. Frame 300 closes the loop. |

[Skin weights](voran_rig.gd) preserve the fitted charts and duplicate
the weights at seams. [Motion keys](voran_action.gd) drive both arms,
the index, trigger, slide and bridge. The review also animates the lens,
flash, ejected cases, smoke and two stereo tracks. The right-side
inspection movie follows the pistol and hides the flash so the finger
and trigger remain visible. The clip has no reload.

Run these checks individually from `TerraForest`. The [protected launcher](voran_motion.py)
prints the receipt timestamp. A bake writes a candidate under
`reports/voran_motion` and leaves the existing scene untouched. Check the
receipt and re-open the candidate before replacing the authoring asset.
All playback modes use the current authoring asset. Pass the printed
sweep timestamp to the Python and NumPy geometry check.

```powershell
py -3 -B authoring/ranged_weapons/voran_motion.py bake
py -3 -B authoring/ranged_weapons/voran_motion.py sweep
python -B authoring/ranged_weapons/verify_voran_motion.py $sweepTimestamp
py -3 -B authoring/ranged_weapons/voran_motion.py assembly
py -3 -B authoring/ranged_weapons/voran_motion.py play --isolated-render
py -3 -B authoring/ranged_weapons/voran_motion.py inspect --isolated-render
py -3 -B authoring/ranged_weapons/voran_motion.py film --isolated-render
py -3 -B authoring/ranged_weapons/voran_motion.py detail --isolated-render
```

For timing, run `rest --isolated-render` twice on the static scene and
`profile --isolated-render` twice on the motion scene. The launcher checks
the [cumulative allowance](../../docs/DEVELOPMENT_RETENTION.md#voran-motion-review)
before every run. Reuse matching review files. The movies require FFmpeg
and ffprobe on PATH.

## VORAN fitted hands

The 2026-12-30 snapshot includes a self-contained Godot scene. Both the
scene and the `--geometry-only` check work without the separate fitted
survivor. Rebuilding the scene or running the full source checks requires
the exact local survivor in [weapon_hands.json](weapon_hands.json).
The older survivor in the base checkout has a different digest. Keep
the source check in place. The private images and prior review receipts
referenced below stay local.

Open [VORAN_Fitted.scn](VORAN_Fitted.scn) in Godot 4.7.2. The authoring
folder is excluded from editor scans, so copy the scene into a scanned
folder of a review project. Preview the `FirstPerson` camera at 16:9.
Under `VORAN_Assembly`, select `Support/Skin` or `Primary/Skin` to inspect
each hand and `Pistol` to isolate the prop. Show `Guides` to see the 33
support and 44 primary curves. Both groups can be hidden separately.
The ten mint [web guides](voran_web_guide.obj) in `Guides/Primary` follow
the right wrist. `R_Web_Contact` and `R_Web_Slide` mark the skin against
the rear frame and the outer edge beside the slide. The eight other
`R_Web_` lines follow constant texture coordinates across the fitted web.
The comparison sheet shows the reference contours on both grips, then
the fitted grid with the two edges in gold.

The [left support hand](voran_left_fit.obj) and [right primary hand](voran_right_fit.obj)
are the editable surfaces for the [static review](../../issues/ranged-hand-rig/README.md#voran-skin-detail).
Both use the F267 wrist frames in metres. Align each OBJ with its wrist-local
[guides](#voran-grip-guides) at identity. Keep vertex and face order when
editing. The OBJ has welded positions, normals and per-vertex ambient
occlusion. It relies on the survivor for UVs and the separate nail and palm
maps. [The loader](voran_surface.gd) restores the 161 duplicated seam
vertices on each hand and verifies the original triangle layout.

The right thumb overlaps the left. Both thumb pads moved as rigid
sections with their nails. The right index rests along the pistol frame.
The second pass shapes the right thumb web and the base of the index
beside the slide. It preserves the first fit's left hand, thumb joint
centres and nail positions. The local skin falloff follows the mesh in
pistol space. The third pass rounds the outside of the index base. It
keeps the web against the slide and the finger poses in place. The fourth
pass blends the two peaks above the index and smooths the back of the hand
into the wrist. The 90° view uses the same camera and light settings as
the [earlier right side](../../reports/voran_right_side/20261230T173655202251Z/voran-right-profile.jpg).
The fifth pass extends the right index without moving its root, the other
digits or the wrists. The original eye view is unchanged. The fitted
scene uses the index mesh to place its centreline and two joint contours.
The sixth pass lowers the extended index and removes the raised section
above the finger base. This exposes more of the slide in the eye view.
The next pass removes the flat colour and extra light on the right web.
The level grip brings the upper hand contour within 1 mm of the index
base over the marked 50 mm span. The web wraps forward under the slide.
The support hand, extended finger and wrist transforms stay in place.
The original OBJ guides still show the F267 bend.

The thumb skin pass kept all positions of the level grip. It softened
the surface normals and occlusion beside the slide and
under the thumb. It mapped the back of the hand across the stretched
web in millimetres and blended into the existing map before the wrist
and outer edge. The rear frame fit adjusts the width of the index
base and draws the web closer to the frame. The
orthographic top contour stays fixed. The right OBJ now includes a
second chart in millimetres. Each corner indexes position, patch
coordinate and normal. The first `vt` is the fallback outside the web.
The loader puts the two coordinates in `CUSTOM1` on the right hand.
Keep them welded across the original atlas seams.

The contact pass extends the unfolded patch under the right thumb.
The shader samples fine grain in three dimensions across the curved web.
The contact check compares the side silhouette and measures distortion
on the same visible triangles of the previous and current right hand.
Keep the prior `voran_web_guide.obj` beside its right hand OBJ for the
full check.

The skin detail pass keeps the web contact mesh. In the fitted right
hand material, curved folds follow the thumb joint and the fine grain
changes direction across the thumb pad. The hand uses the original
source maps. Compare the marked regions on the saved first-person
sheets at the same scale before changing the grip.
The [skin study](voran_skin.gdshader) uses the fitted coordinates for
joint folds and the original bind coordinates for arm hair. This is
one static pose. Changing the grip requires a fresh contact and shading
review before animation.

Run from the TerraForest directory. The portable surface check needs
NumPy. The full check uses the installed fitted survivor. Add Pillow and
the [original private image](NOTICE.md#voran-grip-guides) for the mask
comparison. These checks do not modify the source meshes.

```powershell
python -B authoring/ranged_weapons/check_voran_fit.py --geometry-only
python -B authoring/ranged_weapons/check_voran_fit.py --reference $pistolPNG
$oldRight = "reports/voran_web/20261230T155921642157Z/voran_right_fit.obj"
$webRight = "reports/voran_knuckle/20261230T165612162302Z/voran_right_fit.obj"
$rounded = "reports/voran_side_fit/20261230T174628120769Z/voran_right_fit.obj"
$bent = "reports/voran_index/20261230T184002668180Z/voran_right_fit.obj"
$straight = "reports/voran_index_shape/20261230T185710096917Z/voran_right_fit.obj"
$lowered = "reports/voran_dorsum/20261230T193109097605Z/voran_right_fit.obj"
$arched = "reports/voran_level/20261230T193705239073Z/voran_right_fit.obj"
$level = "reports/voran_thumb_skin/20261230T195154368504Z/voran_right_fit.obj"
$skin = "reports/voran_rear_frame/20261230T200729832178Z/voran_right_fit.obj"
$rear = "reports/voran_web_contact/20261230T205214062326Z/voran_right_fit.obj"
python -B authoring/ranged_weapons/check_voran_fit.py --web-control $oldRight --knuckle-control $webRight --side-control $rounded --index-control $bent --shape-control $straight --dorsum-control $lowered --level-control $arched --skin-control $level --rear-control $skin --contact-control $rear --reference $pistolPNG
py -3 -B authoring/ranged_weapons/review_voran.py profile --skin-detail --isolated-render
py -3 -B authoring/ranged_weapons/review_voran.py compare --skin-detail --isolated-render --reference $pistolPNG
py -3 -B authoring/ranged_weapons/review_voran.py views --skin-detail --isolated-render
py -3 -B authoring/ranged_weapons/review_voran.py reopen --skin-detail --isolated-render
```

The first two commands work without previous receipts. Use all ten
controls together to check each pass against its input. Use `--contact-control $rear`
alone to check the side profile, the ten 3D guides and the web chart.
With the reference, the same option checks the change in coverage.
Include it when checking previous passes so each reads its original mesh.
The full check verifies the index segment lengths, joint angles, fingertip
shape and frame clearance. It compares each hand's visible pixels at the
original 1672 × 941 camera. The private reference is used only for
measurements and review sheets.

The `reopen` check compares the embedded hand arrays, wrist transforms,
material frames, guide points and camera with a new assembly from source.
To rebuild after editing, run `bake --skin-detail --isolated-render` with the same tool.
It writes a separate scene inside the new receipt and checks it after
loading from disk. The original study stays in place.

The comparison uses identical crops of the supplied view and a 3344 × 1882
Godot render. The separate `base` and `cost` modes use the same 1920 × 1080
camera and lighting for 24 warm-up frames and 90 timed frames. Use
`--isolated-render` with each. The `cost --skin-detail` check measures the fitted
hands. Reuse the [saved comparisons](../../issues/ranged-hand-rig/README.md#voran-skin-detail)
when the inputs match. The [local review limit](../../docs/DEVELOPMENT_RETENTION.md#voran-skin-detail)
covers the entire set of attempts.

## VORAN grip guides

The [paired curves](voran_guide.obj) sit at the VORAN model origin, in
metres with +Y up and the muzzle along −Z. Import the OBJ as lines, keeping
its origin and scale. The [left](voran_left_guide.obj) and
[right](voran_right_guide.obj) sets contain the same curves in each
F267 wrist's local coordinates. Parent each one to its corresponding
hand frame, with no extra mirror. The saved pose and camera are unchanged.
See the [comparison and five-angle checks](../../issues/ranged-hand-rig/README.md#voran-grip-guides).

Group names start with `L_` for the support hand or `R_` for the primary.

- `Edge` marks the outline and right thumb web. `Seam_Overlap` is the
  right thumb and palm in front. `Behind_Overlap` estimates the hidden
  left edge. `Nail`, `Fold`, `Pad` and `Palm` mark the visible surface.
- `Axis_Thumb` keeps the three measured F267 link lengths. Five
  `Ring_Thumb` sections mark the base, MCP, IP, pulp and tip. Four
  `Rail_Thumb` curves follow the sides of each pad.
- `Base`, `Wrap` and `Joint` mark the existing wrists, cuffs, knuckles
  and finger bends. Their positions come from F267. A single image
  leaves depth and the concealed fingers uncertain.

Run from `TerraForest`. The first two checks use NumPy and the existing
pistol and pose data. The image check also needs Pillow and `$pistolPNG`
set to the [original reference](NOTICE.md#voran-grip-guides). Omit
`--geometry-only` to compare against the fitted survivor as well. The
last two commands need that survivor and produce private Godot review
sheets under the [local allowance](../../docs/DEVELOPMENT_RETENTION.md#voran-hand-guides).

```powershell
python -B authoring/ranged_weapons/voran_guide.py --geometry-only
python -B authoring/ranged_weapons/voran_guide.py --geometry-only --reference $pistolPNG
py -3 -B authoring/ranged_weapons/review_voran.py front --isolated-render --reference $pistolPNG
py -3 -B authoring/ranged_weapons/review_voran.py angles --isolated-render
```

For reproducible edits, change the controls in [voran_guide.py](voran_guide.py).
Running it with `--write` replaces all three OBJ files, including direct
edits. Keep the two review camera constants `CAL` in sync when changing
the view in the generator and [Godot review](voran_view.gd).

## KORVEN motion

The approved five-second animation uses the narrower K20 grip from
`c6d5f364`. [The review](../../issues/ranged-hand-rig/README.md#korven-motion)
records the checks, limitations and local film and comparison receipts.
Approval covers this authoring checkpoint only. The shared character and
gameplay are unchanged.

Open [KORVEN Iron](KORVEN_K20_Iron.scn) or [KORVEN Holo](KORVEN_K20_Holo.scn)
in Godot 4.7.2 and use
`AnimationPlayer` to scrub `KORVEN_Idle_Aim_Burst_Recovery`. The assets and
audio are embedded. The saved take plays on load. The original, narrower
mesh and both grip transforms are the bind pose. Under `KORVEN_Assembly`,
`Support` and `Primary` each own a skinned hand with 18 bones. Each digit
has three joints. The wrists, forearms and thumb pads are separate.
Seeking to the beginning restores the starting grip.

| Frames at 60 Hz | Action |
| --- | --- |
| 0–53 | Ready with breathing and lateral sway. |
| 54–103 | Raise and roll in, bringing the sight to the eye. |
| 104–131 | Hold aim, brace, curl the right index and take up the trigger. |
| 132, 138, 144, 150 | Four discharges on a continuous squeeze. The bolt cycles each time, with delayed ejection and overlapping kick and recovery. |
| 151–199 | Release, settle and hold the sight. |
| 200–260 | Lower the rifle. |
| 261–300 | Return to ready. The film ends at 299 to avoid repeating the seam at 300. |

The right index curls within reach. Its pad still falls short of
`Control` and the trigger has its own track. Do not treat this clip as a
contact solution for reloads or full-body use.

Run the protected playback checks from TerraForest. These use the two
approved scenes and do not require a separate fitted character or any
local reports.

```powershell
py -3 -B authoring/ranged_weapons/korven_check.py play --isolated-render --iron
py -3 -B authoring/ranged_weapons/korven_check.py play --isolated-render
```

Rebuilding from the fitted mesh and generating comparison panels require
the separate survivor at the digest in [NOTICE](NOTICE.md#korven-left-hand-mesh).
The launcher admits each write against the separate
[motion allowance](../../docs/DEVELOPMENT_RETENTION.md#korven-motion-review).
Use the retained receipts first. The commands below are individual checks,
not a batch to repeat into the same allowance.

```powershell
py -3 -B authoring/ranged_weapons/korven_check.py check
py -3 -B authoring/ranged_weapons/korven_check.py sweep
python -B authoring/ranged_weapons/verify_korven.py reports/korven_motion/<sweep-receipt>
py -3 -B authoring/ranged_weapons/korven_check.py film --isolated-render
py -3 -B authoring/ranged_weapons/korven_check.py detail --isolated-render
py -3 -B authoring/ranged_weapons/korven_check.py pack --isolated-render
py -3 -B authoring/ranged_weapons/korven_check.py bake --isolated-render
py -3 -B authoring/ranged_weapons/korven_check.py angles --isolated-render --reopen <bake-receipt>
py -3 -B authoring/ranged_weapons/korven_check.py play --isolated-render --reopen <bake-receipt>
py -3 -B authoring/ranged_weapons/korven_check.py profile --isolated-render --control
py -3 -B authoring/ranged_weapons/korven_check.py profile --isolated-render
```

Replace the placeholders with receipt directory names. Add `--iron`
for the plain rifle, using its own matching bake for playback. The sweep
verifier needs NumPy. It reconstructs the skinned vertices from the
uploaded weights and bone matrices and checks both rifle surfaces.
Film and detail use FFmpeg and ffprobe. The pack check compares the
editable tracks with the procedural action in memory. Bake also writes
and reopens a scene. Angles checks a saved scene in a fresh process.
Play lets the scene advance through a full loop and checks the camera,
index motion, four cases, muzzle, audio output and return to rest.
Profile compares the same camera and action with and without skinning.

## 2026-12-30 authoring baseline

The maintainer requested a snapshot of the Clyoan study at the narrower
KORVEN thumb-pad preview. Keep the rounded parent, the six target curves
and the reversible width change together. This checkpoint leaves the
shared survivor and gameplay untouched. Static visual approval, animation
and cost qualification were open at that checkpoint.

From TerraForest with Python and NumPy, verify the saved models and
grip geometry independently of the installed character.

```powershell
python -B authoring/ranged_weapons/check_thenar.py --geometry-only
```

The complete fitted check and Godot workbench require the separate
fitted survivor at the [recorded digest](NOTICE.md#korven-left-hand-mesh).
The older construction-only GLB cannot supply its fitted packets.
The checkpoint excludes private reference sheets, local reports and
the modified shared character. The evidence links below refer to the
retained local review. Use the OBJ files for a portable 3D inspection.

## KORVEN support hand in 3D

Open [the rounded palm](korven_palm.obj) and [the six thumb-pad guides](korven_thenar.obj)
at the same origin in wrist-local metres. The three gold sections set the
target widths at the neck, middle and heel of the pad. Three mint curves
run lengthwise along its outside, crown and inside. The guide stays fixed
when the preview switches widths. The [width adjustment](thenar_width.gd)
acts only across the marked pad, up to 6.5%. Depth, length, nail, fingers,
forearm and grip stay fixed. Both rifles use the same static study.

See the [two views and full eye frame](../../issues/ranged-hand-rig/README.md#korven-thumb-pad)
before running a new capture. The retained review has about 101 KiB left
under its static cap, less than the 435 KiB planned for a new comparison.
The first command below requires Python with NumPy and writes no files.
It checks the two surfaces, curves, section widths, marked extent, fixed
points and both props. The capture commands document reproduction from
TerraForest when report space is available. Run them individually.

```powershell
python -B authoring/ranged_weapons/check_thenar.py
py -3 -B authoring/ranged_weapons/check.py pairs --isolated-render --guide --narrow
py -3 -B authoring/ranged_weapons/check.py pairs --isolated-render --guide --references $pistolPNG $riflePNG
py -3 -B authoring/ranged_weapons/check.py pairs --isolated-render --guide --cage
```

`--guide --narrow` compares the rounded surface, target over the current
grip, narrowed preview and neutral preview in `korven-guide.jpg`. It also
saves `korven-eye.jpg`. The eye crop starts at (649, 125) and spans
190 × 258 on the registered sheet. The reverse crop is unchanged.
`--guide` alone uses the full-width rounded surface. `--guide --cage`
uses the earlier surface. Supply both private reference paths together
for a registered comparison. Neither sculpt uses a 2D silhouette score.

The rounded OBJ has 10,771 welded positions and 21,538 triangles. Keep
the order, `v x y z r g b` occlusion values, `vn` normals, `vt` chart,
`f v/vt/vn` indices and one-based `# edge` chart parents intact.
The first 3,087 chart entries come from the fitted GLB. The static study
has no animation weights. The shared GLB and normal game are unchanged.

### Earlier full-hand guide

Open [the original guide](korven_guide.obj) and [the earlier mesh](korven_left.obj)
at the same origin and scale. The 25 curves use wrist-local metres. Gold
shows the thumb joints, pad and nail. Green shows the two palm arches,
thenar, crease and heel. Blue marks the fingers and two joints per finger.
The labels follow the GLB chart. The near and far halves of a curve use
different line weights. The nail bed occludes the pad line in the drawing.

The historical distance check uses NumPy and compares only that earlier
mesh and guide. For the earlier reference board, use the cage switch.

```powershell
python -B authoring/ranged_weapons/guide_distance.py
py -3 -B authoring/ranged_weapons/check.py pairs --isolated-render --guide --cage --references $pistolPNG $riflePNG
```

In the comparison, both shots keep K20's transforms, optics and wrist.
The key light moves to the photographed side for each studio view.
Lighting stays fixed across the material passes. The two 408-pixel columns
of each pair share exactly the same framing. The eye crop on the 1536 by
1024 reference starts at (635, 115) and spans 276 by 330 pixels. The reverse
view starts at (950, 621) and spans 408 by 324. The native eye frame is
uncropped. Local receipts and the remaining differences are in the
[issue record](../../issues/ranged-hand-rig/README.md#korven-3d-guide).

The distance check measures each control point against nearby surface
triangles in millimetres. Separate digit regions prevent the next finger
from satisfying a finger target. Some construction strokes run inside
the volume or across the wrist. Their residuals are diagnostic. Do not
fit away a joint, thin the hand, or move a guide to force zero error.
Only the protected assembly checks the final prop, both hands and seams.

## Static KORVEN left-hand mesh review

The [earlier editable left hand](korven_left.obj) is a static surface in metres
in the left wrist frame. The `sculpt` review holds the K20 (`wrap`) grip
controls, camera, right hand and forearm fixed. It uses this surface for
both rifles. The K21 (`firm`) thumb-only experiment remains a separate
rejected comparison. These earlier profiles remain static.

Edit the OBJ with vertex order and triangulation preserved. The loader
maps its 2,926 welded vertices and 5,848 faces onto the existing 3,087
render vertices, restores the texture and nail splits and computes new
normals. The rigid-chain diagnostic covers the underlying K20 pose.
The final mesh is checked separately for orientation, skin strain,
seam continuity, intersections and finger pad distances.

### Historical outline comparisons

The following captures document earlier decisions. Use the 3D study
above for current sculpting. The older scores describe earlier surfaces.
The OBJ is specific to this static hand frame. It has no animation rig.

From TerraForest with the original two reference paths and available
report space, reproduce the isolated comparison with

```powershell
py -3 -B authoring/ranged_weapons/check.py pairs --isolated-render --contact-review --shaft-preview --outline-review sculpt --references $pistolPNG $riflePNG
```

Keep the previous `20261230T114914466757Z/korven-eye.jpg` under
`reports/ranged_weapons` for the before columns in `support-change.jpg`
and `thumb-review.jpg`. The current review is in `20261230T115458560232Z`.
The thumb sheet compares the reference, previous surface, new surface
and overlay at (700, 137), 128 × 128 in the rifle sheet. In `palm-review.jpg`
the first two columns show the supplied image and its traced boundary.
The next three show the textured render, the same surface with a matte
material on the left hand and the boundary over the textured render. The
top row is the 256 × 308 crop at (652, 135) in the original rifle image.
The lower row uses the opposite side at (974, 631), 384 × 324. Scores use
native mask pixels before enlargement or JPEG compression.

The earlier palm pass formed a curved fold between the thumb mound
and heel. The latest pass reshapes only the thumb. All 16 thumb section
centres and every vertex outside the thumb remain in their previous
positions. The nail plate moved toward the tip with its bed, preserving
the distances between all eight nail vertices. The original UVs remain.

Both rifle assemblies passed the static geometry checks. Thumb overlap
is 93.6%, palm and thumb overlap is 91.8% and the finger close-up is
94.5%. The thumb pad beside the handguard is still narrower than the
reference. The heel by the receiver and finger spacing also differ. The image
keeps its mismatch warning and the receipt has `reference_match=false`.
These scores measure outlines only. Inspect the unmarked surfaces for
the thumb-base contour and shading as well.

## Current hand editor

Open the [fitted hand workbench](../hand_rig/README.md#original-hand-workbench)
to inspect and edit the approved survivor GLB. The `joints` and `skeleton`
checks use that same reader. See the [five-angle and contact review](../../issues/ranged-hand-rig/README.md).
The earlier weapon-specific experiments below use superseded meshes, shaders
or indices. Keep them for reproduction only. Do not copy their vertex
offsets or saved poses into either fitted GLB layout.

## Fitted weapon review

See the [current review](../../issues/ranged-hand-rig/README.md#wrist-and-thumb-comparison)
before running another capture. The current review is static. Run these
protected commands from TerraForest using the two supplied PNGs.

```powershell
py -3 -B authoring/ranged_weapons/check.py grip_check --contact-review --shaft-preview --outline-review candidate
py -3 -B authoring/ranged_weapons/check.py pairs --contact-review --shaft-preview --outline-review candidate --isolated-render --references $pistolPNG $riflePNG
```

The first command checks static geometry on all three models. The second
also pairs the VORAN and KORVEN Holo renders with the 1672 by 941 pistol
and 1536 by 1024 rifle references. The reference stays on the left.
The render on the right uses the same fixed crop. Keep the references and
annotated comparisons private. The two additional sheets inspect both
sides of the complete assembly and the primary hand alone. Views without
a matching reference carry a warning.

Each command uses one of six approved static checks of its kind. Review
the pinned receipts before rerunning. The outline option loads the
registered static pose, elbow directions and camera calibration from
[the profiles](weapon_poses.gd). Cameras store eye and target in mm,
vertical field of view and signed local forward-axis roll in degrees.
Each log retains the active hand records and the rendered views also
report their camera parameters.

Use the same profile name immediately after `--outline-review` on both
commands. The default is `baseline`. These selectors share the same
reference masks and the same six-check allowance. The launcher checks
the inputs before admission, before engine start and at process exit.
Compare source hashes across receipts before reviewing any capture.

| Profile | Saved pose records | Purpose |
|---|---|---|
| `baseline` | `*_STATIC` | Archived F66 and K12 only. F66 is incompatible with the aa1b9940 hand. |
| `alternate` | `*_ALTERNATE` | F115 and K13 |
| `opposition` | `*_OPPOSITION` | F171 and K14, first static palm trial |
| `refined` | `*_REFINED` | F196 diagnostic and K17 rifle trial |
| `contact` | `*_CONTACT` | F230 pistol contact pose with reduced thumb roll and the K17 rifle from the preceding profile. |
| `rigid` | `*_RIGID` | F267 and K18 controls for the shared distal thumb hinge. |
| `candidate` | `*_CANDIDATE` | Separate proposed static fits using that same hinge. Requires complete records for both weapons. |

The earlier `--alternate` and `--alternate --opposition` spellings
remain available. Omitted camera, arm and wrist roll values inherit
the preceding profile. Experimental profiles supply explicit primary
and support `_PALM` vectors in degrees for opposition, axial pronation
and metacarpal cup. The [shared control](../survivor_controls/palm_opposition.gd)
loads only for those trials. The measured primary and fore-end thumb hinges come from the
selected bind. The helper receives fresh wrist-neutral arrays after
the current finger bends. The caller transports the joint markers, checks
them against their ring centres, accounts for both sides of the shaft
socket and applies the wrist arc last. Headless checks also byte-compare
the zero-angle result with the original input. Reject a changed input,
failed bind, failed pose or failed independent mesh check.

The rigid and candidate selectors require explicit arm, wrist, palm and zero thumb roll
controls on both hands. The fore-end also requires a saddle value. Both use
[measured axes](../survivor_controls/thumb_fit.gd) in the selected native
chart on each side. The elbow and camera settings of earlier profiles
stay unchanged. The [rigid hinge](../survivor_controls/rigid_thumb.gd)
only changes the thumb IP bend through ring 9, at the same section and
chord midpoint parameters as the workbench. Its hash is pinned on admission.
Only the selected trial loads the helper.

The rigid check compares the 15 thumb link lengths and all 97 vertices
from ring 9 to the tip with the approved source. Its limits are 0.001 mm
for length or position error and 0.00001 for normal vector error. The log
gives individual position errors on points 1815–1817, 1831–1833, 1848 and
1849. The first-person log records their front-facing and visible bits,
followed by those of face centres 3630–3633 and 3664–3665. A dash means
outside the crop or depth range. The left hand uses the corresponding
reversed index buffer. Depth tests include the prop and both complete
hands from the near plane. Point samples do not measure visible pixel area.

The refined, contact, rigid and candidate trials read [whole-pose strain](../survivor_controls/hand_strain.gd).
The receipt tracks geometry, strain warnings and reference overlap separately.
Inspect both the pre-wrist and displayed measurements against the actual
GLB bind for each hand. The shared helper compares its own incremental
change to an already posed hand, which can inherit earlier distortion.
An edge ratio outside 0.65–1.40 or area ratio below 0.50 is flagged in
the whole-pose diagnostic even when all other checks pass. Both rigid
selectors require all six rigid thumb results and clear strain. The original
GLB, fitted reader, shader, chart and wrist calculation remain unchanged.

The last row of the complete-hand sheet for these trials keeps the
K13 left inspection camera and adds a front oblique view. Nine ray
tests per thumb sample the dorsal nail region against the actual
weapon and hands. Count them as a visibility check. They neither
identify every nail pixel nor modify the mesh, texture or image.

The rigid trials report `INDEX` separately from the contact pass.
Use the actual centreline directions through rings 0, 6, 14 and 33 for
the middle and distal index bends. At rows 24, 29 and 33 compare the
nearest part, the positive-X receiver or frame surface, the guard and
the trigger separately. Positive centre height is measured above the
frame underside in the centre plane at that Z station. Positive X gap
places the section centre beyond the outside wall at its own height.
No wall intersection is printed as `none`. A trigger or grip contact
alone does not establish a resting index on the outside of the frame.

The [offline static solver](static_fit.py) uses an existing NumPy
installation. Run it in an interpreter with `-B` and import it from this
directory. It reads the installed hand by default. To compare a staged
GLB in memory use `with static_fit.staged_glb(path, expected_sha256):`
around all chart and pose calls. Supply the complete 64-digit hash.
The numerical model verifies the file and fitted packet before selecting
the staged chart, keeps its caches separate and restores the previous
selection on exit. This option never changes the engine's GLB path.
The [offline triangle checks](static_clearance.py) and projection estimates
assist pose fitting. The engine is authoritative for displayed geometry
and registered silhouette review.

The `GAP` lines are separate diagnostics. Primary index and thumb entries
follow the physical rings from base to tip. Each value is the shortest
distance in mm from a ring vertex to a visible weapon triangle. The
VORAN support lines measure the two joint rings against the primary hand.
These distances have no 24 mm search cap. The existing geometry guards
and raw silhouette warnings still apply. The inspection sheets add a
second view under every detail showing the partial first-person forearm
segments supplied by the GLB with their ends inside the frame.

Omit `--outline-review` for the older S44 and K11 assembly. Omit
`--shaft-preview` as well for the earlier WP11 Cup assembly. These older
configurations retain their original storage limits. The S44 trial uses
the original GLB's PowerGrip on the right and its
own Relaxed support pose on the left. The [static assembly](fitted_review.gd#L144)
reads a separate [profile pair](weapon_poses.gd#L15). It cannot select
that pair in motion. The earlier S37 support values remain beside S44.

[Silhouette comparison](silhouette.gd) traces connected skin regions in
these two references using colour and known seed pixels. The yellow line
follows the reference boundary, including the edge against the prop.
Cyan marks reference hand area missing from the render. Magenta marks
extra rendered skin. A separate depth-tested identifier pass isolates
visible hand and forearm geometry at the same camera and resolution.
Both frames undergo the same [alignment](review_pair.gd). The checker
compares every pixel at reference resolution before annotation, resizing
for review or JPEG encoding. Each `PAIR` warning includes counts and the
intersection over union (IoU). Even one differing pixel gives a warning.
A geometry pass cannot certify a match. Reference colour segmentation
can be imperfect in shadows, and coincident outlines can hide differences
between fingers. The VORAN projected intervals also show the extent of
each wrist separately, including occluded edges.

The launcher verifies both registered PNG hashes. The rifle trace checks
red and green channel differences to isolate the thumbnail and reject
olive metal in deep shade. The only filling is for enclosed holes of up
to 24 pixels in a 9 by 6 pixel box in the rifle reference. This leaves
the long slits between its fingers. A separate in-memory check exercises
an identical mask, one pixel missing or extra and an absent reference
or render. The receipt reports `reference_match` separately from
`result.passed`, which covers the static geometry and capture.

The `EDGE` lines record the most distant missed and extra mask pixels
independently for each camera. Each triple gives the full source image
coordinates and [distance in pixels](static_distances.gd) to the nearest
pixel of the other mask within the same camera. The two close-ups crop
the player views and therefore share their corresponding camera.
A third, weapon-only depth pass indicates how much of the target would
cover the prop, including the slide, sights or magazine. Exposed pixels
are target pixels over the prop where the actual visible skin is missing.
These rays can be covered by nearer skin where the hand can reach.
Neither the hardware diagnostics nor the distance calculations alter
the hand masks or the comparison.

The local [hand adapter](weapon_hand.gd) bends wrist sections along an arc
and rotates the thumb sections around the moving digit. Both collision
tests and rendering use the resulting mesh. The GLB and shared hand
workbench retain their original data. Keep the profile's first three
channels at zero. The arc already supplies the flexion, lateral deviation
and axial roll. The checker logs the signed result against the shared
limits and rejects a second wrist transform.

The thumb uses cumulative roll weights on the fitted 16-section chart.
Short, folded sections take less twist. Each static check compares edges
between neighbouring sections with their original lengths. It reports the
largest ratio and the greatest web extension in mm. The shared web limit applies
both before and after the wrist bend, including the magazine transition.
The rifle log also shows distances to the fore-end at six thumb sections,
from the base to the pad. These readings saturate at 24 mm.

This earlier comparison remains static. The cumulative
[one-time allowance](../../docs/DEVELOPMENT_RETENTION.md#fitted-weapon-reviews)
includes earlier tests and may preclude a rerun. The contact flag admits
only the two static commands above and identifies those receipts.

The primary-hand check casts a line through the centre of the grip at
seven heights on VORAN's BackPad and six on KORVEN's Grip. At each rear
intersection it measures the nearest point on the fitted palm or web.
Every reading must be within 8 mm. Upper and lower groups each need at
least one reading within 4 mm. The three curled fingers are also checked
independently at the middle and distal joints. Each section must come
within 12 and 6 mm respectively of the fixed grip parts. Trigger and
magazine proximity cannot satisfy this check. During handling the checker
verifies that the primary mesh and local hand and receiver transforms
stay fixed relative to the moving assembly.

[Handling](fitted_motion.gd) raises both hands with the prop, then follows
the supporting hand from its ready grip to the magazine and back. The
pistol uses a palm under the base. Both rifles use a separate five-digit
wrap. The primary hand stays fixed relative to the frame. The support
hand releases before rotating. The same magazine travels out and back.
This silent review does not drive the old shoot, spare swap or sound clips.
The camera orbits to expose the transfer. The single-hand rifle index
detail omits the far arm to exclude its cut end. First person, external
and moving views retain both hands.

At 24 Hz, each 132-frame loop visits 31 distinct hand and prop positions.
The checker reuses rigidly equivalent frames, including the reverse path,
and checks the moving magazine in local space. It validates joint limits,
digit shape, web and wrist contact, both hands against one another, and
hand edges against the visible weapon triangles in both directions. The
landing frame also measures the palm against the magazine and all five
digits on the rifles. At rest the fore-end test additionally samples the
PIP and DIP rings on all four supporting fingers. A tip near the prop can
still leave the rest of the finger too far from the surface. See the logs for sampled gaps and timings. No claim
is made about continuous collision detection or full-body arm placement.

### Temporary weapon adjustments

These are local study overrides for the shared hand owner to retire
when the unified survivor fit replaces them. Keep the rig and materials
in the shared GLB as the source.

- [The pose profiles](weapon_poses.gd#L5) use an explicit Cup rest table.
  The mount in [hand_frame](fitted_motion.gd#L55) places the wrist relative to
  the 60 mm forward and −13 mm depth palm landmark, then mirrors the left
  hand. The three profile wrist channels are zero.
- [The hand adapter](weapon_hand.gd#L22) reads the WP11 VORAN right and
  KORVEN left Cup thumb hinges at bind time with
  [the shared hinge reader](../survivor_controls/thumb_fit.gd#L9).
  It caches both axes and angles and does not apply the offline sculpt. Rest
  bend is about 22.602° at the MCP and 43.308° at the IP. KORVEN's
  fore-end targets are 3.202° and 7.358°. Magazine targets are 35.802°
  and 35.268°. This preserves signed differences from the old rest
  estimates at both ends. The pickup still blends its hinge axes toward
  the local X axis. The KORVEN right Cup and VORAN left Relaxed thumbs
  still use the workbench's default rotations. Their rest hinges have
  not been independently measured. The Cup finger table also remains
  a calibration rather than a measurement of every finger hinge.
- [The fore-end pivot](weapon_hand.gd#L55) shifts the
  metacarpal around a virtual centre at (±9, 32, −13) mm by −31° and
  fades the palm weights from 25 to 70 mm. It also fades out on release.
- [The twist weights](weapon_hand.gd#L13) distribute thumb roll around
  each section. [The study assembly](fitted_review.gd#L144) sets
  the two binds and applies 70° and 80° on WP11 VORAN, 104° on the KORVEN
  support thumb and zero on its right thumb. These are section rotations,
  separate from wrist roll. [The wrist arc](weapon_hand.gd#L184) spans
  +20 to −56 mm for the rolled Cup wrist and +28 to −76 mm otherwise.
  [The assembly](fitted_review.gd#L150) supplies the four arm targets
  and the −3° VORAN right wrist roll. The [pickup movement](fitted_motion.gd#L129)
  uses a common elbow path. The displayed angles must meet the independent
  hand limits and the [studio's combined limit](../survivor_controls/motion.gd#L69).
- The S44 closed chart uses the existing shaft angles and 0.235 rad
  socket alignment. Its right thumb has zero added roll. The arm target
  is (10, −10, 300) mm with −3° wrist roll. At bind, the study takes
  the lowest endpoint among all thumb-to-palm edges on that chart.
  Its +0.1401 mm height rounds down to the 0 mm arc start. This places
  the whole socket above the bend and moves the far end to −76 mm.
  The original mesh, chart, material and bend span stay unchanged.
  The shared hand owner should account for the low socket when binding
  the final wrist. No offline sculpt is applied here.
- [The displayed surface checks](fit_surface.gd) and the adapter's
  [thumb socket checks](weapon_hand.gd#L131) should survive the migration.
  They test grip clearances, first-ring attachment and movement, including
  the parts of a hand hidden from the player camera.

[Pose profiles](weapon_poses.gd) store each GLB bind, palm landmark in mm,
orientation and the four hand controls followed by five sets of four
digit controls in workbench order. Edit angles and placements there.
The [review](fitted_review.gd) reads the GLB with the shared reader and
applies the workbench constraints. The VORAN uses Relaxed on the left
and either Cup or PowerGrip on the right. Both KORVEN models use the same pair of independently
posed Cup hands. The optic changes the view, so both files are loaded,
measured and rendered separately. No hand vertices or texture data are
stored in the profiles.

[Surface checks](fit_surface.gd) test triangle edges in both directions
after applying the forearm bend. The log gives sampled minimum distances
in mm for palm, index, middle, ring, little finger and thumb. Side 0 is
left. A region over 4 mm from both its supports fails. The right hand
must meet this limit against the prop itself. This is a proximity check
for this pose only. It cannot certify skin pressure, exact minimum distance
between skew edges or motion between poses.

### Local cost evidence

The original headless three-model static fits
[one](../../reports/ranged_weapons/20261229T092732999328Z/run.json) and
[two](../../reports/ranged_weapons/20261229T092826878753Z/run.json)
used 6.891 and 6.859 seconds of process CPU with peak working sets of
622,706,688 and 623,071,232 bytes. The [revised headless run](../../reports/ranged_weapons/20261229T101307989157Z/run.json)
used 40.750 seconds of process CPU and 623,071,232 bytes. It also checked
396 frames with 60 support hand mesh builds and 9,459 motion triangle
tests. These workloads differ. The receipts cover the Godot child alone.
There is no GPU timing or allocation count. No gameplay, performance
or integration claim follows from these authoring checks.

## Archived static VORAN study

[Thumb side](../../reports/ranged_weapons/20261228T212319065656Z/thumb-side.jpg) ·
[Trigger side](../../reports/ranged_weapons/20261228T212319065656Z/trigger-side.jpg) ·
[Paired checks](../../reports/ranged_weapons/20261228T212319065656Z/grips.jpg) ·
[Rear view](../../reports/ranged_weapons/20261228T212319065656Z/eye.jpg) ·
[Measurements](../../reports/ranged_weapons/20261228T212319065656Z/console.log)

This earlier pose starts with the unbent
survivor, uses the shared wrist topology and skin, and reads only the
VORAN base scene with animation creation disabled. The new
[hand shapes](still_pose.gd) use independent palm sections, finger axes
and changes in thickness where the skin meets an adjacent finger.
The [photo references](NOTICE.md#voran-static-study) informed the palm
overlap and the diagonal row of support fingertips. No earlier motion
poses or frame sampling are used. The existing animated study below
remains separate. Wait for visual approval before any motion work.

From TerraForest run `py -3 -B authoring/ranged_weapons/check.py portrait --isolated-render`
for both sides and source comparisons (400 KiB planned). Use `block`
instead of `portrait` for inexpensive previews (152 KiB planned). The
existing study allowance and pinned receipt lifecycle apply. Preview
success only confirms capture. Portrait also checks the section lengths
and pad widths, inter-finger triangles, and vertices inside other parts.
These checks apply to one pose and cannot establish pressure or continuous
clearance. The paired sheet reads from the unbent source to the isolated
hands and then the hands with the prop. Each row shows the back, palm,
thumb, little finger edge and fingertips in left/right pairs.

## Earlier motion review

**Previous VORAN grip** · [Thumb side](../../reports/ranged_weapons/20261228T205454668673Z/thumb-side.jpg)
· [Trigger side](../../reports/ranged_weapons/20261228T205454668673Z/trigger-side.jpg)
· [Thumb web with the support hand hidden](../../reports/ranged_weapons/20261228T205454668673Z/web.jpg)
· [From below](../../reports/ranged_weapons/20261228T205454668673Z/underside.jpg)
· [Paired views](../../reports/ranged_weapons/20261228T205454668673Z/grips.jpg)
· [Eight poses](../../reports/ranged_weapons/20261228T205454668673Z/pistol.jpg).
The motion review uses this previous grip. The combined sheets and film
below show the earlier pistol grip.

Watch the earlier [11-second Godot render](../../reports/ranged_weapons/20261228T200029919652Z/Clyoan-study.mp4)
for the VORAN and the mounted KORVEN, including both hip and aimed shots.
Open [the local review](review.html) in a browser. The original
[24 poses](../../reports/ranged_weapons/20261228T200029919652Z/study.jpg) remain available for comparison.
**Shot**, **Burst** and **Reload** audition the cut cues with the matching
still. **Watch** plays the rendered sequence. Both rifle options use the
sighted film. Quarter speed mutes playback. Use the
[paired hand views](../../reports/ranged_weapons/20261228T200029919652Z/grips.jpg)
to inspect the fit without perspective. The [grip close-ups](../../reports/ranged_weapons/20261228T200029919652Z/closeups.jpg)
show both sides and magazine contact from the new inspection cameras.

## What plays

| Asset | Original animated model | TerraForest study |
| --- | --- | --- |
| VORAN R5 | Game, 5,996 triangles, 29 parts. Separate trigger, slide, magazine and exploded views. | Two-handed pistol posture, press, short slide cycle, upward recoil and recovery. The support hand leaves and follows the original magazine out and back. |
| KORVEN KSR-7 R6.6 | Lite, 7,196 triangles, 95 parts. Includes single and continuous fire, a two-magazine exchange and five demonstration clips. | Lower carry, supported fore-end, two four-shot bursts, gradual rise and recovery. The hand reaches for the incoming spare during the 2.6 s exchange. |
| KORVEN with sight | Lite, 7,894 triangles, 113 parts. | Same handling and reload with the camera aligned to the mounted reticle. This is a sight variant of the rifle. |

The GLBs contain rigid moving parts. Each comes without character skinning.
The rifle points along +X and the pistol along -Z. Apply the rifle correction
once on the model parent. Keep the model's internal transforms in source
space. Current study timings are editorial choices, independent of gameplay
cadence, capacity and damage.

[Motion](motion.gd) uses the current shared survivor hands, the existing fitted
power grip mesh and camera-relative wrist transforms. [Hand poses](index_pose.gd)
reshape the palm arch, thumb saddle and all ten digits. The right index
rests along the receiver and curls to contact and press. The left hand
opens, cups the pistol magazine or wraps the incoming rifle magazine,
then releases before it returns. Section lengths come from the unbent
hand. The solver builds a sequence of intermediate keys for each transition
and checks the resulting hand surfaces. The same source supplies both sides, with
the mirrored left guide. No shared hand bake, player input, shovel or
other lab file is changed.

For both rifles, the ready translation is 83 mm lower and 62 mm farther
forward than in the first study. The iron and mounted sight heights
stay independent. The original `ContinuousFire` clip has four discharges
in 0.8 s (300 RPM). The preview runs that clip twice as fast for a
600 RPM automatic burst at the Ranger's 100 ms interval. Clyoan's
fictional rifle has no gameplay specification in this study.

The 5.5 s sequence raises the weapon, fires at 0.50 s, aims, fires at 1.50 s
and begins reloading at 2.25 s. [Effects](effects.gd) uses a brief warm light,
a view-facing ignition, a forward jet and an ejected case. Two translucent
smoke layers expand into the shot line for up to 490 ms. The hot components
fade within 42 ms. Aiming reduces the ignition brightness. The rifle uses
a wider jet and a longer case. Four independent slots keep the ejected
cases and drifting gases from previous shots alive during a burst. [The generator](effects.py) builds the four
192 × 192 maps from seeded noise without input images. The upstream flash and cases
are hidden. The source animations remain in the GLBs. The proof uses
a scripted timeline. A rejected or cancelled gameplay request must never
start these effects.

[Soundtrack](soundtrack.py) cuts the five new [Sound takes](audio/field_prompts.json)
into the review. The Godot check uses dummy audio. Two pistol attacks
and two versions of the rifle burst use outdoor tails. The rifle
combines four separate attacks with a lower layer at 100 ms intervals.
Each weapon has its own release and insertion timing and sound.
The earlier three takes are excluded from playback. The cues await review.
Before gameplay, generate separate CC0 slide, bolt, empty, brass, surface
impact and distant sounds and variants. Add new CC0 impact materials
and surface-specific particles. Do not silently substitute existing gun
recordings or the model's demonstration effects. Preserve prompts, rights,
hashes and cut points for each addition.

## Reproduce from TerraForest

```powershell
py -3 -B authoring/lab_survivor/check_hands.py
py -3 -B authoring/ranged_weapons/effects.py --check
py -3 -B authoring/ranged_weapons/check.py rig
py -3 -B authoring/ranged_weapons/check.py probe
py -3 -B authoring/ranged_weapons/check.py voran --isolated-render
py -3 -B authoring/ranged_weapons/check.py fit --isolated-render
py -3 -B authoring/ranged_weapons/check.py final --isolated-render
```

[The custom check](check.py) uses the shared protected process and runtime slot.
No visible launch, real input, saved world, scratch build or export. Each
admitted run owns one timestamped directory under `reports/ranged_weapons`.
Verify `result.private_desktop` and `result.passed` in run.json. Preserve
the local .retain pins through review, including failures. After review
use receipt-owned retention and the normal two-ready-copy policy. Never
delete unrelated evidence for a new check.

The study allowance totals 52 MiB across all runs. The initial 12 MiB,
16 MiB for sound and pose work, 12 MiB for the grip revision and a
further 12 MiB for this shared rig include
all earlier receipts, rejected images, logs and video files. Existing concurrent usage is measured at
admission with zero new scratch, compiler-cache or world reservation.
The VORAN render reserves 1,152 KiB. For diagnostics, `measure` reserves
192 KiB and `angles --isolated-render` reserves 560 KiB. Only the full
check verifies motion and renders the paired hand sheet together.
Plans are 256 KiB for rig or probe, 700 KiB for the study sheet, 900 KiB for
the hand proof and 8,000 KiB for the film including MJPEG source and MP4.
A fit check reserves 1,320 KiB. A combined final run reserves 10,120 KiB.
Reuse the reviewed evidence when the remaining allowance cannot admit a run.
The global free-space floor still applies. FFmpeg and ffprobe are external
review tools. The sheet compares each weapon at ready, fire, aim, recovery,
reload, return and a side inspection of the isolated arms. The hand proof
uses the unbent pair, 05B, neutral grips, held poses, transfer and return.
Each pair runs left then right across back, palm, two edges and fingertips.
The first two rows show unbent and 05B hands. The next eight rows show
the pistol at 0.26 and 0.50 seconds with the model hidden then present,
followed by reach, magazine, release and return at 2.52, 3.49, 3.97 and
4.52 seconds. The final eight rows repeat those samples for the rifle.
The neutral hand material suppresses the skin shader and wrist roll.
The muzzle light stays off for hand inspection.

## First study and rejected comparisons

These are receipt IDs inside `reports/ranged_weapons`. All ten completed
launches reported a private desktop. No test read or wrote a player save.

* 20261228T181742494277Z and 20261228T181823533083Z exercised the unchanged
  source GLBs twice before posing. The 240 magazine samples per pass had
  matching position sums for each asset. The rifle variants also matched
  each other. These are source playback controls only.
* 20261228T182009221801Z showed a closed index missing the trigger and a
  weak rifle flash. 20261228T182126633344Z used the wrong crop and failed
  visual review despite a clean process exit. The corrected five views in
  20261228T182156797307Z and section measurements in 20261228T182240545676Z
  identified the original grip problem. The unbent ten-digit check passed.
* 20261228T182403866023Z showed the revised trigger finger in the eye and
  side views. The 330 pose samples took 19,173 / 26,007 / 30,470 µs elapsed
  for pistol / bare rifle / mounted rifle. Net static bytes were 744 / 0 / 0,
  net object changes 0 and the Godot static peak 219,296,690 bytes.
  These counters do not measure total allocations, CPU execution time or
  GPU time. The samples differ from the source controls. No performance
  conclusion follows. The arms end at the preview boundary in the side
  camera. The flare looked too graphic and was rejected.
* Two hand checks stopped before launch during concurrent scratch growth
  and then low free space. After the drive recovered, 20261228T183451470683Z
  showed the revised flash on the pistol and both rifle configurations.
  At 60 Hz each of the two shots lit three samples. The same 330 transforms
  took 22,447 / 32,010 / 31,192 µs elapsed with unchanged left-wrist sums.
  Current results are noisy. Do not infer the incremental GPU or CPU cost
  from the isolated diagnostic. Full gameplay comparisons remain open.
* [20261228T183518154924Z](../../reports/ranged_weapons/20261228T183518154924Z/grips.jpg)
  shows both hands from five directions. The right index now enters the
  guard. Its bend still looks angular. Reject the left support hand for
  gameplay. Fingers intersect the rifle fore-end and magazine. Check palm
  spacing and open the fingers during release before the next comparison.
* 20261228T183604901075Z produced 264 frames and 11 s of stereo audio.
  Reviewed sampled frames from both actions and listened to the encoded mix.
  The flash lights the arms and metal briefly, smoke lingers after recoil,
  and the optic stays legible. The sight can mask the flash when aiming.
  All four effect maps reproduce byte-for-byte. The local review's model,
  pose, slow playback and sound controls passed simulated DOM checks.
  Its appearance in a browser and player visual approval remain open.
  These earlier reports used 9,257,385 bytes. Keep the rejected material.

## Revised grips, bursts and sound

* Repeated the original 330-tick headless checks in 20261228T184210984049Z
  and 20261228T184217954660Z. Times in weapon order were 9,150 / 13,392 /
  13,256 and 7,744 / 14,215 / 11,539 microseconds elapsed. Both retained
  744 / 0 / 0 bytes with zero net object growth and a static peak of
  162,898,018 bytes. Both used the same six lit samples per model.
* The first revised captures 20261228T184800486688Z and 20261228T184821772711Z
  showed the gap at the left thumb and pistol palm. The later grip views
  20261228T185513044338Z and 20261228T190259722429Z informed the revised
  wrist, palm arch and guard clearance. Rejected probes include a basis
  expression error in 20261228T184353942674Z and a diagnostic type error
  in 20261228T190145845728Z that timed out. Both were corrected.
* [Contact probe](contact.gd) reconstructs the blended vertices and sleeve
  rotation and tests 2,126 points per hand against each visible part. It
  reports odd crossing counts in both directions plus ambiguous cases.
  The original metre-scale test missed thin bevels and reported inconsistent
  ray directions. The millimetre pass 20261228T190540995026Z found the right
  middle finger under the pistol guard and the little finger at its heel.
  Adjusted both arcs. This is a sampled hand-versus-prop check. It cannot
  prove continuous clearance, skin contact pressure, hand-to-hand clearance
  or a natural bend in every pose. The two rifles share the same grips.
* Probe 20261228T190704682971Z found no inside or ambiguous points
  for either hand at 25 sampled times per weapon, including both the
  approach and release. The 330 updates per configuration took 19,485 /
  19,027 / 29,189 microseconds elapsed. Net retained bytes were 744 / 0 /
  0 with no net object growth. Static peak was 163,315,880 bytes. The
  pistol lit six samples. Each rifle lit 24 samples across its eight shots.
* The first revised film 20261228T190805059923Z exposed a triangular shadow
  at the pistol thumb. Smoothed the skin normals near the knuckles and
  thumb web and softened the lighting. The updated film reserves 400 KiB
  less than the first pass. Probe 20261228T191113017510Z confirmed the
  same wrist sums, flash counts and 100 clear contact samples. Timings
  were 19,263 / 16,788 / 29,305 microseconds, static peak 163,326,682
  bytes with unchanged net object and retained byte counts.
* Film 20261228T191136443533Z, sheet 20261228T191029962275Z and hand proof 20261228T191220134046Z
  use the same poses. The film covers 264 frames at 24 Hz, 800 × 450
  pixels and 11 s of stereo audio. The view and cue controls were tested
  with a simulated DOM. Browser layout and subjective sound review
  remain open. The isolated side views end at the forearms. Check the
  angular thumb webs, knuckle spacing and contact throughout the transfer
  before using these hands on a full avatar.
* The proof changes the firing workload and hand transforms. Timings
  measure elapsed update loops and exclude pose construction. Net retained
  memory and object counts cannot establish allocation traffic. CPU
  execution time, GPU impact and downstream gameplay cost remain unverified.
  Keep the prototype outside play pending those comparisons
  and visual approval.

## Grip constraints and player review

The player rejected the earlier hands as too rounded and indistinct.
Passing the old inside-point test left the thumb opening pinched, the
knuckles over-smoothed, the trigger nail rolled and the support fingers
crossing the firing hand. The first hand review used only weapon geometry
as a collision target. Preserve those results for comparison.

[Detailed hand surfaces](../hand_rig/hand_detail.gd) retain the original wrist, two
texture coordinates, mesh connectivity and material inputs. They rebuild
the free cross sections with different profiles for joints, shafts, pads
and nail beds, reshape the metacarpal heads and blend the thumb opening.
The finger coordinate channel controls skin folds and cuticles. The cuff
uses the original palm rows to avoid bending a folded thumb a second time.
The shadowed key light is local to this isolated capture.

[Grip limits](../hand_rig/grip_limits.gd) builds two 28-step transitions for each hand.
The first-person player interpolates the nearest two keys. Each key rotates
the section in its parent's frame and advances the same link length as the
open hand. At each key and the midpoint to its neighbour the check measures
all five chains, projected pad widths, maximum local turn, bends across
the two joints and seam equality. Length and pad tolerances are 0.30 mm
against the survivor reference. The 78° local limit, 116° middle bend
and 100° distal bend are chosen authoring bounds for this topology.
They do not certify human anatomy. The index, middle, ring, little finger
and thumb retain their individual lengths and widths.

[Clearance](contact.gd) reconstructs the skinned hand positions. It checks
weapon intersections in both ray directions and checks each hand against
the opposite hand when their bounds meet. The final film requires clean
results for the 132 video frames in each sequence, 25 control times and a further
25 samples of trigger entry per grip. Both headless checks and the
fit mode preserve failed diagnostics. Read the CHECK GRIP lines as
well as the process exit code. This samples vertices against triangles
at discrete times. A pass cannot exclude all triangle crossings between
vertices, collisions within the same hand, brief contacts between samples
or a gap that looks wrong from the eye. Visual approval is independent.

### Comparison log

* Repeated the rejected study as-is in 20261228T191517464247Z and
  20261228T191747530058Z. The 330-update loops took 25,758 / 37,597 /
  44,121 and 43,415 / 53,026 / 37,819 microseconds elapsed respectively.
  The static peak was 163,326,682 bytes. Net retained bytes were 744 / 0 /
  0 with no net object growth.
* 20261228T192049683160Z showed a pinched pistol thumb and an inspection
  camera inside the wrist. The revised inspection 20261228T192300730336Z
  showed the two hands crossing during magazine pickup. The next iterations
  in 20261228T192441448903Z and 20261228T192623806077Z exposed the remaining
  problems in the returning support hand and the wrist deformation.
* Probe 20261228T192847336954Z caught a 3.60 mm pad error in the transitional
  pistol support pose. Solving in joint space cleared the initial checkpoints
  in 20261228T193001889544Z. 20261228T193108837335Z found the index crossing
  the guard during trigger entry and the left hand crossing the fore-end
  during release. The later probes kept those intermediate samples, added
  guard entry checks and measured all the video frames. Preserve these logs
  with the rejected poses.
* Headless probe 20261228T193711374183Z passed for both grips. Maximum
  errors over the four hands were 0.087 mm in length and 0.021 mm in pad
  width. Both models cleared the sampled weapon and opposing hand tests.
  The 330-update loops took 112,431 / 20,057 / 29,995 microseconds elapsed.
  Net retained bytes were 744 / 0 / 0 with no net object growth and peak
  static usage of 165,058,308 bytes. The pistol loop was slower than both
  earlier runs and peak memory rose. These noisy elapsed times include
  different poses and exclude mesh construction. The larger bank of blend
  targets also needs a GPU comparison. Actual CPU time, allocation traffic,
  skinning cost and gameplay impact remain unverified. Keep the study
  outside normal play.
* Two attempts stopped at storage admission during simultaneous scratch
  and report growth. No new output or budget was allocated on those attempts.
  The final render 20261228T193916903168Z includes the original and neutral pairs,
  separate camera views of the trigger finger, thumb, far fingers and
  magazine, plus the full player sequence with the previous sound mix.
  The first row of the close-ups still shows a sharp crease at the right
  thumb and a loose support hand on the pistol. The left little finger
  hangs low. In the second row, the fingertips barely meet the base plate
  of the single animated magazine. The test only checks for penetration.
  A grip can clear that test and still have too little surface contact.
  Check contact area and opposing pad normals against the intended grasp
  surfaces during the hold and release before any gameplay trial.
* Decoded the 264-frame film and checked samples from ready, flash,
  magazine handling and rifle burst. The 11 s stereo mix peaks at
  29,453 out of 32,768 on decode. All pinned runs together use 39,350,828
  bytes. Player review, third-person fit and performance approval remain open.

## Shared anatomical hands

The [reusable rig](../hand_rig/README.md) takes a wrist-local starting
pose, a set of surfaces and a mask of separately controlled digits.
The [weapon adapter](index_pose.gd) supplies the seat, curl hints and
trigger trajectory. [Motion](motion.gd) captures the actual triangles at
the ready and transfer poses. It fits the firing hand first, then includes
that hand and the trigger sweep when closing the supporting grip. The
thumb saddle is smoothed before the solve. The rifle releases the spare
by moving forward before it sweeps across, then returns from under the
fore-end. Both sight configurations use the same fitted hand meshes.

The rig test injects an overlapping index and middle finger. It also starts
from identical hand vertices with each target at full size and 88% size
about the socket. Run 20261228T195827600418Z detected the injected error.
Maximum changes in the fitted skin were 15.26 mm on VORAN and 33.11 mm
on KORVEN. The indexed finger remained fixed. Neither fitted size produced
crossings between free digits. This verifies response to changed geometry.
Only the full-size models were used for the animated clearance tests.

### Contact and motion

[The strict probe](../../reports/ranged_weapons/20261228T195929650269Z/console.log)
and [combined render](../../reports/ranged_weapons/20261228T200029919652Z/console.log)
test 113 poses per hand and grip. Opposing free finger triangles are
checked independently of the solver at every key, midpoint and additional
blend weight used in the sampled motion. The hand-to-object and hand-to-hand
checks cover 132 film frames, 25 control times, 25 trigger approach samples
and 62 additional transfer samples per weapon. Some times coincide.
No intersections were detected at those samples. Maximum length and
pad-width errors were 0.087 mm and 0.021 mm respectively. Film and probe
modes fail on invalid dimensions, crossings or insufficient proximity.
Fit mode captures diagnostic views even on a failed contact check.

The table counts digits whose finished skin comes within 2 mm of the
current surface. The trigger finger is excluded from the right hold.
The left hand includes the indexed right as a support surface. A value
of −1 in a contact log means no qualifying surface point within 16 mm.
On the pistol magazine the two outer fingers curl clear of the base.

| Measured pose | VORAN | KORVEN | Required |
| --- | --- | --- | --- |
| Right hold | 3 of 4 | 4 of 4 | 3 |
| Left brace | 4 of 5 | 5 of 5 | 4 |
| Left magazine | 3 of 5 | 5 of 5 | 3 |

In that earlier study the pistol little finger was 3.03 mm away in the hold
and the support thumb 2.71 mm away at ready. The thumb web looked angular and
the single-magazine pinch light. A close surface cannot establish pressure
or an anatomically correct grasp on every shape. See the [issue and
comparison](../../issues/ranged-hand-rig/README.md). No shared survivor
bake, tool animation or normal player path changed.

### Retained iterations

* 20261228T194609597278Z reproduced the thumb crossing the index during
  rifle magazine pickup in 8 of 113 left-hand poses. Surface measurements
  in 20261228T194716446500Z showed why the original clearance test could
  accept loose fingers. Its exploratory normal calculation warned on
  missing targets. The solver now skips non-finite target points.
* 20261228T194956873225Z exposed thumb penetration after web smoothing.
  The repeated errors exceeded that probe's 256 KiB estimate by
  18,751 bytes and remain charged to the approved family total. Limited repeated
  diagnostics, kept violation counts and moved smoothing before fitting.
* 20261228T195104398829Z cleared the pistol and both finger tests but
  showed the rifle hand clipping during release and return. The revised
  path in 20261228T195243774645Z cleared release. The additional samples
  caught the thumb still brushing the fore-end on return. A script error
  stopped 20261228T195416321939Z. The corrected final approach in
  20261228T195520924389Z passed both actions. A missing launcher import
  stopped 20261228T195727763085Z before engine launch. All receipts remain.

### Cost

* The two unchanged headless runs 20261228T194331484359Z and
  20261228T194430000404Z took 21,740 / 22,439 / 20,686 and
  12,279 / 19,003 / 20,382 microseconds for 330 updates per configuration.
  Static peak was 165,058,308 bytes. Net retained bytes were 744 / 0 / 0.
* The final probe took 14,632 / 19,448 / 27,800 microseconds with
  744 / −16,800 / 0 net bytes and 167,045,729 peak static bytes.
  All three runs had zero net object growth and 6 / 24 / 24 lit samples.
  The two one-time bakes measured 1,214,835 and 850,413 microseconds
  including 173,431 and 527,514 closest triangle evaluations. The entire
  probe including startup and validation consumed 26.27 CPU seconds and
  reached a sampled peak working set of 228,548,608 bytes.
* The changed wrist return shifts rifle position sums. The sighted loop
  was slower than both baseline runs and peak memory rose. Whole-process
  CPU includes checks. Matching per-system CPU, allocation traffic,
  GPU cost and gameplay qualification remain open. Keep the rig isolated
  in authoring. Prepare fitted poses offline before considering reuse
  in gameplay.

### VORAN grip revision

The [pistol pose](voran_hold.gd) raises the outer knuckles progressively,
rolls the fingertips onto the grip, and flattens the sides at the first
three rings where fingers press together. Pad dimensions stay fixed. The
web follows the mesh edges around the base of the thumb. Its highest point
sits below the tang, and the surface search limits how far the fairing can
move the palm toward the metal. The right index still operates separately.
The returning support hand now clears the firing fingers from the front.

* Baseline 20261228T204250274620Z had a 3.03 mm gap at the right little
  finger and 2.71 mm at the left thumb. The measurement pass
  20261228T204348628297Z showed that the little knuckle sat too low.
* 20261228T204517597963Z tightened the curl but crossed the finger bases
  and frame. 20261228T204625660369Z and 20261228T204704833842Z still
  had contact failures. The two thumb trials in 20261228T204823545410Z
  and 20261228T204905050421Z compared the opposing skin and swept
  obstacles. These are exploratory receipts. A successful diagnostic
  process alone cannot establish clearance.
* 20261228T204947540980Z reduced the little-finger gap to 0.69 mm.
  The larger views in 20261228T205122348543Z and 20261228T205250218436Z
  exposed a fold at its base. The first export stopped at a JPEG cap.
  The protected renderer now resizes the images and checks encoded size.
  20261228T205342474238Z realigned the first ring with the palm. The
  final run also rounded the adjoining knuckle and checks for excess roll.
* [Final measurements](../../reports/ranged_weapons/20261228T205454668673Z/console.log) put
  the little finger at 0.92 mm and support thumb at 0.86 mm. All nine
  gripping digits must come within 2 mm in the ready pose. Their largest
  measured gap was 1.11 mm. The [two-weapon check](../../reports/ranged_weapons/20261228T205650074605Z/console.log)
  found no crossings in 113 interpolated poses per hand and 244 action
  samples per weapon, including some coincident times. The
  [narrower grip check](../../reports/ranged_weapons/20261228T205627529116Z/console.log)
  also passed. Surface distance alone cannot measure pressure.
* The original two 330-update loops took 10,439 and 9,909 microseconds
  elapsed, the revised loops 9,402 and 12,105. Static peak rose from
  230,021,083 to 230,642,244 bytes. Both retained 744 / −4,976 bytes
  with no net object growth. The one-time fit took 1,090,487 and
  1,168,665 microseconds for 173,431 and 178,639 triangle evaluations.
  Total process CPU time was 4.20 s for the baseline previews and
  23.125 s for the full check and larger renders. Peak working sets
  were 780,423,168 and 799,850,496 bytes. The wrist path and downstream
  checks changed. GPU time and individual allocations remain unmeasured.
  Keep this in authoring pending visual and gameplay cost review.

## Return to the game

1. Finish finger and magazine contact, arm lengths, sight clearance and wrist
   angles in both views. The VORAN clip moves a single magazine. A true
   exchange needs a separately staged replacement. Confirm the rifle hand
   follows the spare without passing through the housing or old magazine.
   Verify third-person shoulders and elbows during movement, crouching and
   steep aim. Review both sides with the prop hidden and present. Restore
   the empty hands on cancel, unequip, view switch, swim and climb.
2. Keep the package independent of the survivor selection. Use stable
   `inventory.item` identities, one prepared visual profile per weapon and
   a separate sight variant. See [optional items](../../addons/tf_gameplay/item_provider.gd).
   A catalog entry alone cannot fire. [Combat](../../addons/player_runtime/combat_world.gd),
   [native ammunition](../../addons/player_runtime/native/combat_state.hpp)
   and [co-op](../../addons/addon_coop_gameplay/gameplay_domain.gd) still use
   built-in identities 7, 8 and 9. Preserve legacy snapshots and restore
   missing-addon state before introducing independent ammunition records.
3. Keep input, fire validation, projectile hits, reload completion and
   inventory changes with the host. Drive the visuals from confirmed events
   and the local or remote audio from the same event once. Respect Stillwood
   mute, effects volume and voice limits. Preserve universal G-drop, pickup,
   recollection and persistence, including addon removal and reinstall.
4. Verify saved selection on launch, Last World and a live switch back to
   Original. Compare deterministic equip, fire, interruption, reload and
   drop actions against the existing presentation twice before integration.
   Check equivalent work, CPU time, actual allocations, peaks, GPU passes,
   frame intervals and downstream gameplay. Review package size, packaging
   and offline credits before shipment. Until then keep this study outside
   normal play.
