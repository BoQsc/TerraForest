# Shared survivor hand rig

This is a Godot authoring tool for the Clyoan study. Normal play does
not load the workbench.

## Original hand workbench

The [workbench](workbench.gd) uses the [fitted GLB reader](../lab_survivor/fitted.gd)
and the approved wrist-space [survivor](../lab_survivor/survivor.glb). It
requires the fitted and performance packets. A missing packet or unexpected
layout stops the editor. There is no construction mesh fallback.

[Layout decoding](fitted_layout.gd) follows each chart separately. The
3,087-vertex 05B surface has a dense index with an additional side seam
and nail islands. The 2,170-vertex PowerGrip surface and its Feed target
share the closed layout. Each has its own ring centers, face groups and
contact tests. The editor validates 161 open seam copies and 44 closed
copies per hand. A posed copy always travels with its source vertex.
The editable angles are relative to the selected bind. The same saved
numbers on the old construction mesh meant a different pose. The editor
rejects old version 1 files without modifying them.

For an attended session from TerraForest, run this in PowerShell.

```powershell
& "C:\Program Files (x86)\Steam\steamapps\common\Godot Engine\Godot Engine.exe" --path . --windowed --resolution 1280x720 --script res://authoring/hand_rig/workbench.gd -- --edit-hands
```

- **Pose**, **05B** and **Shaft** switch between the editable pair,
  the GLB's relaxed hands and its FP_PickWide sample at tick 38. The
  reference uses each hand's Feed weight and joint parameters, with the
  wrists arranged for comparison. **Joints** overlays the selected hand.
  Back, Palm and Tips show the pair. Thumb, Little and Zoom isolate a hand.
- **Link hands** copies the selected pose to its partner and mirrors subsequent
  edits. Turn it off to pose one side independently. Choose a digit, change its
  linked curl or trim its four controls. Thumb lift and opposition move the
  saddle. Wrist and cup controls affect the selected hand as a whole.
- **Fit bar** starts a fresh two-hand fit on a 20 mm horizontal test cylinder.
  The wrist aligns the GLB power grip to the shaft. With the palm seated,
  the solver eases each finger only enough to clear the round surface, then
  opens the thumb to brace outside the index. It checks both hands before
  publishing the pose. An ordinary preset returns to the 05B layout.
  This measures surface clearance, without simulating pressure.
- A blocked edit shows the cause and restores the controls without changing
  the meshes or undo stack. **Undo** keeps up to 48 edits. **Reset** rebinds
  both exact source objects. **Save pose** and **Open pose** use a small
  versioned JSON file with both sets of angles and the fixture state.
  Files are written only on an explicit Save. No gameplay or animation export.

[Controls](hand_controls.gd) are mesh-specific art limits in degrees. The
[20-bone skeleton](pose_rig.gd) uses shared local rotations for the joint
hierarchy and the skin. Integrating the rotated links distributes bends over
unevenly spaced sections while preserving the original lengths and pad widths.
The workbench preserves the GLB's skin and palm textures, colors, signed
UV sets and weights. Edited previews disable free_fingers in a private
material copy so idle motion cannot also bend a posed fingertip.

[Validation](pose_guard.gd) tests static triangles between free digits,
nonadjacent strips of a digit, digits against the palm and both hands against
one another. It bounds web extension to 7 mm beyond each original edge and
checks the 0.30 mm length and pad tolerance. The 05B bind has two inherited
patch contacts per side. Only the exact existing triangle pairs may recur
there. There are no inherited contact exceptions on the shaft. Adjacent strips sharing edges, the first
web attachment, every possible fold within the palm, continuous motion and
arbitrary items are outside this proof. See the [review](../../issues/ranged-hand-rig/README.md).

Protected checks from TerraForest, subject to the existing study report allowance.

```powershell
py -3 -B authoring/lab_survivor/check_hands.py
py -3 -B authoring/ranged_weapons/check.py joints
py -3 -B authoring/ranged_weapons/check.py skeleton --isolated-render
py -3 -B authoring/ranged_weapons/check.py overview --isolated-render
```

New workbench code and checks are original 0BSD. Original authoring controls,
pose data and fixture are CC0-1.0. Existing survivor and hatchet provenance
is unchanged. No external assets were added.

## Applying a grasp in the previous study

1. Seat the wrist on the intended region. Give each hand a coarse curl
   and thumb opposition appropriate to the task. This chooses which side
   of a closed object the fingers start on. Keep the 921 palm vertices
   and five 241-vertex chains in index, middle, ring, little and thumb order.
2. Build a [surface](grasp_surface.gd) in that wrist frame with
   `add_model(wrist_global, object_root)`. Pass other visible parts or the
   already fitted opposing hand the same way. Use `add_triangles` for a
   triangle soup in metres with a transform into the local wrist frame.
   Include swept obstacles where the other hand or mechanism will move.
3. Call [fit](anatomical_hand.gd) on the posed vertex array and surface.
   The optional bit mask leaves individually operated fingers fixed in
   place and keeps them as obstacles. Bit zero is the index. Finish any
   smoothing of the thumb web first. Update normals and atlas duplicates
   after the solve. Keep the original open hand as the length reference.
4. Bake the keys using [joint interpolation](grip_limits.gd). Inspect each
   mesh and check both moving hands against the item throughout its action.
   Run the [ranged proof](../ranged_weapons/README.md) for a complete example.
   Keep the expensive surface search and collision tests out of animation
   playback. Cache a separate bank when the relevant geometry changes.

## Limits and contact

Each digit has a spread and flexion axis at its base. The other two hinges
follow the proximal and distal bends of the starting pose. The first joint
of the thumb opposes the palm. Its two hinge ranges are independent.
These are artistic limits in degrees for the survivor mesh.

| Axis | Fingers | Thumb |
| --- | --- | --- |
| Spread | ±23 tapering to ±12 in full curl | ±32 relative to the opposition pose |
| Flexion at base | −12 to 100 | ±32 relative to the opposition pose |
| Middle hinge | 0 to 111 | 0 to 68 |
| End hinge | 0 to 80 and at most 81% of middle flexion plus 12 | −12 to 72 |

A spatial grid finds the closest point on nearby triangles. Each iteration
uses the actual width of the current skin section along the contact normal.
It projects the gap onto the available joint axes. A joint at its stop
yields to the others. Nearby sections of neighboring fingers push both
chains apart. The solver targets a 0.65 mm surface margin, allows 34 mm
of reach for the initial pull and reserves the final five of 24 passes for
clearance. The measured final gaps can differ from this target. Rigid
sections keep the original link lengths. [Skin checks](finger_clearance.gd)
compare pairs of free digits using the triangles of the final mesh in both
directions, independently of the solver.

Reach, initial orientation, thumb placement and release timing still need
an item-specific guide. This is a local solve. It cannot pick up an object
at a distance, choose the grasp type, infer weight or simulate skin pressure.
The triangle test covers separate fingers from their first free ring to
the tip. It does not certify every fold within a single finger, the palm
web or continuous time between samples. A failed proof blocks the film.

## Origin

Original joint data, pose profiles and skin detail were created with Codex
for TerraForest at the maintainer's request for a shared rig with constrained
fingers and surface contact. Contributors dedicate the original authoring
data to CC0-1.0 to the extent they hold those rights. Original code is 0BSD.
Existing survivor geometry, materials and notices are unchanged.
[Source and provenance](../ranged_weapons/NOTICE.md).
