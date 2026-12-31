# TerraForest humanoid rig v1

The [profile](../addons/addon_character_calibration/anatomy/humanoid_57.gd)
defines `TerraForest.Humanoid57.v1`. The [anatomy
study](../addons/addon_character_calibration/anatomy/human.gd) and the
[playable survivor](../addons/addon_character_calibration/anatomy/live_survivor.gd)
inherit the same definition. It has no player, camera, AI or inventory dependency.

The [fitted GLB](../authoring/lab_survivor/README.md#fitted-survivor-source)
saves the current skin and hand poses in its default scene. It also
holds the exact wrist-space inputs, animated tool models and the FirstPerson
camera. Play FP_ clips with that camera. Import at 60 Hz with immutable
tracks retained to preserve contact keys and constant joint resets. Body clips use the same named rig, with separate in-place
movement samples for the course.
Its named joints may have different local indices after import. Match
names, hierarchy and inverse binds before applying a pose.

## Compare in the lab

Run [yard.tscn](../addons/addon_character_calibration/yard.tscn). Select the
human with **P** if needed, switch to third person with **V**, then press
**F2** while standing, walking or using a tool. The HUD names the active
version. Press **F3** on the rig to inspect joint positions through the
clothing. Cyan marks the left chain, gold the right and white the trunk.
**F2** returns to the current survivor. **P** can temporarily select H01.
**K** still changes the stationary anatomy reference at the first station.

Choose empty hands with **0** and walk with **W**. Watch the planted boot,
the opposite arm and the settling step on release. Repeat with a hatchet,
while crouching and on the stairs. The HUD reports the current motion.
For traversal, use the ladder and swim stations. An attended launch of the yard
with `-- --compare-humanoid57` opens directly on the rig in third person
with lowered hands. That session does not save calibration settings.

The session starts with the existing display. The first comparison builds
one skin from the same survivor library and subsequent switches reuse it.
No saved setting or world changes. No third addon or development bake is
required. See the [comparison and remaining work](../issues/h01-world-controls/README.md#playable-humanoid-rig).

## Skeleton and bind convention

Use metres, +Y up, -Z forward, a neutral T-pose and identity rest bases.
The origin is the centre of support on the ground. Left is negative X,
right is positive X. Keep names, indices and parents stable. The profile's
`build_profile()` is the canonical ordered construction and defines the
current survivor's joint positions.

| Chain | Ordered names and parent |
| --- | --- |
| Centre, 7 | Root → Pelvis → Lumbar → Spine → Chest → Neck → Head |
| Shoulders and arms, 6 per side | Chest → Clavicle → UpperArm → Forearm → Twist → Hand. Deltoid is a separate child of Clavicle. |
| Digits, 15 per side | Hand → Index1 → Index2 → Index3, repeated for Middle, Ring, Little and Thumb |
| Legs, 4 per side | Pelvis → Thigh → Shin → Foot → Toe |

Append `_L` or `_R` after the number where present. Build the whole left
side before the right side. Keep the root free of skin weights. Supply one
inverse global rest transform per bone in profile order. Each skinned vertex
has four slots with nonnegative weights summing to one. Bind the body,
clothes, boots and both hands to one skeleton. A changed body shape may use
different lengths with its own inverse binds and a pose solver that respects
those lengths. Changing axes, order, hierarchy or attachment conventions
requires a new version and an explicit conversion.

## Motion and attachments

The movement controller owns world translation, yaw and collision. Animate
in place with parent-local transforms. Supply one final pose per display
sample. Let the pelvis carry body weight, the shoulder girdle follow the
chest, and the forearm twist distribute wrist roll. Use foot contact targets
and a toe hinge. Keep character-specific expressions and equipment outside
the bone list.

Use `socket("Hand_R")` or `socket("Hand_L")` in skeleton space. The
wrist-local +Y axis points along the fingers and +Z out of the back of the
hand. Convert once with `wrist_socket()` for a bone attachment. Attach eyes
and headwear to Head. Preserve the [paired hand standard](PLAYER_VIEWS.md#paired-hand-standard).

### Idle and walk

The [survivor motion driver](../addons/addon_character_calibration/anatomy/survivor_locomotion.gd)
only needs a built v1 skeleton, a local motion sample, pitch, hand readiness
and a reset counter. Call `advance` on the simulation tick, then `sample`
with the display interpolation fraction. Each actor owns its own timing.
The motor owns translation. Walk phase advances one cycle per 1.4 metres
forward with shorter backward and lateral strides. The support leg rolls
from heel to toe, the other boot clears the floor, and the pelvis stays
within reach of both ankles. The gait counter-rotates shoulders and hips.
Breathing and weight shift continue when stationary.

The boot follows one periodic cubic B-spline for progress, clearance and
pitch. Keep the two ends of the control array in sync, with one stride
added to forward progress on the repeat. During flat support all three
components are constant. The pivot transfers between the toe and heel in
flight. A quadratic blend eases the pelvis into the two reach limits
over the last 17 mm at full stride. The lab tests both knees for near
lockout and sudden changes of angle, and measures the change in travel
per tick for the pelvis, knees and ankles, including the loop boundary.

### Movement and actions

Pass local horizontal velocity in metres per second. The optional inputs to
`advance` are crouch amount, support state, vertical speed, swimming and
climbing. Increment the reset counter on a warp. Speed and support changes
drive acceleration, sprint, airborne pose and landing compression. Supply
the local ground normal and per-foot heights before advancing. The player
adapter supplies tread targets through `terrain` and the ladder transform
through `ladder_frame`. Climbing follows rung height. Swimming has separate
arm strokes and leg kicks.

The mounted player view owns the session switch `use_humanoid(true)`.
In third person the rig skips the original full body solve unless a
client subscribes to the original `pose_updated` transforms. The player
still provides terrain probes, eyes, hand contacts and action timing.
The action layer starts from the sampled shoulder, elbow and wrist frames,
then applies the existing upper-body gesture while the legs keep moving.
Bare third-person hands use finger weights. A fitted hand or gesture
uses the existing contact mesh on its wrist bone. Finger joints follow its
section centres, including the animated target for a fist or pointing.
The prop stays on the matching gameplay wrist target. First person keeps
the existing 05B foreground arms, grips and depth handling. The rig drives
the visible body and legs. This comparison uses runtime animation curves
and joint solves. The authoring snapshot samples this rig after its gameplay checks.

The fitted mesh includes the forearm up to the rolled sleeve. On every
display sample derive its two shader rotations from the current elbow,
twist and hand bones. The hidden hand can still carry rotations from
another action. For an attachment check, trace 26 cm back from the
displayed wrist with `joint_turn` and compare against the elbow. Trace the
remaining 30 cm with `joint_end` to check the sleeve axis. Both errors
must stay below 1 mm. A matching wrist position alone misses a detached
forearm. The open hand uses bone weights. Its swim test checks elbow bend,
wrist travel and the transition between the water and ramp.

## Adding another humanoid

For a survivor-sized actor, build one source and reuse it for each spawn.
The following example assumes a Node3D parent and a loaded project.

```gdscript
var source = preload("res://addons/addon_character_calibration/anatomy/human.gd").new()
if not source.build():
    source.free()
    return
var actor = source.instantiate_actor()
source.free() # After the last spawn. Each instance holds its own resource references.
if actor == null:
    return
add_child(actor)
var motion = preload("res://addons/addon_character_calibration/anatomy/survivor_locomotion.gd").new(actor)
```

Keep the motion driver with the actor. Tick `motion.advance(dt, velocity,
pitch, raised, reset_id)` and draw with `motion.sample(alpha)`. Each actor
has a separate skeleton, eye attachments and pose. Treat the shared meshes,
binds and materials as immutable. Use per-instance material overrides for
another appearance. A different gait can drive the same joints without
creating a player, camera, toolbelt or lab scene.

For a new mesh or changed proportions, follow these steps.

1. Instantiate the profile, call `build_profile()`, and bind the character's
   mesh and materials to its hierarchy. Check `profile.validate_skin(target, skin)`
   returns an empty string. Test the actual vertex arrays separately.
2. Provide an independent animation driver for the new character. An AI
   actor can use the survivor driver or its own gait without instantiating the yard or
   inheriting the survivor's first-person controls. Keep the same attachment
   frames. Recheck reach and foot contacts for changed proportions.
3. Review the bind pose, idle, turns, stride, low stance, held objects and
   action transitions. Check hierarchy, finite poses, weight coverage,
   wrist alignment, contact, visibility and cost. Measure representative
   actor counts before enabling any crowd. No zombie asset is converted here.

## Repeat the comparison

From TerraForest with the Godot executable in `$engine`, run each control
twice before comparing to the trial. The trial compares a bare skeleton
to the player, measures support drift and exercises actions and traversal.
The views freeze each pair at one simulation tick. Motion records two
passes at 60 ticks per second and encodes the pairs at 30 fps. For
motion only, the Windows development environment needs `py.exe` and
`ffmpeg` with libx264 on PATH. The playable yard uses neither tool.

```powershell
py -3 -B tools/run_godot_check.py humanoid_rig --godot $engine --isolated-render --timeout 100 --require 'HUMANOID failures=0' -- --rig-control
py -3 -B tools/run_godot_check.py humanoid_rig --godot $engine --isolated-render --timeout 100 --require 'HUMANOID failures=0' -- --rig-trial
py -3 -B tools/run_godot_check.py humanoid_rig --godot $engine --isolated-render --timeout 100 --require 'HUMANOID failures=0' -- --rig-views
py -3 -B tools/run_godot_check.py humanoid_rig --godot $engine --isolated-render --timeout 150 --require 'HUMANOID failures=0' -- --rig-motion
```

Repeat the movement route twice per revision. The actor check mounts the
addon on a world player in the isolated yard, exercises 1, 8 and 24
independently driven actors, then checks the slope, descent and low pose.
The tour records the current rig at normal speed and ends with two actors.

```powershell
py -3 -B tools/run_godot_check.py humanoid_rig --godot $engine --isolated-render --timeout 210 --require 'HUMANOID failures=0' -- --rig-route
py -3 -B tools/run_godot_check.py humanoid_rig --godot $engine --isolated-render --timeout 210 --require 'HUMANOID failures=0' -- --rig-actors
py -3 -B tools/run_godot_check.py humanoid_rig --godot $engine --isolated-render --timeout 210 --require 'HUMANOID failures=0' -- --rig-tour
```

For forearm changes, replay the fixed 960-tick sequence before and after
the change. The second command records the same views at normal speed.
Compare the log-only measurements separately from recording costs.

```powershell
py -3 -B tools/run_godot_check.py humanoid_rig --godot $engine --isolated-render --timeout 210 --require 'HUMANOID failures=0' -- --rig-arms
py -3 -B tools/run_godot_check.py humanoid_rig --godot $engine --isolated-render --timeout 210 --require 'HUMANOID failures=0' -- --rig-arm-views
```

For a change to the independent walk itself, record the old solver
before editing it. Set `$before` to that check's timestamp directory name
and run the second command with the new solver. The comparison uses the
same survivor and simulation tick on both sides. It checks the motor path,
phase, pelvis orientation and horizontal position and all unaffected local
bone poses. Only vertical pelvis motion and the eight leg rotations are
replayed from the snapshot. Four views run for two seconds each at 60 fps.

```powershell
py -3 -B tools/run_godot_check.py humanoid_rig --godot $engine --isolated-render --timeout 150 --require 'HUMANOID failures=0' -- --rig-before
py -3 -B tools/run_godot_check.py humanoid_rig --godot $engine --isolated-render --timeout 225 --require 'HUMANOID failures=0' -- "--rig-after=$before"
```
