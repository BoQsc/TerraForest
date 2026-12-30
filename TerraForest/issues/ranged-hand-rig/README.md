# Fingers intersect during magazine pickup

**Open for reload and trigger contact. First KORVEN animation approved.**
Updated 2026-12-30 for the VORAN grip guides and the KORVEN idle,
aim, burst and recovery sequence. The earlier rounded hands
were rejected. The subsequent grip could pass the weapon clearance test
while the left thumb went through the index finger during the KORVEN reload.

## Images

### VORAN grip guides

**Authoring targets awaiting review, 2026-12-30.** The
[saved F267 view](../../reports/voran_still/20261230T141946673700Z/VORAN-F267.jpg)
still has a low left thumb, a right thumbnail turned out of view and a
gap at the web below the slide. The [67 editable curves](../../authoring/ranged_weapons/README.md#voran-grip-guides)
cover both hands. The pose, camera profile, skin and gameplay are unchanged.

- [Reference, current grip and thumbnail detail](../../reports/voran_guides/20261230T143814564049Z/voran-guides.jpg)
  shows the raised support thumb in teal and the overlapping primary thumb in gold.
  The [two overlays](../../reports/voran_guides/20261230T143814564049Z/voran-match.jpg)
  show the same contours on the image and the existing hands.
- [Left](../../reports/voran_guides/20261230T143755454487Z/voran-left.jpg)
  and [right](../../reports/voran_guides/20261230T143755454487Z/voran-right.jpg)
  each compare five angles of 05B, Supply227, F267 alone, F267 mounted
  and the construction lines over the unmodified hand. Concealed fingers
  follow F267. Depth estimates need checking again on the posed mesh.

The comparison camera was registered using only the sights. Front,
rear left and rear right residuals were 0.23, 1.03 and 0.62 pixels at
1672 × 941. The distance from the detected outer skin edge to the
projected curve reached 1.47 px on the left across 370 rows and 1.35 px
on the right across 360 rows. The median distance to the dark line between
the hands was 0.41 px in a ±7 px search band. These numbers measure the
guide projection in this view. The image cannot establish 3D contact.

The first construction crossed the slide at the web and sank parts of
the nail outlines into the pads. The revised web clears the slide and each
nail sits on the near half of its distal pad. All three measured lengths
per thumb are preserved. No guide segment pierces the pistol. In Godot
the mounted wrist files agree with the paired set within 0.00003 mm.
The [first render](../../reports/voran_guides/20261230T143335891557Z/run.json)
failed on an inherited script name. After renaming it, the
[first comparison](../../reports/voran_guides/20261230T143518595508Z/run.json)
and [repeat](../../reports/voran_guides/20261230T143814564049Z/run.json)
produced identical JPEGs. Review images stay local to their receipts.

After review, use the curves to fit the thumb rolls, palm contact and
wrist widths. Check both five-angle boards, finger and weapon clearance,
trigger contact and cost on the resulting mesh before use in play.

### KORVEN motion

**Approved authoring checkpoint, 2026-12-30.** The maintainer approved
the [iron](../../authoring/ranged_weapons/KORVEN_K20_Iron.scn) and
[Holo](../../authoring/ranged_weapons/KORVEN_K20_Holo.scn) study for commit
and push. This approval covers the existing K20 grip and the first
action after the [narrower thumb-pad baseline](#korven-thumb-pad) in
`c6d5f364`. [The workbench](../../authoring/ranged_weapons/README.md#korven-motion)
contains the timing, reproduction commands and
[provenance](../../authoring/ranged_weapons/NOTICE.md#korven-rig-and-action).
The take covers idle, sight alignment, four automatic shots at frames
132, 138, 144 and 150, recovery and a return to the bind pose at 300.
The films have 300 frames at 60 fps. Their first decoded burst transient
is at 2.19925 s, with the first flash at 2.20000 s.

| Local evidence | Review |
| --- | --- |
| [Iron sights](../../reports/korven_motion/20261230T135731759018Z/korven-film.mp4) · [Godot scene](../../reports/korven_motion/20261230T135632561146Z/KORVEN_K20.scn) | [Eight frames](../../reports/korven_motion/20261230T140252984915Z/sequence.jpg) and [full eye](../../reports/korven_motion/20261230T140252984915Z/reopened.jpg) after reopening. |
| [Holo](../../reports/korven_motion/20261230T135023300840Z/korven_holo-film.mp4) · [Godot scene](../../reports/korven_motion/20261230T135229576012Z/KORVEN_K20.scn) | [Eight frames](../../reports/korven_motion/20261230T140238269668Z/sequence.jpg) and [full eye](../../reports/korven_motion/20261230T140238269668Z/reopened.jpg) after reopening. |
| [Support close-up](../../reports/korven_motion/20261230T140554933067Z/korven_holo-detail.mp4) | The side camera follows the fore-end. Check thumb, heel and wrist relative to the handguard throughout the action. |
| [Support](../../reports/korven_motion/20261230T140238269668Z/support.jpg) · [Primary](../../reports/korven_motion/20261230T140238269668Z/primary.jpg) | Back, palm, thumb edge, little edge and fingertips. Compare the 05B and fitted sources with idle, firing, rifle mounted and return. |

**Grip and contact.** Each hand uses an 18-bone Skeleton3D with a Skin.
The meshes keep 11,070 left vertices and 3,087 right vertices. The
[unrigged bind sample](../../reports/korven_motion/20261230T133920296090Z/run.json)
and [motion sample](../../reports/korven_motion/20261230T135301267073Z/run.json)
have identical `hands.bin` bytes. The wrist transforms remain fixed to
the rifle. Forearms articulate, the free surface of the left thumb pad
compresses up to 0.32 mm and three right index joints curl. Joint
deformation restores the rest surface within 0.00001 mm.

[The independent check](../../authoring/ranged_weapons/verify_korven.py)
reconstructs the uploaded weights and bone matrices at all 301 samples.
It found no new triangle crossings within or between hands, or against
the rifle, moving bolt or trigger. The maximum measured change in digit
arc length was 0.017 mm left and 0.077 mm right. This is a sampled check.
It does not prove continuous clearance or finger contact.

**Still open.** The right index chain is 77.2 mm. Its first joint is
87.7 mm from the nearest trigger surface at rest and 84.4 mm away when
the trigger is pulled. The fingertip samples
are 35.0 mm away in idle and 20.9 mm away when firing. See the [early
trigger-side view](../../reports/korven_motion/20261230T134547805912Z/index-132.jpg).
The trigger moves independently. A closer right-hand fit needs a separate
pose change and another clearance review. Preserve the existing grip as
requested. The take leaves the shared survivor, reload and gameplay alone.

**Playback checks.** The final [iron](../../reports/korven_motion/20261230T140735586591Z/console.log)
and [Holo](../../reports/korven_motion/20261230T140834161641Z/console.log)
timing checks counted four discharges and four bolt cycles in 301 samples.
Both scenes bundle their dependencies. The saved
[Holo](../../reports/korven_motion/20261230T135229576012Z/run.json)
and [iron](../../reports/korven_motion/20261230T135632561146Z/run.json)
scenes preserve the 77 tracks and 2,833 keys, with one embedded stereo
burst. Comparing 300 frames and 13 non-sequential seeks gave a maximum
position difference below 0.00015 mm. The independent camera checks
measured less than 0.0001 pixel of aim offset at frame 120. The initial
bake checks warned about setting autoplay on a live node and reported
34 objects still live at exit after repeated seeks.
The [in-memory recheck](../../reports/korven_motion/20261230T140348792430Z/console.log)
sets autoplay before mounting and mutes only the inspection copy.
The [saved Holo](../../reports/korven_motion/20261230T140933588994Z/console.log)
and [saved iron](../../reports/korven_motion/20261230T141036401011Z/console.log)
also autoplayed through a complete loop in fresh processes without
warnings or manual seeks. Both activated the camera, moved the index,
showed the flash and four cases, and reached −10.26 dB on the dummy
audio bus. The first sample after wrap was within 0.00042 mm of rest.
The [iron](../../reports/korven_motion/20261230T141338353824Z/run.json)
and [Holo](../../reports/korven_motion/20261230T141418141045Z/run.json)
playback checks also passed from the approved authoring files with no
local bake receipt or fitted character as input.

**Rejected passes.** The [first script](../../reports/korven_motion/20261230T134451979934Z/console.log)
collided with the engine easing function. The [first sight hold](../../reports/korven_motion/20261230T134547805912Z/console.log)
still drifted before the brace ramp was corrected. A [backward seek](../../reports/korven_motion/20261230T135151268564Z/console.log)
could leave the flash on. Visibility now samples the current time.
The [wide side view](../../reports/korven_motion/20261230T135940825695Z/korven_holo-detail.mp4)
exposes the cut ends of the first-person arms and is for diagnosis only.

#### Measured cost

Each isolated Holo run warms 24 samples then takes the same 300 frames
using the same camera, bolt, effects and shot schedule. The controls
keep both hands rigid. The two rigged runs change wrist, pad and index
geometry. These figures measure procedural pose updates and rendering,
not an in-game budget or the standalone player's load cost.

| Receipt | Pose CPU total µs | Render CPU median / p95 ms | GPU median / p95 ms | Process CPU s | Sampled peak working set B |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Rigid A](../../reports/korven_motion/20261230T135312462007Z/run.json) | 27,882 | 0.372 / 0.507 | 3.720 / 4.320 | 6.500 | 1,150,124,032 |
| [Rigid B](../../reports/korven_motion/20261230T135330522628Z/run.json) | 27,749 | 0.371 / 0.482 | 3.699 / 5.419 | 7.625 | 1,151,197,184 |
| [Rig A](../../reports/korven_motion/20261230T135433228529Z/run.json) | 34,438 | 0.380 / 0.499 | 3.692 / 4.489 | 7.453 | 1,150,730,240 |
| [Rig B](../../reports/korven_motion/20261230T140449659899Z/run.json) | 33,032 | 0.377 / 0.457 | 3.692 / 4.283 | 7.406 | 1,151,234,048 |

All four runs drew 28,077 calls and 10,026,530 primitives. The rig writes
six bones per frame, 1,944 updates with warmup, with zero mesh rebuilds.
Bind took 141–147 ms for support and 9.8–10.2 ms for primary. The two
binds retained 9,944,842 and 2,794,338 bytes in the authoring process.
During the measured action, the static memory delta rose from 3,991,915
to 4,038,166–4,038,230 bytes, with net object count changes of +5 and +3
respectively. The engine reported peaks of 650,380,414 and 650,380,310
bytes. Render buffers rose from 29,097,848 to 30,384,104 bytes.
Transient allocation counts remain unmeasured.

Pose CPU increased about 17–22 µs per frame. GPU results are within
control noise. Keep this approved authoring checkpoint isolated. Before player use,
measure the saved scene in the intended first-person rig, including
allocation counts, equivalent visible outputs, full-body costs and
contacts in motion. The prior reload defect remains open.

### KORVEN thumb pad

**Open for visual review, 2026-12-30.** The previous sculpt left a shelf
under the thumb and a hollow above the heel. The [rounded surface](../../authoring/ranged_weapons/korven_palm.obj)
joins the pad to the heel in 3D. A separate [set of six curves](../../authoring/ranged_weapons/korven_thenar.obj)
narrows just the area marked by the maintainer. The three cross-sections
and three lengthwise curves stay in the left wrist frame. Both static
variants retain the K20 pose, right hand, forearm, rifle and cameras.
See the [review commands](../../authoring/ranged_weapons/README.md#korven-support-hand-in-3d)
and [provenance](../../authoring/ranged_weapons/NOTICE.md#korven-left-hand-mesh).

| Private local evidence | What to compare |
| --- | --- |
| [Both sides with guides](../../reports/ranged_weapons/20261230T131209073756Z/korven-guide.jpg) | Full width, target on the current grip, narrower preview and untextured preview. Thumb above, fingers below. |
| [Full eye frame](../../reports/ranged_weapons/20261230T131209073756Z/korven-eye.jpg) | KORVEN Holo at 1920 × 1080 with the narrower pad. [Receipt](../../reports/ranged_weapons/20261230T131209073756Z/run.json) and [both rifles](../../reports/ranged_weapons/20261230T131209073756Z/console.log). |
| [Rebuild against reference](../../reports/ranged_weapons/20261230T130625912816Z/korven-guide.jpg) | Registered views of the old surface and rounded palm before narrowing. Lower heel softened since the [marked view](../../reports/ranged_weapons/20261230T130239722644Z/korven-eye.jpg). |
| [First round pad](../../reports/ranged_weapons/20261230T124536216843Z/korven-guide.jpg) | Too spherical. Further trials left a [dark crossing crease](../../reports/ranged_weapons/20261230T125208526770Z/korven-guide.jpg) and [grid noise](../../reports/ranged_weapons/20261230T125745750646Z/korven-guide.jpg). All three were rejected. |
| [First load failure](../../reports/ranged_weapons/20261230T124239796997Z/console.log) and [second](../../reports/ranged_weapons/20261230T124353639385Z/console.log) | The loader needed to preserve ten unindexed chart entries and handle the edge comment. |

The sight and receiver register the 383 × 326 crop to the fixed eye
view. The marked extent on the 1536 × 1024 sheet is approximately
(665, 205) to (818, 345). The [offline check](../../authoring/ranged_weapons/check_thenar.py)
projects the changed points before and after the edit to verify containment.
It measures triangle sections in millimetres in the pad frame. The section
widths change from 30.234 to 28.389 at the neck, 37.859 to 35.425 in the
middle and 42.300 to 39.550 at the heel. The [preview](../../authoring/ranged_weapons/thenar_width.gd)
moves 1,460 welded points (1,480 chart entries) by at most 1.6965 mm
across the pad. Length and depth stay fixed. All 258 curve samples fall
within 0.272 mm of the target. The photograph provides no depth data.

The rounded and narrow hands were closed with no self-crossings or rifle
crossings. Review included back, palm, both edges and fingertips in wrist
space, bare and fitted. Both assembled rifles passed on the private
desktop with zero hand-to-hand crossings. The palm clearance is 1.10 mm.
The nearest thumb surface and nearest thumb section are 0.24 and 0.33 mm
from the rifle. The index, middle, ring and little pad distances remain
0.58, 0.50, 0.50 and 0.69 mm. The eye sees all eight thumbnail samples
and six face centres. The mirrored GLB source check passed.

**Authoring costs.** Each camera sampled 15 frames after seven warmups.
The table gives median CPU / GPU milliseconds on the Holo, process CPU
seconds and sampled peak working set in bytes. Paired rows show control
then candidate under the same conditions. The first two controls preceded
exclusive guide runs. Compare candidate timings within a pair.

| Check and raw log | Eye | Finger side | Process CPU | Peak working set |
| --- | --- | --- | ---: | ---: |
| [Unchanged K20 A](../../reports/ranged_weapons/20261230T124100323081Z/console.log) | 0.395 / 2.442 | 0.258 / 4.579 | 8.219 | 1,144,852,480 |
| [Unchanged K20 B](../../reports/ranged_weapons/20261230T124120187377Z/console.log) | 0.316 / 2.443 | 0.299 / 4.352 | 7.969 | 1,145,831,424 |
| [K20 to rounded](../../reports/ranged_weapons/20261230T130625912816Z/console.log) | 0.293 / 0.962 → 0.294 / 1.091 | 0.299 / 1.537 → 0.266 / 1.797 | 8.250 | 1,148,747,776 |
| [Rounded to narrow](../../reports/ranged_weapons/20261230T131209073756Z/console.log) | 0.407 / 1.090 → 0.398 / 1.091 | 0.330 / 1.827 → 0.385 / 1.865 | 10.000 | 1,149,202,432 |

Refinement increases chart entries from 3,087 to 11,070 and triangles
from 5,848 to 21,538. The eye still takes 102 draws, with 18,422 to
34,112 primitives. The reverse view takes 48 draws, with 8,894 to 24,584
primitives. Both widths have the same counts. Collision candidates per
rifle went from 37,139 to 56,714 then 55,719, with 2,522, 3,178 and
3,178 narrow tests respectively. The two paired runs recorded buffer
usage of 29,253,896 and 29,711,636 bytes with both surfaces loaded.
Godot peaks were 649,984,352 and 649,986,464 bytes. Installing the rounded
surface took 209–412 ms per model, with up to 3,574,909 working bytes.
The logs record retained bytes, build and check times. Transient allocation
counts remain unknown. The added geometry costs more to draw and timing
evidence for the width change is mixed. The maintainer requested a snapshot
and push of this isolated study. Keep the preview out of gameplay.

**Still open.** The reverse fingernail angles and lower thumb creases
differ from the reference. The static study has no animation weights.
Only the separate K20 take above proceeds to motion. A paired GLB,
trigger contact, pickup, full-body checks and cost qualification remain.
No shared survivor, game or other weapon was changed by this study.

### KORVEN 3D guide

**Superseded by the rounded palm.** On 2026-12-30 the left support hand was
resculpted in wrist space with the K20 controls, fixed cameras and
right hand preserved. The editable [mesh](../../authoring/ranged_weapons/korven_left.obj)
and [construction curves](../../authoring/ranged_weapons/korven_guide.obj)
belong to the isolated [authoring study](../../authoring/ranged_weapons/README.md#korven-support-hand-in-3d).
See the [source record](../../authoring/ranged_weapons/NOTICE.md#korven-left-hand-mesh).
The two-view sheets include a private reference. Keep them within their
receipt-owned reports. No reference texture was applied to the hand.

| Local evidence | What it shows |
| --- | --- |
| [Handoff guide](../../reports/ranged_weapons/20261230T120355033209Z/korven-guide.jpg) | Initial wrist-space sketch. The pad line crossed the nail and the finger names were reversed relative to the GLB chart. |
| [Starting surface](../../reports/ranged_weapons/20261230T121305859558Z/korven-guide.jpg) | Original sculpt with corrected guide labels and the registered crops. |
| [First revision](../../reports/ranged_weapons/20261230T121412409136Z/korven-guide.jpg) | The thumb corner was still sharp. A wider finger gap remained. |
| [Lighting review](../../reports/ranged_weapons/20261230T121711347931Z/korven-guide.jpg) | Reverse key light revealed the finger pads and an angular heel shadow. |
| [Spacing revision](../../reports/ranged_weapons/20261230T122033877085Z/korven-guide.jpg) | The gap between the tall fingers closed. Index and little pads still sat 2.88 and 2.20 mm from the handguard. |
| [Cage comparison](../../reports/ranged_weapons/20261230T122453965712Z/korven-guide.jpg) | Supplied image, textured left hand, neutral material and guide. First person above, opposite side below. Studio lighting changed between revisions. |
| [Cage full eye frame](../../reports/ranged_weapons/20261230T122453965712Z/korven-eye.jpg) | Uncropped 1920 × 1080 KORVEN Holo. See [check receipt](../../reports/ranged_weapons/20261230T122453965712Z/run.json) and [both assemblies](../../reports/ranged_weapons/20261230T122453965712Z/console.log). |

The final OBJ SHA-256 is `f6be462335dc5a854d90694c3dc7b19bd5522d64306ad12c72e0c7c0ee220b78`.
The 25 guide curves have 631 original sample points. Mean point-to-surface
distance to the thumb joint went from 2.27 to 0.79 mm. The palm arch went
from 3.93 to 1.84 mm. Both readings use the same fixed 3D points.
These are distances to a sketch, not a reconstruction of photographed depth.
The [diagnostic](../../authoring/ranged_weapons/guide_distance.py) reports
each stroke separately. The heel still averages 5.27 mm with an internal
point 20.57 mm from the surface. Keep that discrepancy visible.

Both rifles passed on the private desktop. The nearest pad samples for
index, middle, ring and little changed from 2.54, 0.60, 0.51 and 2.23 mm
to 0.58, 0.50, 0.50 and 0.69 mm. The thumb reached 0.44 mm. All eight
thumbnail samples and six nail face centres were visible from the eye.
Neither hand crossed the rifle or the other hand. The surface has
2,926 welded vertices and 5,848 triangles, with 161 seam copies restored.
The GLB source mirror check passed. Five-angle inspection of the fitted
hands in wrist space included back, palm, both edges and fingertips with
and without the prop. The offline triangle check rejected several attempts
for crossings at the web, handguard and neighbouring digits before the
final pass. The first attempt to admit the spacing review stopped on a
concurrent scratch change. A later admission succeeded at the same limits.

**At that stage.** The thenar and heel meet more abruptly than in the reference.
The thumbnail and two fingertips face differently, the reverse side needs
more distinct joint folds, and slight speckling remains in the thumb shadow.
Review both crops and the neutral surface before accepting the static shape.
The pose controls passed their rigid-chain test before the separate sculpt.
The OBJ has no animation weights. Preserve the reference GLB. The new
take binds the mesh separately in memory. A paired GLB implementation,
moving contact, costs and the earlier pickup and integration checks remain.

#### Isolated authoring cost

The two unchanged guide runs
[A](../../reports/ranged_weapons/20261230T120827650681Z/run.json) and
[B](../../reports/ranged_weapons/20261230T120840600810Z/run.json)
used 6.61 and 6.47 process CPU seconds. Summed assembly and checks took
3.221 and 3.024 seconds. The [starting four-column review](../../reports/ranged_weapons/20261230T121305859558Z/run.json)
used 7.75 process CPU seconds and 3.443 seconds through both checks.
The final four-column review used 7.25 process CPU seconds and 3.415
seconds through both checks. Prop triangles stayed at 6,750 and 7,448.
Closer contact increased candidate comparisons per rifle from 35,233 to
37,139 and narrow tests from 2,348 to 2,522. Retained engine bytes remained
6,443,474 and 9,477,222. Peak engine memory on the four-column runs was
647,510,320 and 648,287,392 bytes. Peak working sets were 1,145,942,016
and 1,145,696,256 bytes. Isolated capture lighting and output differ
from the original two runs. No GPU or per-allocation gameplay qualification
was attempted. Keep this study out of normal play.

### Wrist and thumb comparison

#### Rigid thumb controls and the staged hand

**No visual approval.** The `rigid` control preserves F267 on VORAN
and K18 on KORVEN. The two rifles share the same trial. F267 uses
Supply227 on each side. K18 uses Round support and Corner primary.
The [pose records](../../authoring/ranged_weapons/weapon_poses.gd)
set both thumb rolls to zero. Each hand uses its own measured hinge
axes, with the original wrist and palm controls. F289 is an unapproved
intermediate fit. Keep F66 as an archived comparison only. The shared
owner's direct check on `aa1b9940…` found 82 new crossings on F66,
including right vertex 639. Do not select F66 as a current grip.

The staged GLB `aa1b99408b9987e8efe1ff7dc8c86a004b2f7bb024ad51be5ec76d4cbba87b2f`
has hand prefix `4f8097f294c990475b85b631f982bebd2a44920e5f703c5faeefd75df67f0c09`.
It retains the 3,087-point open chart, triangle indices, per-pose
colours and skin and palm texture bytes of `b3006ed3…`. The source UV
coordinates changed. In UV2, 131 U signs and eight V signs changed.
Negative V now identifies the same eight thumb landmarks previously
chosen on the painted nail, IDs 1815–1817, 1831–1833, 1848 and 1849.
They span source faces 3630–3633, 3664 and 3665. The left reader
reverses the entire index buffer. Preserve the supplied UV channels
on each side and validate against the specific GLB used for a review.

The [offline projection](../../authoring/ranged_weapons/static_fit.py)
reproduced the independent K18 support surface in
[the shared verification](../../reports/survivor_hand_release/20261230T075307480698Z/support.bin)
on the preceding GLB. Over all 3,087 world positions the maximum
distance was 0.0000674 mm and RMS 0.0000189 mm. This comparison
includes the wrist and the seam copies. Wrist height must remain
available when constructing radial vectors. An earlier numerical
draft overwrote the height while clearing the radial Y component,
leading to a false 1.577 edge ratio on F267. The corrected value
for 600–1675 is 1.330. The F230 edge 411–451 measured 17.366019 mm
against 17.36601 mm in the engine.

Independent static estimates on the staged GLB found no new self,
hand-to-hand or model crossings on F267 or either K18 rifle. The
front and back references still require visual review. These estimates
do not replace an installed-source receipt.

| Control hand | Combined wrist load | Displayed edge range | Minimum area ratio |
|---|---:|---:|---:|
| F267 support | 0.644 | 0.6642–1.3855 | 0.5775 |
| F267 primary | 0.860 | 0.6687–1.3813 | 0.6119 |
| K18 support | 0.970 | 0.6517–1.3835 | 0.5474 |
| K18 primary | 0.961 | 0.6519–1.3961 | 0.5696 |

#### F230 and K17 on the revised survivor

The [contact profile](../../authoring/ranged_weapons/weapon_poses.gd)
used the survivor `b3006ed3…` through the fitted reader.
VORAN uses Corner on the left and ThinEdge on the right. KORVEN and
its Holo variant use Round on the left and Corner on the right. The
fore-end saddle magnitude fell from 31° to 11.7411°. The left thumb
roll went from 104° to 14.0652°. Both changes are local to the new
static trials. The open chart, wrist arc, original link lengths, skin
and painted nails stay with each supplied hand.

The [first complete strain check](../../reports/ranged_weapons/20261229T151648631512Z/console.log)
verified all six zero-angle identities and all nine crossing checks.
The [first inspection attempt](../../reports/ranged_weapons/20261229T151818771009Z/run.json)
retained the same geometry readings but produced no images. The larger
inspection sheet did not finish inside the old capture path. The current
writer saves the registered views first and logs the actual JPEG sizes.
Re-encoding in memory at the previous final quality confirmed 111,160
bytes against the earlier 97,280-byte sheet limit.

The [matching static checks](../../reports/ranged_weapons/20261229T152211985968Z/console.log)
and [paired views](../../reports/ranged_weapons/20261229T153411288542Z/run.json)
share all 58 input hashes. Geometry and strain passed. Every registered
view retained the mismatch warning. Inspect the
[complete grips and forearms](../../reports/ranged_weapons/20261229T153411288542Z/both-hands.jpg)
including the fixed K13 camera and the oblique wrist view. The
[primary-only views](../../reports/ranged_weapons/20261229T153411288542Z/primary-only.jpg)
separate contact with the grip from contact between hands. The supplied
references and comparisons are private to this review.

| Private comparison | Overlap | Missing | Excess | Largest missing / excess distance |
|---|---:|---:|---:|---:|
| [VORAN](../../reports/ranged_weapons/20261229T153411288542Z/voran-pair.jpg) and [wrist](../../reports/ranged_weapons/20261229T153411288542Z/wrist-pair.jpg) | 88.798% | 10,253 | 2,793 | 49.74 / 23.00 px |
| [KORVEN Holo](../../reports/ranged_weapons/20261229T153411288542Z/korven-pair.jpg) player view | 82.310% | 10,895 | 3,751 | 50.21 / 15.62 px |
| KORVEN primary | 76.574% | 23,734 | 6,426 | 105.12 / 43.10 px |
| KORVEN support | 80.889% | 11,177 | 8,557 | 27.80 / 32.45 px |

The [thumb crop](../../reports/ranged_weapons/20261229T153411288542Z/thumb-pair.jpg)
measured 82.982% with 9,994 missing and 3,751 excess pixels. Overall
KORVEN measured 79.498% with 45,806 missing and 18,734 excess. The
[log](../../reports/ranged_weapons/20261229T153411288542Z/console.log)
records five of nine left dorsal thumb landmarks visible in first
person and all nine from both additional left-side inspections.
The [fixed-frame bound](#fixed-k17-reach-test) explains why the index
alone cannot resolve the largest gap without a new hand placement.

| Hand | Wrist load | Edge ratio | Area ratio | Net thumb turn / peak step |
|---|---:|---:|---:|---:|
| VORAN support | 0.474 | 0.6658–1.3808 | 0.6276–1.7602 | 0.92° / 1.08° |
| VORAN primary | 0.916 | 0.7048–1.3813 | 0.6741–1.5334 | 13.67° / 2.95° |
| KORVEN support | 0.981 | 0.6542–1.3950 | 0.5208–1.8553 | −0.48° / 3.09° |
| KORVEN primary | 0.961 | 0.6636–1.3839 | 0.5572–1.4170 | 5.45° / 2.26° |

These are displayed ratios against the actual GLB input for that pose.
Both pre-wrist and displayed shapes cleared the strain review limits.
Backstrap-to-palm distances range from 3.31 to 6.92 mm on VORAN and
3.43 to 7.37 mm on KORVEN. The distal index reaches 2.47 mm at
VORAN section 25 and 4.81 mm at KORVEN section 23. Terminal distances
are 8.15 and 15.79 mm. These checks do not establish visual approval.

For F230, discard the unbounded right-arm `projected_x_px` log line.
The forearm extends 18.6 mm behind the first-person camera. Projecting
both ends before clipping a crossing edge produces false coordinates.
An independent triangle-edge projection clipped in camera space at
the 55 mm near plane gives the following unoccluded bounds. The normal
render and raw hand mask already clip with the same camera.

| Reference row | Left extent | Right extent |
|---:|---:|---:|
| 725 | 969–1202 | 1039–1264 |
| 800 | 939–1223 | 1052–1269 |
| 875 | 931–1196 | 1053–1345 |
| 930 | 916–1125 | 1057–1442 |

The projected nail-region centres on VORAN are about (1023,635) and
(1043,640). Both sit behind the visible primary hand. At row 600
the reference has 102 skin pixels and the posed silhouette has none.
The thumb position and the KORVEN primary index remain unresolved.

#### Whole-hand strain and wrist inspection

The [F171 and K14 geometry trial](../../reports/ranged_weapons/20261229T143226148621Z/console.log)
used the original `5c1c2ca0` GLB. The [receipt](../../reports/ranged_weapons/20261229T143226148621Z/run.json)
records all 57 inputs. It passed the static checks and verified
zero-control identity on both sides of all three assemblies. The
shared palm step alone reached edge ratio 1.391 on the left VORAN
hand and minimum area ratio 0.513 on the right. These measurements
start at the already posed hand. The right index tips still stood
14.58 mm from VORAN and 27.59 mm from the rifle. No pairing or
animation was run for this trial.

The [K13 left wrist](../../reports/ranged_weapons/20261229T141014565641Z/both-hands.jpg)
in the lower-left panel was reported as broken. Its inspection camera
uses the local direction `(-1,-.10,.36)` with no roll and a 30° vertical
field of view. Reconstruction puts the eye at
`(-700.938,-57.055,297.604)` mm and target at
`(-19.841,11.055,52.409)` mm. The first visible surface lies about
70 mm in front of the centre of the first thumb ring. The arm is
present in the mesh. The contact angle hides the root and the legacy
31° saddle and 104° axial twist distort the palm and thumb before
the wrist bend. The refined review retains this camera alongside
a separate oblique view. See the [profile and diagnostic notes](../../authoring/ranged_weapons/README.md#fitted-weapon-review).

On the original fitted shape, Cup, ThinEdge, Shallow and Cylinder share
the open wrist chart, 161 welded seams, nail and skin channels and
summed digit centreline lengths of 77.20, 80.64, 73.45, 61.19 and
66.53 mm. The authored Point pose extends its index but uses shorter
middle, ring and little chains of 57.38, 57.39 and 49.59 mm. These
are the sums of distances between adjacent ring centres. The straight
middle-finger chord is only 47.27 mm. Whole-pose strain must be read
against the selected input to separate a new pinch from differences
between authored shapes.

#### Second registered static comparison

The [separate F115 and K13 fit](../../authoring/ranged_weapons/weapon_poses.gd)
uses the same survivor GLB with the `--alternate` switch. The
[static checks](../../reports/ranged_weapons/20261229T134423906661Z/console.log)
and [capture](../../reports/ranged_weapons/20261229T141014565641Z/run.json)
used the same input hashes. Neither changes the poses in the earlier
study. Inspect both assembled hands in the
[side views](../../reports/ranged_weapons/20261229T141014565641Z/both-hands.jpg)
and check rear contact in the separate
[primary views](../../reports/ranged_weapons/20261229T141014565641Z/primary-only.jpg).
The [log](../../reports/ranged_weapons/20261229T141014565641Z/console.log)
records the checks, projected contours and per-view warnings.

| Private comparison | Overlap | Missing | Excess | Largest missing / excess distance |
|---|---:|---:|---:|---:|
| [VORAN](../../reports/ranged_weapons/20261229T141014565641Z/voran-pair.jpg) and [wrist](../../reports/ranged_weapons/20261229T141014565641Z/wrist-pair.jpg) | 77.584% | 23,980 | 1,932 | 192.59 / 17.72 px |
| [KORVEN Holo](../../reports/ranged_weapons/20261229T141014565641Z/korven-pair.jpg) player view | 85.257% | 8,165 | 4,091 | 47.71 / 15.62 px |
| KORVEN primary | 82.488% | 18,176 | 3,933 | 69.01 / 25.08 px |
| KORVEN support | 87.921% | 9,435 | 2,279 | 26.02 / 10.00 px |

The [thumb crop](../../reports/ranged_weapons/20261229T141014565641Z/thumb-pair.jpg)
measured 85.203% with 7,914 missed pixels and 4,087 extra. KORVEN
overall measured 84.959% with 35,776 missed and 10,303 extra.
The [earlier admission](../../reports/ranged_weapons/20261229T135134511871Z/run.json)
expired while waiting on the exclusive launch gate. It started no
engine and produced no comparison. The launcher retains and charges
that receipt. This second completed board used the third admission.

Wrist loads for left and right hands were 0.308 and 0.994 on VORAN,
0.967 and 0.959 on both rifles. The KORVEN left roll is +19° around
local DOWN after mirroring the hand. The rear grip samples measured
1.65–6.73 mm to the VORAN palm and 3.91–6.42 mm to the rifle palm.
All three assemblies cleared the static crossing and contact checks.
The right VORAN wrist and KORVEN index still miss their reference
edges. These comparisons change the pose and camera together.
This earlier trial remains unapproved and static.

#### Registered camera trial on the original fitted checkpoint

The [F66 and K12 geometry receipt](../../reports/ranged_weapons/20261229T131619814803Z/console.log)
and [annotated stills](../../reports/ranged_weapons/20261229T131712416186Z/run.json)
share the approved `5c1c2ca0a4…` GLB and matching source hashes. The
[capture log](../../reports/ranged_weapons/20261229T131712416186Z/console.log)
records the hand placements, angles and camera calibration. The wrist
and contact rules passed. The reference warning remains active on every
matched view. No handling motion was tested.

| Private comparison | Overlap | Missing | Excess | Largest missing / excess distance |
|---|---:|---:|---:|---:|
| [VORAN](../../reports/ranged_weapons/20261229T131712416186Z/voran-pair.jpg) and [wrist](../../reports/ranged_weapons/20261229T131712416186Z/wrist-pair.jpg) | 77.369% | 23,154 | 3,321 | 195.80 / 26.02 px |
| [KORVEN Holo](../../reports/ranged_weapons/20261229T131712416186Z/korven-pair.jpg) player view | 84.552% | 8,163 | 4,787 | 41.23 / 16.76 px |
| KORVEN primary | 82.954% | 16,310 | 5,473 | 72.00 / 30.00 px |
| KORVEN support | 84.933% | 11,365 | 3,419 | 27.80 / 20.62 px |

The [thumb crop](../../reports/ranged_weapons/20261229T131712416186Z/thumb-pair.jpg)
shares the player camera. Its overlap was 85.346% with 7,200 missed and
4,787 extra pixels. The three rifle views together reached 84.013%
with 35,838 missed and 13,679 extra pixels. Also inspect the
[complete grips](../../reports/ranged_weapons/20261229T131712416186Z/both-hands.jpg)
and [primary hands](../../reports/ranged_weapons/20261229T131712416186Z/primary-only.jpg)
without colour overlays.

The VORAN wrist falls short of the lower right reference edge. KORVEN's
primary index misses the end of the traced finger and the heel of the
rifle grip extends below the crop. Both pose and camera changed in this
trial. No target pixels overlay a slide, sight or magazine in the
weapon-only pass. The original GLB has two distinct distances from the
wrist origin to the middle knuckle, about 103.6 mm for the open chart
and 77.1 mm for PowerGrip. The latter already inclines the knuckle row.
The limits remain in the shared wrist frame.

#### Hardware registration and index reach

##### K17 proportions in the primary inset

The three intact Clyoan GLBs in the [intake manifest](../../authoring/ranged_weapons/clyoan/MANIFEST.csv)
use glTF metre units and unit scale on every visible mesh. Both rifles
hide a spare magazine, two spent cases and a flash with 0.000001 scale.
The [loader](../../authoring/ranged_weapons/fitted_review.gd) applies a
quarter turn about Y to each rifle. Its hand frame is a rotation plus
translation, with mirroring for the left hand. Neither the 184.66 mm
pistol nor the 921.06 mm rifles have a scale factor for this survivor.
The K13 side camera has vertical FOV 18.655°. Resizing the 1280 by 720
frame to 828 by 466, then taking the centre 766 columns, changes the
horizontal to vertical scale ratio by about 0.054%.

Slice the visible triangles through Y = −35 mm in prop coordinates.
The VORAN Body, GripLeft, GripRight, FrontPad and BackPad span 28.61 mm
across X and 47.36 mm along Z. KORVEN Grip, PalmPad and PalmBack span
33.74 and 68.30 mm. These are horizontal cuts through sloping parts.

The following in-memory diagnostic compares the target with a separate
triangle projection of the K17 Corner hand and the actual Holo mesh
at the K13 primary camera. Each vertical extent is the outer skin span
in a column of the 766 by 466 crop. At column 440 use just the first
continuous run for the index. Intersect the rays through the two edges
of each span with the Housing surface plane X = 15.70 mm.

| Column and region | Reference pixels | K17 pixels | Apparent reference mm | Apparent K17 mm |
|---|---:|---:|---:|---:|
| 40, forearm | 194 | 198 | 57.7 | 58.9 |
| 260, outer palm | 294 | 248 | 95.7 | 80.7 |
| 440, index | 72 | 48 | 25.3 | 16.9 |

These are projected comparisons. The true skin is at different depths.
Allow a few pixels for the independent rasterizer, shadows and silhouette
extraction. A 20 mm change in the comparison plane changes all three
apparent measurements by about 5%. Reference to model ratios vary from
0.98 for the forearm to 1.19 for the palm and 1.50 for the index.
At this view the projected GripHeel endpoint span is about 162 pixels
versus roughly 145 pixels between the two annotated source landmarks.
The model endpoints sit 32–56 pixels lower, with the bottom outside
the crop. Uniform rescaling cannot reconcile those differences.

One diagnostic rigid camera used eye (1015.47, −126.31, 791.79) mm,
target (0, −20.48, 166.83) mm, vertical field 7.98° and forward-axis
roll 3.68°. Over 15 estimated hardware points the RMS reprojection
error dropped from 33.2 to 20.7 pixels. Stock stud, four receiver
studs, guard, trigger and grip heel errors respectively went from
99.0, 14.9, 14.5, 9.9, 47.1 to 61.3, 12.4, 11.2, 7.6, 24.4 pixels.
The same K17 index tip moved from column 503 to 493, farther from
target 608. The camera test alone does not solve the hand pose.
It preserves the historical camera and all measured silhouette warnings.

##### Fixed K17 reach test

This bound applies only to the K17 Corner primary transform and K13
primary inset camera in [the pose table](../../authoring/ranged_weapons/weapon_poses.gd)
on the `b3006ed3` GLB. The support hand is hidden in this particular
inset. The rightmost index in the reference reaches column 608. The
projection of every triangle of this primary hand stays to the left
of 572.5 even when every digit may turn freely about its knuckle.
There are 1,343 target pixels at columns 579 and higher. This count
leaves six columns for edge filtering. Solving this gap requires
revisiting the whole-hand placement or a better registration to the
hardware. The test says nothing about an unrelated hand frame.

To reproduce the test, use millimetres and the 766 by 466 primary crop.
For K13 camera right and forward unit vectors `X,D`, eye `E`, and K17
hand basis and origin `M,O`, take the horizontal focal length
`f = (466/2) / tan(18.655°/2) × (828/466) × (720/1280)`.
For column `u` set `N = normalize(X − ((u − 383)/f) D)`,
`n = transpose(M) N`. A point `p` in wrist coordinates at positive
camera depth can project at or beyond this column only if
`n·p ≥ N·(E − O)`. At 572.5 this requires 184.657 mm with
`n = (0.188814, 0.979688, −0.067539)`.

| Region | Upper bound on n·p, mm |
|---|---:|
| Index | 173.020 |
| Middle | 183.832 |
| Ring | 178.618 |
| Little | 164.222 |
| Thumb | 125.883 |
| Palm and forearm | 158.265 |

For each finger use the maximum over its rings of the summed centreline
length to that ring plus its largest vertex radius. Add this to the
knuckle bound. For root `r`, use `(x,y,z) = r − (0,26,0)` and
`q = 14° × smoothstep(−12,41,x)`. The ordinary palm cup rotates
about Y then X. The extra metacarpal cup rotates about X around
`H = (0, 0.18 × mean(knuckle Y), 0)`. Therefore a conservative
knuckle bound is
`n·H + n.x × x + |n.x| × (|x|(1−cos q) + |z|sin q) + hypot(n.y,n.z) × (|26−H.y| + hypot(y, |x|sin q + |z|))`.
For the thumb use distance from its socket to its shared opposition
pivot plus pivot radius from the wrist origin before adding reach.

The palm above −48 mm stays inside a 130.265 mm sphere. Add the maximum
pivot shifts to the largest bind radius, using `2 × pivot radius × sin(angle/2)`
for the ordinary cup (at most 22.96°) and the larger of the two shared
rotations (up to 44° at the thumb or 14° at the knuckles). The shared
weights form a convex combination and vanish below −48 mm. The lower
forearm radius is smaller. A wrist bend starts no higher than +28 mm.
Its centreline only moves away from the test plane because even the
independent flexion and deviation limits give a turn below 59° from
local down. Axial roll preserves radius. These bounds cover every vertex
and hence every triangle, including the attachment strips. At the actual
608.5 target ray the index alone falls at least 23.31 mm short.

##### K18 placement and the upper palm contact

The same plane test at the K18 Corner frame and K13 camera permits
at most column 580.53 for any part of the primary hand and 547.09
for the index. This calculation allows all digit hinges to turn freely.
For a tighter bound on the knuckles, sample the permitted ordinary cup
0–14° and shared cup −14–14° every 0.1°. At each root add the maximum
travel to the nearest grid sample. With `a = smoothstep(−12,41,x)` this
is at most `radians(0.05) × ((1 + 1.64a) |r| + |26 − H.y|)` mm
in the notation above. The ordinary rotation about Y and X has total
angular travel at most 1.64 times its control change. The shared rotation
is about X. At column 581.5 the required projection is 184.142 mm and
the largest bound is 183.835 mm at the middle finger. Even leaving
another six columns for edge filtering, 902 target pixels remain at
columns 587 and higher.

The following separate test allows other primary transforms while
retaining the K13 camera, the Corner chart and the same contact region.
For index rings 0–22 use centreline length plus radius. The rings from
23 to the tip turn together. Use the summed links to centre 23 plus
the largest direct bind distance from that centre to a distal point.
The maximum possible reach from the index knuckle is then 77.175 mm.

At Y = 0 the centre of the KORVEN Grip rear is (0,0,203.046) mm.
Its shortest distance to the viewing ray for (608.5,119.5) is 108.207 mm.
The 8 mm rear clearance therefore requires at least 23.032 mm between
the contacting palm point and the index knuckle. Vertices 872–874
share the index root's rigid knuckle frame. Their X positions are below
−12 mm so the independent cup has zero weight there. They remain above
the wrist arc. The distance from 873 to the knuckle is 11.866 mm.
The source edge 873–833 measures 8.671 mm. The 1.40 strain ceiling
keeps 833 within 24.005 mm. On the K18 upper contact face (833,873,872)
the original barycentric weight of 833 is only 0.288. Even using
13.068 mm for both other vertices, reaching the ray would require
more than 0.90 weight on 833 or a different contact.

A more restrictive condition applies **if the index point on that ray
must itself be within 4 mm of the rifle**. Intersect the ray with the
7,448 Holo triangle boxes expanded by 4 mm. The largest possible X is
25.931 mm at Flank. With the same index and 8 mm clearance, the minimum
knuckle distances to rear contacts at Y = 0, −12, −24, −36, −48, −60
are now 39.54, 49.60, 61.06, 71.63, 82.63, 93.48 mm. The tighter
4 mm contact adds 4 mm at one upper and one lower sample. Following
edges from anchor 874 via 834 to 794 gives a 37.86 mm upper bound.
That excludes the adjacent (794,834,833) face at the upper mark under
this condition. The general guard accepts index contact elsewhere,
and different palm patches or a different camera can change the result.
Neither test proves that every possible registration fails.

##### Earlier hardware checks

The three Clyoan hashes match the [source manifest](../../authoring/ranged_weapons/clyoan/MANIFEST.csv).
The static loader rotates the rifles 90 degrees about Y. It retains
the native dimensions, including 184.66 mm VORAN length and 921.06 mm
length for both rifles. The models supply no calibration to the fitted
survivor. The two-hand span in the reference increases from 307 to
308 pixels between rows 725 and 800, then widens to 539 by row 930.
The projected model spans 284, 320 and 345 pixels on these rows.
Uniform scale alone cannot explain this change in contour.

An in-memory calculation used the KORVEN primary inset, 766 by 466,
on the original fitted checkpoint. A pixel on the rightmost edge
of the index has centre (608.5, 119.5). K12 and K13 place the knuckle
91.20 and 92.31 mm from its viewing ray. For Cup, summing the original
link lengths to each section and adding its outer radius gives an
optimistic reach of 80.10 mm. Even unrestricted rotation around the
fixed first thumb ring gives at most 64.92 + 80.10 mm from its centre
to the finger surface. The two viewing rays require 152.59 and
153.07 mm from that centre.

To check the effect of changing cameras, these eight hand-annotated
landmarks define a separate diagnostic. Coordinates on the model are in
prop-space mm. The target coordinates are in the primary inset.

| Landmark | Model X, Y, Z | Target u, v |
|---|---|---|
| StockStud1 | 20.747, 31.39, 313.9 | 87, 88 |
| PanelStud00 | 14.942, 50.74, 201.24 | 310, 41 |
| Pivot | 19.35, 43.86, 136.74 | 461, 49 |
| PanelStud01 | 15.372, 60.63, 93.31 | 555, 9 |
| PanelStud03 | 20.962, 43.86, 69.23 | 609, 54 |
| Trigger tip | 2.8, −10.8, 109.7 | 516, 207 |
| GripHeel front | 12.7, −105.3, 187.1 | 358, 451 |
| GripHeel rear | 12.7, −92.9, 247.7 | 217, 416 |

For a projective camera with rows U, V, D, normalize the mean depth
of these eight homogeneous points to one. Require positive depth and
`(u−12)D ≤ U ≤ (u+12)D` on each point, with the analogous inequalities
for V. Suppose the tip stays near the receiver, within X 15–35 and
Y −8–65 mm. For Z 111–285 mm all eight corners of that box gave
infeasible linear systems when tested individually with `U ≥ 608.5D`.
The separating plane therefore excludes the entire box. With the
80.10 mm reach bound, K12 and K13 require Z at least 121.31 and
120.83 mm respectively. Adjusting the camera alone cannot satisfy
these assumptions. The result is conditional on the landmarks, box
and fixed knuckle placements. Other placements remain open. The
12-pixel tolerances apply only to this diagnostic. The silhouette
warning still counts every missing and excess pixel.

#### Previous static silhouette review

**Both grips failed visual review.** Inspect the
[VORAN player view](../../reports/ranged_weapons/20261229T125540465164Z/voran-pair.jpg),
[VORAN wrist detail](../../reports/ranged_weapons/20261229T125540465164Z/wrist-pair.jpg),
[KORVEN Holo and both side details](../../reports/ranged_weapons/20261229T125540465164Z/korven-pair.jpg)
and [KORVEN thumb detail](../../reports/ranged_weapons/20261229T125540465164Z/thumb-pair.jpg).
These four comparisons include private supplied images. Keep them local.
The [complete two-hand views](../../reports/ranged_weapons/20261229T125540465164Z/both-hands.jpg)
and separate [primary-only checks](../../reports/ranged_weapons/20261229T125540465164Z/primary-only.jpg)
have no matching reference and carry a warning.

The left panels show the supplied references. The yellow line on the right
traces their visible hand and forearm boundary. Cyan shows missing coverage.
Magenta shows excess. The [static receipt](../../reports/ranged_weapons/20261229T125540465164Z/run.json)
records a successful geometry check and `reference_match: false`.
The [measurements](../../reports/ranged_weapons/20261229T125540465164Z/console.log)
count pixels before JPEG compression. The reference trace is an estimate,
especially in the deep shadows between digits.

| Static view | Intersection over union | Missing pixels | Extra pixels |
|---|---:|---:|---:|
| VORAN full and wrist | 69.771% | 26,532 | 11,220 |
| KORVEN full sheet | 70.772% | 67,652 | 26,677 |
| KORVEN player view | 73.754% | 13,407 | 9,950 |
| KORVEN primary hand | 69.332% | 34,632 | 4,156 |
| KORVEN support hand | 69.998% | 19,613 | 12,571 |
| KORVEN thumb detail | 74.739% | 12,018 | 9,950 |

VORAN still lacks the shape around the thumb web and the right forearm
extends too far toward the centre. KORVEN's primary fingers remain too
spread, the support fingers sit farther forward and the thumb and wrist
profiles differ. The projected skin area alone cannot settle contact.

The [protected static check](../../reports/ranged_weapons/20261229T125520839686Z/console.log)
found no crossings on VORAN, KORVEN or KORVEN Holo. Rear contact readings
span 1.87–6.43 mm on VORAN and 3.90–6.69 mm on both rifles. Combined wrist
fractions were 0.40113 left and 0.97349 right on VORAN and 0.48144 left
and 0.98922 right on KORVEN. The left pistol hand rests against the right
hand, with no measured near contact against the pistol itself.

The [previous Cup baseline](../../reports/ranged_weapons/20261229T124537191843Z/wrist-pair.jpg)
reached 63.111% in the full VORAN frame. Its rifle trace still included
a strip of the handguard and missed some nail highlights. Use the corrected
comparison above. [Reproduction steps](../../authoring/ranged_weapons/README.md#fitted-weapon-review)
keep this Cup pose available separately. The new S44 test uses the same
approved GLB with the closed PowerGrip chart on the right. It has no
motion path. The earlier [S37](../../reports/ranged_weapons/20261229T125254655565Z/console.log)
and [S44 before the bind correction](../../reports/ranged_weapons/20261229T125417885450Z/console.log)
retain the original measured geometry for comparison.

**For the shared hand owner.** The closed chart's lowest thumb attachment
is at +0.1401 mm. The old arc stretched an attachment edge from 3.54
to 8.04 mm. The [bind correction](../../authoring/ranged_weapons/weapon_hand.gd#L184)
moves the same 76 mm arc to start at zero on the closed chart. Peak wrist
edge change falls from 127.08% to 25.55% and maximum web extension from
6.00 to 3.15 mm. The [separate lower-palm trial](../../reports/survivor_hand_fit/20261229T123540913883Z/support.jpg)
belongs to the shared offline study. Neither that trial nor the preceding
failed trial was applied here.

#### Primary grip contact

The light visible behind the pistol grip in frame 79 came from a real gap.
The [first reproduction](../../reports/ranged_weapons/20261229T115824284606Z/console.log)
measured 14.23–17.84 mm along the back of VORAN's grip and 13.62–19.89 mm
on each KORVEN. The earlier whole-palm minimum had sampled the sides of
the grip. The curled fingers could similarly approach it only near their
tips. The three VORAN middle joints stood 22.13–22.49 mm from the grip.
The new check measures the backstrap, middle joints and distal joints
independently. The [authoring guide](../../authoring/ranged_weapons/README.md#temporary-weapon-adjustments)
lists the remaining local adjustments for the shared hand migration.

The [next rejected assembly](../../reports/ranged_weapons/20261229T121205430004Z/console.log)
brought both palms closer but put the KORVEN forearm through the stock.
Both variants reported 268 intersections, first at triangle 437 and
vertex 219 on HeelPad. Using the [shared wrist rule](../../authoring/survivor_controls/motion.gd#L69),
the logged right-hand angles gave fractions of 1.341097 for VORAN and
1.414214 for KORVEN. A fraction above one exceeds the combined range
even when the individual channels are within bounds.

**Open for the shared hand owner.** The VORAN fit with right palm anchor
(−6.622, −35.526, 44.837) mm brings the distal palm close to the backstrap.
A separate check traced the nearest points on the triangles back to
the Cup chart. For grip heights −5, −15, −25, −35, −45, −55 and −60 mm,
the corresponding local palm heights were 83.9, 80.6, 76.8, 73.8, 71.1,
68.5 and 67.7 mm. The thenar pad lies nearer local heights 25–45 mm.
The wrist centre at local height zero was (−41.0, −40.35, 95.84) mm in
prop space, reaching x = −47.1 mm at local height −13 mm. A trial closer
to the pad at 43–55 mm moved the middle knuckle from x = 30 to 47.5 mm
and introduced conflicts with the frame, supporting hand or finger wrap.
The backstrap distance alone cannot establish that the pad bears the load.

#### Earlier wrist and thumb study

These captures predate the primary grip contact checks.

[Watch the handling review](../../reports/ranged_weapons/20261229T115131053689Z/fitted-hands.mp4)
· [Motion log](../../reports/ranged_weapons/20261229T115131053689Z/console.log)
· [Receipt](../../reports/ranged_weapons/20261229T115131053689Z/run.json).
The silent 11-second film shows the VORAN followed by KORVEN Holo at
5.5 seconds. The side view exposes gaps between the pistol fingers after
the supporting hand leaves. During withdrawal the pistol magazine rests
on the open palm. The rifle hand wraps the bottom of the magazine. Both
studies reseat the same magazine. These poses remain under visual review.

Use the [VORAN player view](../../reports/ranged_weapons/20261229T114916764518Z/voran-pair.jpg)
and [wrist close-up](../../reports/ranged_weapons/20261229T114916764518Z/wrist-pair.jpg)
alongside the [KORVEN Holo player view and side details](../../reports/ranged_weapons/20261229T114916764518Z/korven-pair.jpg)
and [thumb close-up](../../reports/ranged_weapons/20261229T114916764518Z/thumb-pair.jpg).
Each sheet shows the supplied reference on the left and the Godot render
on the right. The sheets contain private review material. Do not redistribute
them. The iron-sight model shares the same hand settings and was checked
separately. The [static receipt](../../reports/ranged_weapons/20261229T114916764518Z/run.json)
records both reference hashes and the exact source files.

The [render log](../../reports/ranged_weapons/20261229T114916764518Z/console.log)
compares the two player views before compression. The warm-skin mask
includes the visible forearms. Lighting affects this estimate.

| Player view | Mask intersection over union | Centre shift in pixels | Largest wrist edge change, left / right |
| --- | ---: | ---: | ---: |
| VORAN | 91.0% | 2.5 right, 0.1 up | 13.8% / 29.0% |
| KORVEN Holo | 71.4% | 3.4 right, 10.6 up | 9.9% / 20.0% |

VORAN's outer wrist edges are within two pixels at row 930. At row 800
they extend 15 pixels farther left and 23 farther right. The right thumb
still masks part of its nail and the wrist taper differs. The VORAN web
extends by up to 6.53 mm. The most stretched edge along the right thumb
reaches 1.80 times its original length. The rifle support hand is still
too narrow at the base of the thumb. Its six sampled thumb gaps range
from 1.08 to 5.51 mm. The underside of the palm remains angular near the
little finger. The corner is also present on the original Cup surface,
outside the thumb pivot's influence. The rifle's projected forearm edges
at row 520 lie 35 pixels farther right and 56 farther left respectively.
Neither view matches the reference exactly.

The [headless handling check](../../reports/ranged_weapons/20261229T114952279609Z/console.log)
passed all 132 frames on the VORAN, KORVEN and KORVEN Holo. Each sequence
contained 31 distinct hand and prop configurations. At pickup, the pistol
magazine base came within 0.23 mm of the palm. Both rifle magazines came
within 0.42 mm of the palm and 1.23–1.31 mm of the five digits. There were
no detected new finger or hand crossings in the sampled configurations.
These measurements do not establish continuous clearance or grip force.

The [weapon adapter](../../authoring/ranged_weapons/weapon_hand.gd) uses
the approved 3,087-vertex hands from `lab_survivor/survivor.glb` (SHA-256
`5c1c2ca0a444ade174f79dd1fa6ab72e80305849923cbea9d725f3d202d975f2`).
The forearm target could previously exceed the lateral wrist limit while
the profile still read zero. The adapter now solves the bend in each
palm's local frame. The static check reads back the signed flexion,
deviation and roll, checks the shared limits and compares every rendered
vertex with the collision sample. The KORVEN thumb landmarks follow the
same pivot as the thumb and its web. That correction fades out during
magazine pickup. The shader, nails and source file are unchanged.

The [source reader](../../authoring/lab_survivor/fitted.gd) uses the base
UV chart for both Relaxed and Cup. The open-hand thumbnail uses the
[original atlas and vertex colors](../../addons/addon_character_calibration/anatomy/hand_rest.gd).
The [shader](../../addons/addon_character_calibration/anatomy/grip.gdshader)
also supports a separate roughness flag. The 2,170-vertex closed chart
has 48 negative V values, while the 3,087-vertex chart has none on either
hand. Negative U identifies the thumb seam. Changing its sign or copying
the closed chart would corrupt the approved surface.

The [failed web check](../../reports/ranged_weapons/20261229T113029314797Z/console.log)
exceeded the shared 7 mm extension limit. The current thumb distributes
twist across its original sections and the palm carries more of the
motion at the base. The weapon check also examines the first thumb strip
against the web and palm, including during pickup. It welds UV duplicates,
skips faces sharing a vertex and excludes only exact intersections already
present in that bind. The [intermediate handling run](../../reports/ranged_weapons/20261229T113949873415Z/console.log)
checked 132 frames on each prop after adjusting the VORAN base pose.

The [rejected wrap](../../reports/ranged_weapons/20261229T105946596868Z/console.log)
put the middle finger near the rifle at its tip while the middle and end
joints stood 14.33 and 7.75 mm clear. Each of the four supporting fingers
now has a separate 12 mm middle-joint and 6 mm end-joint limit. The
[first wrist revision](../../reports/ranged_weapons/20261229T111456124038Z/console.log)
showed a peak change of 42.9% in VORAN's right wrist edge lengths. A
[shorter bend into the palm](../../reports/ranged_weapons/20261229T111804528274Z/console.log)
reduced this to 22.0%. The [earlier replay](../../reports/ranged_weapons/20261229T110844364234Z/fitted-hands.mp4)
predates those changes.

### Reference grips and motion

**Earlier review.** These poses precede the wrist and thumb comparison.

[Watch the 11-second handling review](../../reports/ranged_weapons/20261229T101358679116Z/fitted-hands.mp4)
· [Render log](../../reports/ranged_weapons/20261229T101358679116Z/console.log)
· [Receipt](../../reports/ranged_weapons/20261229T101358679116Z/run.json).
The silent film shows VORAN followed by KORVEN Holo at 5.5 seconds.
Each view raises the prop, shows removal and reseating of the same
magazine and returns to the reference grip. The iron-sight model was
tested separately in the same run. No gameplay or firing is included.

The current [pose records](../../authoring/ranged_weapons/weapon_poses.gd)
and [motion](../../authoring/ranged_weapons/fitted_motion.gd) use the
approved GLB, its digit charts and the original skin and nail materials.
[Reproduce with protected checks](../../authoring/ranged_weapons/README.md#fitted-weapon-review).
The maintainer supplied two visual references on 2026-12-29 and requested
motion. Neither reference is redistributed.

| VORAN | KORVEN Holo |
| --- | --- |
| ![VORAN player view](../../reports/ranged_weapons/20261229T101145237988Z/voran-eye.jpg) | ![KORVEN Holo player view, cropped to the reference panel](../../reports/ranged_weapons/20261229T100812397785Z/korven_holo-eye.jpg) |
| [Thumb side](../../reports/ranged_weapons/20261229T101145237988Z/voran-thumb.jpg) · [Index side](../../reports/ranged_weapons/20261229T101145237988Z/voran-index.jpg) · [External](../../reports/ranged_weapons/20261229T101145237988Z/voran-external.jpg) | [Thumb side](../../reports/ranged_weapons/20261229T100812397785Z/korven_holo-thumb.jpg) · [Index detail](../../reports/ranged_weapons/20261229T100812397785Z/korven_holo-index.jpg) · [Support](../../reports/ranged_weapons/20261229T100812397785Z/korven_holo-support.jpg) · [External](../../reports/ranged_weapons/20261229T100812397785Z/korven_holo-external.jpg) |

KORVEN without optic · [Player](../../reports/ranged_weapons/20261229T100812397785Z/korven-eye.jpg)
· [Thumb](../../reports/ranged_weapons/20261229T100812397785Z/korven-thumb.jpg)
· [Index detail](../../reports/ranged_weapons/20261229T100812397785Z/korven-index.jpg)
· [Support](../../reports/ranged_weapons/20261229T100812397785Z/korven-support.jpg)
· [External](../../reports/ranged_weapons/20261229T100812397785Z/korven-external.jpg).
The right-hand detail alone hides the distant left arm. The full assembly
is visible in the external views and the motion test.

[Static pistol](../../reports/ranged_weapons/20261229T101145237988Z/console.log)
and [both rifles](../../reports/ranged_weapons/20261229T100812397785Z/console.log)
passed. The VORAN thumb-side web still shows a narrow dark edge under
the slide. The supporting middle and ring fingers have sampled minimum
separations of 2.88 and 3.74 mm from the primary hand. Check these spaces,
thumb orientation and wrist curvature in both views. The rifle support
thumb arches more than in the guide. The reference inset places the short
finger toward the muzzle. This study retains the left hand's anatomical
finger order. Both rifle grips keep the right index above the trigger.
The reference silhouettes are approximate. The approved geometry and
materials remain unchanged.

The [early failure](../../reports/ranged_weapons/20261229T095029187942Z/console.log)
had 19 pistol crossings. The [wider grip](../../reports/ranged_weapons/20261229T100502849436Z/voran-eye.jpg)
exposed the backstrap and failed index/middle separation. The
[previous handling test](../../reports/ranged_weapons/20261229T100832538148Z/fitted-hands.mp4)
predates the 4 mm adjustment to the VORAN hand. Preserve earlier
receipts and [image identities](images/manifest.json) for comparison.

The [headless handling check](../../reports/ranged_weapons/20261229T101307989157Z/console.log)
sampled all 132 frames on each of the three weapons. Each sequence used
31 distinct relative configurations. The reverse travel shares the
outbound samples. The test detected no new finger crossings or contact
between the left thumb and index. At pickup, the pistol base was 0.23 mm
from the palm. The rifle magazine was 0.42 mm from the palm with the five
digits within 1.30 mm. These are sampled clearances, with the original
inherited mesh pairs excluded. The test does not establish pressure or
continuous clearance. In particular the VORAN wrist has a maximum edge
length change near 70% in the shader bend. Review the crease before use.

### Fitted weapon review

**Earlier static candidates.** Each view uses the approved
survivor GLB (SHA-256 prefix `5c1c2ca0`) with separate poses on the two
3,087-vertex hands. The earlier rejected meshes and the cylinder remain
separate. No gameplay, reload, sound or animation changes were made here.

| VORAN thumb side | VORAN index side |
| --- | --- |
| ![Support thumb and web](../../reports/ranged_weapons/20261229T092640030210Z/voran-thumb.jpg) | ![Primary hand and supporting fingertips](../../reports/ranged_weapons/20261229T092640030210Z/voran-index.jpg) |
| [First person](../../reports/ranged_weapons/20261229T092640030210Z/voran-eye.jpg) | [External three-quarter view](../../reports/ranged_weapons/20261229T092640030210Z/voran-external.jpg) |

The [first fit](../../reports/ranged_weapons/20261229T091135012658Z/console.log)
crossed the pistol and folded the left thumb web. The
[first clear pose](../../reports/ranged_weapons/20261229T091714698665Z/voran-external.jpg)
still had a loose little finger. Rotating the supporting palm and posing
the digits separately brought the four supporting fingers within 0.46 to
1.09 mm of the right hand. The [VORAN log](../../reports/ranged_weapons/20261229T092640030210Z/console.log)
gives a 0.42 mm minimum between right palm and pistol, 1.70 mm between
the left palm region and the right hand, and 1.25 mm between the left
thumb and right hand. Check the visible space at the back of the grip,
the thumb overlap and the left middle finger silhouette in particular.
Use the [photo sources](../../authoring/ranged_weapons/NOTICE.md#voran-static-study)
for comparison. The photos are external and could not be displayed
alongside this review.

| Model | Thumb side | Index side | Front support | First person | External |
| --- | --- | --- | --- | --- | --- |
| KORVEN | [Thumb](../../reports/ranged_weapons/20261229T092250469108Z/korven-thumb.jpg) | [Fingers](../../reports/ranged_weapons/20261229T092250469108Z/korven-index.jpg) | [Palm](../../reports/ranged_weapons/20261229T092250469108Z/korven-support.jpg) | [Player](../../reports/ranged_weapons/20261229T092250469108Z/korven-eye.jpg) | [Both hands](../../reports/ranged_weapons/20261229T092250469108Z/korven-external.jpg) |
| KORVEN Holo | [Thumb](../../reports/ranged_weapons/20261229T092250469108Z/korven_holo-thumb.jpg) | [Fingers](../../reports/ranged_weapons/20261229T092250469108Z/korven_holo-index.jpg) | [Palm](../../reports/ranged_weapons/20261229T092250469108Z/korven_holo-support.jpg) | [Player](../../reports/ranged_weapons/20261229T092250469108Z/korven_holo-eye.jpg) | [Both hands](../../reports/ranged_weapons/20261229T092250469108Z/korven_holo-external.jpg) |

Both rifles showed ten triangle crossings beneath the fore-end on the
[first pass](../../reports/ranged_weapons/20261229T091910536552Z/console.log).
Lowering the support by 2.1 mm resolved them on
[both meshes](../../reports/ranged_weapons/20261229T092250469108Z/console.log).
The closest palm samples are 1.28 mm on the right and 3.40 mm on the
left. Inspect the support palm gap, the index position and the low carry
with and without the optic. The external camera shows the isolated
forearms, including their ends. This is not a full-body test.

The [reproduction commands and controls](../../authoring/ranged_weapons/README.md#fitted-weapon-review)
check joint limits, hand self-contact, seam copies, palm drift, UV and
colour data, and triangle crossings between the hands and the props.
Distances are local minima by region. A small value alone does not establish
a firm grip. No static pass covers the previous left thumb and index
crossing during magazine pickup. Wait for visual approval before motion,
then inspect the whole transfer and repeat the old failure interval.

[Headless run one](../../reports/ranged_weapons/20261229T092732999328Z/run.json)
and [run two](../../reports/ranged_weapons/20261229T092826878753Z/run.json)
used identical input hashes and reproduced the rendered measurements.
Each checked 20,190 model triangles, 71,957 candidate pairs and 3,880
pairs with overlapping bounds. Whole-process CPU took 6.89 and 6.86 s.
Peak working sets were 622,706,688 and 623,071,232 bytes. The rifle
capture predates the last VORAN-only edits to the profile file. Both
rifle profiles are unchanged. The authoring checks do not measure
gameplay cost, allocation counts or GPU time.

### Fitted GLB workbench

![One straight 20 mm bar. Palms above, knuckles below](../../reports/ranged_weapons/20261229T085850196198Z/grip.jpg)

[Thumb side](../../reports/ranged_weapons/20261229T085606664608Z/thumb-side.jpg)
and [little-finger side](../../reports/ranged_weapons/20261229T085606664608Z/little-side.jpg)
show each hand from its own camera. HandL is on the left of each comparison.
The [five-angle sheet](../../reports/ranged_weapons/20261229T085606664608Z/paired.jpg)
compares 05B, FP_PickWide tick 38 and the adjusted grip from top to bottom.

The previous workbench bypassed the approved fit by loading construction
hands from the MeshLibrary. The [editor](../../authoring/hand_rig/README.md#original-hand-workbench)
now reads the fitted survivor GLB directly. Reset binds the 3,087-vertex
open hands. Fit bar uses the 2,170-vertex PowerGrip. Each has a separate
[anatomical map](../../authoring/hand_rig/fitted_layout.gd) and guard.
The [initial closed fit](../../reports/ranged_weapons/20261229T085212002639Z/console.log)
crossed the thumb and index. Opening the thumb to the first clear position
keeps it against the outside of the index. The earlier construction pose
and weapon studies below remain historical comparisons.

The [full comparison](../../reports/ranged_weapons/20261229T085606664608Z/console.log)
and [straight bar check](../../reports/ranged_weapons/20261229T085850196198Z/console.log)
passed 636 assertions each. Both hands have a 0.033 mm minimum palm clearance,
0.035 to 0.037 mm finger clearances and a sampled 0.044 mm thumb-to-index
gap. No inherited triangle intersections were allowed on the shaft.
The two inherited patch contacts on each open bind are tracked separately.
The checks cover the sampled surfaces, signed UVs, colors, split vertices,
joint controls and pose round trip. They cannot establish contact pressure
or continuous motion. The angular silhouettes of the underlying shaft
knuckles remain visible in close-up.

The [last isolated receipt](../../reports/ranged_weapons/20261229T085850196198Z/run.json)
records a 20-evaluation fit at 1.34 seconds and 66,192 retained bytes.
Whole-process CPU was 12.98 seconds and peak working set was 1,124,687,872
bytes including GLB loading and capture. No gameplay, GPU or allocation-count
comparison was made. Keep the trial isolated pending review. After visual approval
fit both actual weapons and compare VORAN against photographs before animation.

### Previous construction hand workbench

![Both hands with joint controls and a 20 mm bar](../../reports/ranged_weapons/20261228T215530447500Z/editor.jpg)

[Five angles](../../reports/ranged_weapons/20261228T215530447500Z/paired.jpg)
show the left and right hand at the same scale. The rows are the source,
the pose alone and the pose on the fixture. The [palm view](../../reports/ranged_weapons/20261228T215530447500Z/palms.jpg)
shows the original skin and nails. All ten digits reach the fixture. The side
views show clearance behind the cylinder, so a firm palm seat is still open.
There is no weapon pose approval or animation change.

The [previous pistol test](../../reports/ranged_weapons/20261228T213239557739Z/console.log)
preserved finger sizes but reported 31 palm points inside the pistol and
five digit points inside the other hand. Keep the [thumb side](../../reports/ranged_weapons/20261228T213239557739Z/thumb-side.jpg)
and [trigger side](../../reports/ranged_weapons/20261228T213239557739Z/trigger-side.jpg)
for comparison. The first workbench [render](../../reports/ranged_weapons/20261228T215120165631Z/palms.jpg)
had pointed tips because the idle shader bend stopped partway across a
curled pad. Its [sheet](../../reports/ranged_weapons/20261228T215120165631Z/paired.jpg)
was cropped. The [corrected preview](../../reports/ranged_weapons/20261228T215306648899Z/palms.jpg)
preserves the skin and bypasses idle flex in posed previews only.

Reproduce with the [local workbench](../../authoring/hand_rig/README.md#original-hand-workbench).
The [isolated check](../../reports/ranged_weapons/20261228T215530447500Z/console.log)
passed 556 assertions plus scripted editor checks. The worst length and pad
changes were 0.000031 and 0.000006 mm. The three inherited thumb-web
patch intersections per side are tracked at triangle level. The bar pose
also passed with no attachment exceptions. Static surface samples cannot
certify continuous movement or every possible fold.

The same fit used 71 evaluations in [headless run one](../../reports/ranged_weapons/20261228T215458803712Z/run.json)
and [run two](../../reports/ranged_weapons/20261228T215614013354Z/run.json).
The solver took 1.57 and 2.79 seconds, retaining 96,656 bytes in each run.
Whole-check CPU was 8.91 and 10.13 seconds. Sampled peak working sets were
157,577,216 and 158,314,496 bytes. The rendered check includes capture and
image processing. No GPU or allocation-count comparison with gameplay
exists. Leave this authoring tool out of normal play.

Next, prove palm seating, contact and existing hand dimensions on the actual
objects. Compare the VORAN against photographs from both sides with the
original skin and get visual approval before any new animation work.

### Revised nails and wrists

![Thumb side with revised wrist taper](../../reports/ranged_weapons/20261228T212319065656Z/thumb-side.jpg)

![Trigger side with individual nail shapes](../../reports/ranged_weapons/20261228T212319065656Z/trigger-side.jpg)

The [first pass](../../reports/ranged_weapons/20261228T212232936902Z/trigger-side.jpg)
lost the stripes but left sharp nail corners. The second pass rounds
the edges, softens the cuticle and preserves each nail's shape.
[Paired views](../../reports/ranged_weapons/20261228T212319065656Z/grips.jpg)
and [static measurements](../../reports/ranged_weapons/20261228T212319065656Z/console.log)
cover both hands. The pose build took 56,746 microseconds, retaining
1,677,920 bytes. This is authoring evidence only. Player review of the
taper and nail finish is still open. No animation files changed.

### Earlier static wrist and nail review

![Revised thumb side](../../reports/ranged_weapons/20261228T212003484521Z/thumb-side.jpg)

![Revised trigger side](../../reports/ranged_weapons/20261228T212003484521Z/trigger-side.jpg)

The [paired wrist check](../../reports/ranged_weapons/20261228T212003484521Z/grips.jpg)
shows both hands against the source. The [static measurements](../../reports/ranged_weapons/20261228T212003484521Z/console.log)
passed on this pose. The nails still show fine regular lines. Review
both sides before any animation work.

### Previous VORAN study, static only

![Thumb side of the new static grip](../../reports/ranged_weapons/20261228T211526313286Z/thumb-side.jpg)

![Trigger side of the same grip](../../reports/ranged_weapons/20261228T211526313286Z/trigger-side.jpg)

The previous grip was rejected despite passing sampled motion tests.
The [new static study](../../authoring/ranged_weapons/README.md#static-voran-study)
starts from the unbent hand. Both wrists, the thumb web and the cascade
of the support fingertips were authored against external photo references.
[Five angles per hand](../../reports/ranged_weapons/20261228T211526313286Z/grips.jpg)
and [the rear view](../../reports/ranged_weapons/20261228T211526313286Z/eye.jpg)
show the result. The nails still look uniform and there is a narrow
strip of grip between the palms. Check this and the crease across
the right palm before accepting the silhouette.

[First static attempt](../../reports/ranged_weapons/20261228T210643609716Z/trigger-side.jpg)
had intersecting fingers. The [first large comparison](../../reports/ranged_weapons/20261228T211229250165Z/eye.jpg)
exposed the gap at the heel and its [measurements](../../reports/ranged_weapons/20261228T211229250165Z/console.log)
showed excess compression of the middle and ring pads. A subsequent
heel change crossed the frame in 20261228T211341349062Z. The
[latest log](../../reports/ranged_weapons/20261228T211526313286Z/console.log) reports no detected
overlaps and all ten profiles within 0.30 mm. Building the two poses
took 44,937 microseconds in this capture, retaining 1,677,920 bytes.
This measures one static authoring operation. It does not qualify game
performance. Await player review before animation work. All earlier
attempts remain pinned.

### Rejected VORAN motion study

![VORAN from the thumb side](../../reports/ranged_weapons/20261228T205454668673Z/thumb-side.jpg)

![VORAN from the trigger side](../../reports/ranged_weapons/20261228T205454668673Z/trigger-side.jpg)

Compare the earlier [thumb web](../../reports/ranged_weapons/20261228T204250274620Z/web.jpg)
and [little finger](../../reports/ranged_weapons/20261228T204250274620Z/trigger-side.jpg)
with the [unobstructed web](../../reports/ranged_weapons/20261228T205454668673Z/web.jpg)
and [underside](../../reports/ranged_weapons/20261228T205454668673Z/underside.jpg).
The revised palm cups the grip and the little knuckle follows the back
of the hand. Its pad gap fell from 3.03 to 0.92 mm. The support thumb
moved from 2.71 to 0.86 mm. See the [paired views](../../reports/ranged_weapons/20261228T205454668673Z/grips.jpg)
and [eight pistol poses](../../reports/ranged_weapons/20261228T205454668673Z/pistol.jpg).
The [motion check](../../reports/ranged_weapons/20261228T205650074605Z/console.log)
found no overlaps on either weapon at the sampled times.

### Earlier two-weapon comparisons

![Previous two-weapon close-ups](../../reports/ranged_weapons/20261228T193916903168Z/closeups.jpg)

Previous comparison. The first six frames show VORAN and the next six
KORVEN. The reverse side of the rifle magazine can hide a crossing.

![Rigged two-weapon close-ups](../../reports/ranged_weapons/20261228T200029919652Z/closeups.jpg)

First shared rig comparison from the same cameras. The VORAN support
fingers settle closer to the shooting hand. The KORVEN spare is held by
five digits. Check the right thumb crease and the pistol magazine pinch.
[Five-angle neutral study](../../reports/ranged_weapons/20261228T200029919652Z/grips.jpg)
and [motion](../../reports/ranged_weapons/20261228T200029919652Z/Clyoan-study.mp4)
include both sides. These are isolated Godot 4.7.2 Forward+ captures on an
RTX 4050 Laptop GPU. No saved world or input was used. The pinned evidence
remains in its original receipt folders. See [image hashes](images/manifest.json).

## Changes and verification

[The shared rig](../../authoring/hand_rig/README.md) applies joint limits,
object contact and mutual finger separation. It fits the rear hand before
using it as an additional support surface. The trigger moves independently.
The [original self-intersection check](../../reports/ranged_weapons/20261228T194609597278Z/console.log)
reports crossings in samples 105–112 of 113 for the left rifle hand.
[The new run](../../reports/ranged_weapons/20261228T200029919652Z/console.log) repeats the
check on both hands and both grips and tests transfer at 10 ms intervals
around release and return. The [study log](../../authoring/ranged_weapons/README.md)
records the rejected attempts and measured cost.

## Remaining work

Review the grips, weapon handoff, spare swap and firing on a full body before
considering use in gameplay. The wrist starts from an item guide. A small gap cannot prove
load transfer. Check folds at the thumb web and the base of the palm.
Preserve the current tool and empty-hand fits during performance comparisons.

## Reproduce the earlier motion study

Use the [protected commands](../../authoring/ranged_weapons/README.md#reproduce-from-terraforest).
Run the rig and probe checks before rendering. Use the `voran` mode for
the updated pistol views. For the earlier two-weapon sheet, look at the
rifle pickup. View the lower centre
close-up and inspect the paired neutral views around 3.49 s of the rifle
sequence. The optical sight variant shares the same hand bank.
