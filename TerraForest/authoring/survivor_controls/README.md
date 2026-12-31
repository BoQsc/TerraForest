# Survivor Pose Studio

The 31 December checkpoint includes the unfinished [wrist audit](wrist_audit.gd).
Its reconstruction of the captured arm angles still needs a validated
reference and a protected replay. Keep its counts separate from the
published hand and weapon checks. Rifle seating, wrist bends and fingertip
contacts remain open in the [handling review](../../issues/h01-world-controls/README.md#survivor-item-handling).

An isolated Godot authoring scene for the fitted [survivor](../lab_survivor/survivor.glb).
It reads the rig and the saved wrist-space surfaces directly. It needs no
item pack, lab, world or gameplay toggles. The GLB and existing animations
are read-only. The pose controls and limits live here. See the
[review and known problems](../../issues/h01-world-controls/README.md#survivor-pose-controls).

## Use the studio

Run this from TerraForest for an attended session only.

```powershell
& "C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\Godot Engine.exe" --path . --windowed --resolution 1200x720 --script res://authoring/survivor_controls/studio.gd -- --edit-survivor
```

1. Start with **Ready**. Right-drag to orbit and use the wheel to zoom.
   **Guides** overlays both limb chains. The selected side is green.
   The wrist rings are drag handles in **Orbit**. **Wrist** follows
   the active hand for closer inspection. Use the sliders for depth.
2. **Body** sets crouch, torso angles and gaze. **Arm** places the wrist
   relative to the shoulder in chest space. Positive outward moves away
   from the midline on either side. Guide the elbow outward before
   bringing a wrist across the body. **Wrist** separates forearm roll,
   flexion, lateral deviation and palm cup. Angles are in degrees.
   Use **Separate** for independent edits. **Linked** mirrors subsequent
   arm edits. The six whole-body presets retain the hand shape.
3. **Digits** links the four channels of each finger into one curl.
   Select a digit below the sliders to trim its individual joints. Select
   it again to return to curls. **Shaft** fits each hand to the reference
   20 mm cross-section, locks its shape and changes both hands to the closed
   mesh. It does not place both hands along a shared tool. Other hand presets
   return to the open mesh. Use a new start after switching mesh layouts.
4. Choose **Set start**, edit an end pose and select **Build path**. A
   checked path can be scrubbed and played. Editing while paused uses
   the displayed pose. A rejection gives the reason and keeps the safe
   pose. Change the indicated joint or split the movement into shorter
   segments. **Undo** keeps up to 48 edits.
5. **Copy pose** puts the displayed pose on the clipboard as versioned
   JSON. **Paste pose** checks the entire pose again. Only those two
   attended actions access the clipboard. Keep the JSON to reuse a pose
   across sessions. This editor previews two keys at a time.

The studio starts with **Relaxed**. **Source** restores the raw fitted
mesh. Its thumb can cross the web on a direct transition into **Curl**.
That path is blocked. Use **Open** or **Relaxed** as the starting hand
for a curl. This does not change the stored survivor.

## Controls and checks

- [Motion](motion.gd) reads the 57-bone bind and solves the body, collar,
  upper arm, lower arm, twist station and hand as one chain. The pelvis
  travels down and back, the feet remain planted and both knees point
  forward. Wrist targets carry a bend-plane guide through low and overhead
  poses. Attachment lengths come from the bind. Limb limits are conservative
  settings for this model, subject to artist review.
- A pose has 64 values. The first six control the body. Each side, left
  then right, has five reach and guide values followed by the
  [24 wrist, palm and finger values](../hand_rig/hand_controls.gd).
  The [controller](controller.gd) applies the three wrist values once,
  then evaluates the finger shape on the matching fitted mesh. Body clearance
  uses segment and sphere approximations and fingertip landmarks. Nearby hands
  use triangle checks. The [hand guard](../hand_rig/README.md) retains the
  exact inherited open web contacts. It cannot certify every skin fold.
- The [figure](figure.gd) displays the actual skinned body and fitted
  forearm and hand surfaces with their wrist and elbow shader rotations.
  The original skinned hand meshes are hidden. The editor makes a local
  material override to hold the fingers still between authored movements.
- [Tests](tests.gd) cover extreme values, invalid documents, mirrored
  reaches, limb lengths, seam alignment, accepted and rejected edits,
  speed limits, path continuity and the grip change boundary. The
  [studio](studio.gd) audits the saved arm packets without refitting them.
  Each CSV row reports counts over both arms. Ticks start at zero.
  Elbow flexion outside 10–142 degrees, wrist axis deviation above 55
  degrees and length error over 1 mm prompt review. Camera-space takes
  are reported separately from body takes. Those flags alone do not decide
  whether a performance is visually acceptable.

Run only within the [study budget](../../docs/DEVELOPMENT_RETENTION.md#survivor-pose-controls).
Each command creates a new pinned receipt. Reuse earlier evidence when possible.

```powershell
py -3 -B authoring/survivor_controls/check.py control
py -3 -B authoring/survivor_controls/check.py test
py -3 -B authoring/survivor_controls/check.py views --isolated-render
py -3 -B authoring/survivor_controls/check.py preview --isolated-render
```

Original code is 0BSD. Original authoring poses and control data are
CC0-1.0. Survivor and fitted-hand provenance is unchanged. FFmpeg is an
external preview tool. No new assets are imported.

## Item handling study

[Holds](holds.gd) defines four keys for each of the 16 GLB props.
The routes can be replayed independently of the lab. Inspect the
[review](../../issues/h01-world-controls/README.md#survivor-item-handling)
before adopting a hold.

The two-handed cases use one rigid shaft. Adjust the chest-space midpoint,
the direction vector and the spacing between palms. The solver places
the elbow, computes the roll and lateral deviation needed to bring the
grip axis onto the shaft, then corrects for the offset from the wrist to
the shaft centre. It repeats after the clavicle moves. A blocked request
returns the reason. No bone may extend to reach a distant target. The
shovel study uses two stations on the long shaft, independent of the
saved digging action and its D handle.

The other routes use right-handed carries. They preserve the GLB model's
wrist-local mount and use a relaxed left arm for balance. The fitted
Round, Wide, Cylinder, Corner, ThickEdge and ThinEdge hands use the
matching wrist-space surface from the GLB. The handle examples use the
tested closed grip. The named actions identify the model and grip to read.
The motions here are new authoring examples. The readings are specific
to this rig and these routes.

### How to read the evidence

- The [sampler](measure.gd) checks the transitions at 60 Hz. It records
  the two elbow angles, wrist deviations and grip errors at each of the
  64 named keys in `poses.csv`. The joint limits also apply between keys.
  Two stations 80 mm apart on each hand's grip line check position and
  alignment. One-handed items use four points in the original mount.
- Finger length and pad changes compare the deformed wrist and elbow
  shader geometry against the selected fitted shape, sampled every eight
  ticks from each key. The 0.30 mm limit belongs to the survivor hand
  standard. It does not certify that an item fits inside the grip.
- [Contact](contact.gd) checks both hands at each key against the main
  prop triangles in millimetres. Read `contact.csv` separately. A crossing
  is a review flag, even if the mount is rigid. This test excludes
  accessories such as the bucket shell. It cannot prove pressure, a good
  grasp on an edge, or absence of intersections between ticks.
- [Skin review](skin_review.gd) reconstructs the six imported body
  surfaces from the bind matrices, joint transforms and skin weights at
  each key. `skin.csv` reports length ratios to the bind and percentiles
  of absolute relative length change for unique triangle edges of at
  least 5 mm. Cloth and bent joints can compress or stretch. High ratios
  need a visual check. They are separate from bone length and finger
  profile measurements.
- The [review scene](review.gd) renders the same character from two
  cameras. The second camera is a close-up. The fitted foreground
  animation and the game camera are outside this review. A cut between
  different items or between the open and power grip meshes is deliberate.
  The examples cover holds and transfers in space, without digging,
  strikes, release, eating or inventory changes.

Each command uses the study-specific report budget. Reuse receipts after
the review has run. The commands require remaining space in that budget.

```powershell
py -3 -B authoring/survivor_controls/check.py handling
py -3 -B authoring/survivor_controls/check.py gallery --isolated-render
py -3 -B authoring/survivor_controls/check.py pairs --isolated-render
py -3 -B authoring/survivor_controls/check.py reel --isolated-render
py -3 -B authoring/survivor_controls/check.py identity --isolated-render
```

### Compare fitted hands to the calibration lab

[Hand identity](hand_identity.gd) shows the lab's unbent pair first as
a visual reference. The other poses use the [current GLB](../lab_survivor/survivor.glb)
and a fresh in-memory extraction from that file. No lab shape builder
or developer cache is needed. Both sides of Relaxed and Slide must equal the GLB
in wrist-local vertex positions, indices, both UV channels and colour.
The Feed blend endpoint is checked separately for positions. These are
the fitted inputs, before the game camera and the elbow and wrist shader.
Feed shows the full morph, even if a particular animation uses less.

The second half shows Cup and two static weapon grips under the same light
and orthographic scale. Only this diagnostic needs the weapon study.
It calls [the actual assembly](../ranged_weapons/fitted_review.gd) with
the existing VORAN and KORVEN assets, then reads both displayed meshes.
The props are hidden for the sheet. No weapon settings are copied.
Each receipt records hashes, source changes during the run, and warnings
from the same combined wrist rule as the studio. Repeat if a relevant
input changed during the check. This covers the sampled placements only.

Read `profiles.csv` in millimetres. Each diameter is for a circle with
the area of the projected polygonal finger section. RMS change compares
all sections with the same hand's own fitted input. Palm relief compares
two palm surface depths 34 mm forward of the wrist, at the centre and
21 mm toward the thumb. Compare this only within the same open-hand
posture. On a turned or closed grip the rays can hit different parts
of the palm and no longer measure the height of the pad. For the four
weapon rows a wrist fraction over 1 exceeds the studio's combined limit
for bend, deviation and roll. Other rows have no wrist arc. This is a
project posing rule. Passing identity verifies source correspondence and
capture, leaving shape, contact and combined wrist flags for review.

## Removing runtime hand fitting

[The fitted GLB](../lab_survivor/survivor.glb) owns all poses. A grip is
selected by purpose. Never choose between historical hands at runtime.
[Hand bake](hand_bake.gd) reads the GLB and builds a temporary Godot
MeshLibrary. Its 38 surfaces include both empty hands, both closed
grips, the two Slide meshes with Feed endpoints, six gestures with
morphs and 26 supply shapes. The `slots` metadata maps pose names to
mesh IDs and `items` maps the 34 inventory IDs, including aliases.
The existing character supplies the skin texture. The GLB supplies the
palm, normals, topology, split vertices, signed atlas, flex weights and
morphs. Godot can use the generated mesh without solving the grip again.

The legacy comparisons below reproduce the preparation work before
publication. They use earlier evidence allowances and the old contour
as input. For the installed hands use the checks in
[Publishing an authored hand change](#publishing-an-authored-hand-change).

The launcher hashes the GLB, reader, bake and material shader. A change
requires a new bake. The second check only opens a stage with matching
inputs and an existing receipt for that exact file hash. Keep the staging
directory out of all game paths. The artifact is disposable. Editing it
cannot change the source or any future bake.

```powershell
py -3 -B authoring/survivor_controls/check.py bake
py -3 -B authoring/survivor_controls/check.py surfaces --isolated-render
py -3 -B authoring/survivor_controls/check.py pad --isolated-render
py -3 -B authoring/survivor_controls/check.py heel --isolated-render
```

[Parity](hand_parity.gd) checks the reloaded file against the original
lab builder. It also reproduces carry-over in the old gesture builder by
requesting Pinch again after Cradle. The packaged meshes have independent
weights. [Lighting](hand_views.gd) compares identical frames in two lab
passes and two packaged passes. It samples five angles of each surface
plus halfway and end positions of each blend. Inspect costs of initial
empty hands separately from a full sweep. Raw process timings are
diagnostics and can include competing work.

[Thumb fit](thumb_fit.gd) reads hinge axes and rest angles from the
actual loaded finger chain. The [palm study](thumb_review.gd) tries
restoring the measured support pad prominence on a private copy of
the posed mesh. The contact tests inspect the resulting geometry
against the receiver, magazine and opposite hand. It is an offline
sculpt study. The silhouette is pending review. Keep it separate from
the validated source until an approved shape can be baked into the
authored grip. Never run the brush in a player frame.

[Outer palm review](heel_review.gd) runs two unchanged assemblies and a
single [bind-space trial](palm_edge.gd) in memory. The affected contour is
identical across the open chart and its 32 poses after reflecting the four
left-authored poses. Reject an unknown chart, changed digits, moved wrist
or web, flipped face, changed shaft or Feed, or loss of the approved 05B
measurements. Inspect the three local turns as well as overall hand width.
The material trial spaces the two skin charts by distance along the same
contour. It redistributes the back samples within the original strip in
UV. In UV2 it changes fractional U on the outer palm and both fractional
coordinates at the little-finger root. It preserves the images, colour
and blend weights, nail and seam flags.
The contact check reuses the weapon team's current static KORVEN and VORAN
assemblies. The sheet compares the saved and trial contours. It has no
reference mask and cannot certify a match to the weapon silhouette.
The GLB on disk is never opened for writing by this check.

### Separate thumb and palm trial

[The static control](palm_opposition.gd) is optional for weapon authoring.
It neither loads a character nor changes the GLB. The ordinary solver,
player and stored animations do not call it. Bind once using the actual
hand's decoded layout, input arrays and handedness. Pass a fresh local
pose to `apply` before the wrist bend. Zero returns the same geometry.
Never accumulate edits. An empty result rejects the trial.

| Degrees | Positive input on the right | Trial range |
|---|---|---|
| Opposition | Rotate the thumb and attachment around the proximal palm toward the fingers, about local −Y | ±24° |
| Pronation | Rotate around the line from the thumb base joint toward its posed knuckle | ±20° |
| Cup | Flex all four knuckles together toward the palm around the heel, about local −X | ±14° |

These are search bounds. The measured strain and contact tests decide
which poses are usable. The thumb and each finger keep a rigid frame,
including each nail. The intervening skin follows the distances to the
welded attachment, the knuckle edge and the heel. The UVs, pigments,
skin weights and indices are unchanged. Recheck all 7 mm web limits,
new intersections, edge ratios, wrist bounds and prop clearances on
the posed and rendered arrays. A negative attachment minimum on the
shaft chart moves the start of the wrist bend proximally. A good
outline alone does not establish a safe pose.

### Inspect a static grip

[The native input audit](bind_audit.py) works directly on the fitted
packet. It sums the distances between finger section centres, welds
seam duplicates and tests disjoint triangles. It skips coplanar contact,
shared vertices and contact exactly on a boundary. A clean input still
needs the subject's own contact and strain checks. The optional
`--compare-recovery` check compares the installed file with the exact
previous GLB. Use `--candidate` before the swap to compare the staged
file with the current source. Each digit length and every section centre
must stay within 0.0001 mm. Reject any new disjoint face pair.

[The strain check](hand_strain.gd) compares a displayed hand with its
actual named input. Never compare a Point endpoint with Relaxed to
measure strain in a new grip. Measure the metacarpal web, palm, thumb,
knuckles and fingers before and after the wrist arc. The thumb turn
tracks rotation between rings after transporting each section into
the next plane. This separates twisting from bending. Print review
flags separately from the contact verdict.

[The wrist study](wrist_review.gd) reuses the actual static KORVEN
assembly in five fixed views. It holds the reported side camera and
the first-person camera constant across both poses. Check the same
side with the prop hidden, the projected direction of the thumb,
the section radii, link lengths and web under load. A ray from the
reported camera to the first thumb ring measures the depth of skin
obscuring the attachment. It cannot certify a good grip on its own.

[The rigid thumb](rigid_thumb.gd) follows the measured hinges. It carries
the complete distal section including the nail after ring 9. Use no extra
roll at the tip. [The isolated check](thumb_articulation.gd) compares
all native layouts on both sides, with zero and signed input. Pose controls
live in authoring, outside both the GLB reader and gameplay. A rigid nail
can face away from the viewer. Change the seating or orientation of the
grip before considering a different bind.

### Publishing an authored hand change

The [active source](../lab_survivor/survivor.glb) contains the fit.
[The reader](../lab_survivor/fitted.gd) reads the active packet directly.
No item needs to know which edits produced it. The embedded construction
and earlier action files are for recovery. Never load a previous hand as
a substitute for the current one. To repeat the read-only regressions,
run these from the project directory under an admitted evidence budget.

```powershell
py -3 -B authoring/survivor_controls/test_hand_source.py
py -3 -B authoring/survivor_controls/check.py published --isolated-render
py -3 -B authoring/survivor_controls/check.py identity --isolated-render
py -3 -B authoring/survivor_controls/check.py replay --isolated-render
py -3 -B authoring/survivor_controls/check.py recapture --isolated-render
py -3 -B authoring/survivor_controls/check.py controls
py -3 -B authoring/survivor_controls/check.py objects
```

The replay samples the existing lab rig alone. Repeat twice before
recapture. Recapture also encodes a full GLB in memory and compares
its bytes with the installed file. Use the same numerical export worker
as the authoring pipeline. The static `wrist --isolated-render` comparison
additionally requires the weapon team's alternate and refined profiles.

[The offline publisher](publish.py) is scoped to the original input digest.
The [form study](hand_form.py) produces a bounded difference from that
exact source for a protected still review. This offline file can be applied
only to its input, once. The publisher checks the author's script, input,
review and complete hand packet digests. Both charts, 35 native poses,
seams, palm texture and signed thumb samples form one unit. No other bytes
of the body capture can change. Build the stage in admitted temporary
storage. Independently rebuild it and compare all animation channels
except the regenerated corrective weights on open and shaft surfaces.
Keep the time samples and source joint tracks identical even for those.
[The surface audit](../lab_survivor/hand_source.py) independently compares
each editable and attached position and normal to its wrist-local source.

[Key validation](hand_tracks.py) evaluates every active hand position
from the actual glTF channels, including duplicated texture seam points.
It compares the result with the original wrist and gesture inputs. Run it
with the same Python environment as the numerical export worker, with
NumPy and Pillow. It is an offline audit. There is no playback dependency
on Python. Use `--candidate` only for the admitted file before publication.

The proof loads the stage without running a brush. The preview and proof
must have identical uncompressed first-person frames and support vertices.
The import test loads the full scene and plays its body and camera tracks.
The cache test compares each GLB with its own extraction and checks the
lab's catalog, topology and weights. [The registered control pair](static_grips.gd)
uses the weapon team's shared rigid profiles on both GLBs. Preserve the
failed legacy comparison separately. Run the five-angle sealed check, the
matched lighting check and the interleaved viewport timings. The publisher
requires the stage, verification, proof, import, cache, sealed, lighting,
track, native input and cost receipts, in that order. Check that the other
authors have closed the stage, then retain the prior file on swap. Report
the new digest and repeat the reader, rig and import checks.
See [bounded storage](../../docs/DEVELOPMENT_RETENTION.md#shared-survivor-glb-publication)
for the scope of each output.

### Matched movement inspection

[The inspection camera](hand_motion.gd) follows a wrist on two independent
GLB imports. It reads the retained previous file only as a control and
requires both exact file digests. The saved pose, texture, timing, item
and wrist attachment are unchanged. The camera filters out the other
arm and body so the grip stays visible. Check the [ordinary optical and
body views](../../issues/h01-world-controls/README.md#shared-thumb-wrist-and-forearm)
separately. The clip compares two saved files, with no lab or rifle
animation. The [encoder](hand_movie.py) repeats both sides equally for
slow motion and never interpolates a hand between poses.

Under the movement allowance run `check.py wristframes --isolated-render`
for the beginning, middle and end of five saved actions. Each pair shows
the previous file on the left. After inspecting alignment and exposure,
`check.py wristmovie --isolated-render` renders every source tick. Both
commands require the retained predecessor and the installed GLB in place.
Use the protected runner even for a short diagnostic.

[Historical comparisons](../../issues/h01-world-controls/README.md#survivor-item-handling)
record the earlier fit and controller studies.

## Publish the playable survivor

Edit [survivor.glb](../lab_survivor/survivor.glb) once. Keep its construction
packet, fitted data and sampled takes together. The existing body baker
reads the construction packet, checks the portrait and attaches the lab
shaders. [The publication hook](player_bake.gd) runs [the hand extractor](hand_bake.gd)
in that same bake and binds the shared skin before serialization. The
[packaged library](../../addons/addon_character_calibration/anatomy/presentation.res)
contains 12 body entries, 38 fitted surfaces, 8 morph endpoints and 34
inventory aliases. Keep the rig construction surfaces in the body library
for bind geometry. The displayed hands use the fitted slots.

Run these from TerraForest under the protected launch and storage rules.
A new approval is needed if the study's existing limit is exhausted.

```powershell
py -3 -B authoring/survivor_controls/check.py player-bake
py -3 -B authoring/survivor_controls/check.py player-audit
py -3 -B authoring/survivor_controls/check.py player-pair --isolated-render
```

Review the five-angle sheet and checks. The left panels use the historical
construction rig. The right panels use the saved GLB extraction. A failed
identity, material, geometry or lighting check blocks publication. Only
publish the exact reviewed stage. The previous study in
`anatomy/survivor.res` remains a comparison input.

```powershell
py -3 -B authoring/survivor_controls/check.py player-publish
py -3 -B authoring/survivor_controls/check.py player-audit
py -3 -B authoring/survivor_controls/check.py player-selection
py -3 -B authoring/survivor_controls/check.py player-yard
py -3 -B authoring/survivor_controls/check.py player-after --isolated-render
py -3 -B authoring/survivor_controls/check.py player-replica
py -3 -B authoring/survivor_controls/check.py player-world
```

The audit reads the stage when present and the installed library after
publication. The world check uses the existing Island_1703_720fdf74
snapshot read-only and verifies its hash. Receipts stay in
`reports/survivor_player`. Runtime inputs still drive motion, skinning,
terrain contacts, impact timing and gesture weights. Use the existing
player presenter for these responses. Keep edits to finger shapes, the
wrist contour and fitted hand materials out of per-item gameplay code.

## Multiplayer weapon motion

Run `py -3 -B authoring/survivor_controls/check.py player-tracks` under the
same protected launch and storage rules. [The sampler](firearms.gd)
plays the installed carbine, Ranger and PX9 clips in the existing player.
It extracts rigid weapon, magazine and wrist targets. The two carbine
parts live inside the original actor, so this step also extracts those
rigid surfaces. The Ranger and PX9 keep using their installed scenes.
No Survivor geometry belongs in the motion library.

Check the successful receipt, source hashes and motion library digest
in `reports/survivor_player`. Reuse the installed library on a match.
When the motion changes, transfer the reviewed `firearm_motion.res`
into `addons/addon_character_calibration/anatomy`. Keep the prior resource
recoverable. Run the following on the installed version and review the
three image files before shipping.

```powershell
py -3 -B authoring/survivor_controls/check.py player-cues
py -3 -B authoring/survivor_controls/check.py player-firearms --isolated-render
py -3 -B authoring/survivor_controls/check.py player-replica
py -3 -B authoring/survivor_controls/check.py player-selection
py -3 -B authoring/survivor_controls/check.py player-world
```

The same `px9/item_motion.gd` clock drives the paired assets and the
compiled rigid targets. Keep events in the item definition and the
finger surfaces in the Survivor GLB. The player supplies camera and
movement samples. The network owns ammunition and action acceptance.
