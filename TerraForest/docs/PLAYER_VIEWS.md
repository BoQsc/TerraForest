# Player addons

New profiles start with **Survivor**. Use **Esc → Addons → Survivor** or
the Player page to switch in place. **Use Original (legacy)** selects the
previous provider. The world browser and **Last World** both respect the
saved `camera/player_view` value in `user://player_view.cfg`. Changing
the default does not rewrite a preference or a save.

| Selection | Provider | Presentation |
|---|---|---|
| Survivor (default) | [lab](../addons/addon_character_calibration/player_view.tscn) | Current body, fitted hands, inventory grips, actions, lab motor, climbing and swimming |
| Original (legacy) | [original](../addons/tf_player_view_old/player_view.gd) | R11, native movement, original equipment, firing feedback and third-person camera |

[The survivor GLB](../authoring/lab_survivor/survivor.glb) supplies the body
and fitted hand data. The [publication steps](../authoring/survivor_controls/README.md#publish-the-playable-survivor)
produce one [addon resource](../addons/addon_character_calibration/anatomy/presentation.res)
with its materials. A normal launch needs no authoring files, flags or
local build. The yard, world, remote survivor and inventory portrait share
the same meshes. Each player owns the pose, attachments and blend weights.

The [asset catalog](../authoring/assets/catalog.json) records this package
as `character.survivor`, role `body`. Use
[`Selection.world_display`](../addons/player_runtime/view_selection.gd)
for replicated people and
[`Display.create`](../addons/player_runtime/human_display.gd) for passive
residents and occupants. Supply the local selection, role clothing and
an optional seated pose. A rider's equipment comes from the existing
inventory snapshot or validated seat roster. The shopkeeper keeps the
same woven outfit on foot and in transit. Collision, inventory, trade,
vehicle authority and camera control stay with their existing owners.
See the [trader migration](../issues/trader-presentation/README.md)
for comparisons, including a wide-angle cabin check. The `seated` role
supplies distance levels for dense body surfaces. Both seats keep the
player's torso and materials, and both use the same anchored clothing as
the standing visual. Only the local first-person hands honor H01.

The survivor is the first-visit lab default. An explicit H01 choice, lowered
hands, third person and other saved lab settings still win. Use **Esc → Player
→ Human survivor (off for H01)** or **P** in the standalone yard. Disable
Survivor to return to Original in place. See the [activation
standard](ADDON_WORKFLOW.md#normal-addon-activation) for all addons.

TerraForest owns the gameplay controls. Scroll to cycle the belt. **F**
controls the headlamp and **E** interacts. Move with WASD, sprint with
Shift, crouch with Ctrl and jump with Space. Adjust H01 under **Esc →
Player**. That page includes hand pose, third person, motion interpolation,
double-tick smoothing, ledge jump grace, eye height, sensitivity and lab
FOV. The [yard shortcuts](../addons/addon_character_calibration/README.md)
stay in the standalone yard. Multiplayer firearms follow the selected
player. See [the shared firearm presenter](#multiplayer-firearms).
The HUD and belt remain active. H01 attaches the selected mesh to its
right hand. Climbing and swimming temporarily hide it without changing
inventory. Face the ladder, hold **W** to climb, release to hang, use
**S** to descend and **Space** to jump off. In deep water, use **Ctrl**
to dive, **Space** to rise and **Shift** to swim faster. H01 has no
weapon, excavation or placement animations or actions yet.
See the [H01 controls and stairs report](../issues/h01-world-controls/README.md)
for screenshots, test results and remaining differences.

### World hand actions

The [action presenter](../addons/addon_character_calibration/anatomy/world_actions.gd)
plays the survivor's poses and sends contacts to the active world. The world
validates each action. H01 is a measurement mannequin with basic attachment.

| World input | Lab survivor |
|---|---|
| Left-click with empty hands | Punch within normal melee range |
| Left-click with a tool | Strike, harvest, dig or tap the assembly tool. Hold to repeat. |
| Right-click with the repair hammer | Repair a damaged target |
| Right-click with build material | Place using the world inventory and point on success |
| Left-click / right-click with the bucket | Scoop / pour from the selected slot. The fill line follows the exchange. |
| Left-click with food, a bottle or reading material | Eat, drink or read. The stack changes once on completion. |
| E | Reach to pick up a loose item or operate a door |
| Tab, wheel, F | World inventory, toolbelt and headlamp |

#### First-person action checks

Survivor uses the same [presenter](../addons/addon_character_calibration/anatomy/world_actions.gd)
when starting a world, resuming Last World or switching back from Original.
Check the mounted player after equipping each tool. A successful asset
audit or a working yard station alone cannot prove that the action runs.

| Selected action | Contact tick at 60 Hz | Return tick |
|---|---:|---:|
| Grounded punch | 14 | 36 |
| Open palm | 19 | 50 |
| Sliding pickaxe | 38 | 84 |
| Two-handed axe | 40 | 90 |
| Short hatchet | 27 | 63, or 71 after binding |
| Hammer | 28 | 60 |
| Assembly tool | 6 | 17 |
| Dig | 36 | 120 |
| Shovel thrust | 23 | 66 |
| Torch | 26 | 66 |

The shovel previews the surface to choose a stroke. Only the live contact
can excavate, debit wear or trigger the loaded return. A thrust steered
onto soil returns on tick 107. Survivor carries soil in the bowl after a
confirmed terrain hit. At the wrist roll, the clods leave the displayed
blade and fall in world space. Changing tools or interrupting the swing
clears the effect. The shared session matches the digger's receipt to the
local swing and the observer's impact to the replicated swing tick.
The [shovel replay](../issues/h01-world-controls/README.md#shovel-load-in-gameplay)
checks the lift and spill in a temporary world.

Under **Esc → Player**, clear **Two-handed
axe in first person** to use the short hatchet or select **Open palm
instead of fist**. Both settings persist and use the same action button.
The palm uses the existing unarmed world
interaction. It grants no extra reach or knockback.

Run `py -3 -B tools/check_experience.py --run --id player.survivor_actions`
from TerraForest. The [selection check](../tests/player_view_selection.gd)
replays equipment, grip, contact and recovery through the ordinary Last
World route using temporary preferences. When promoting another lab take,
record independent expected ticks and hand movement there. Verify the
[rendered replay and live targets](../issues/h01-world-controls/README.md#first-person-survivor-in-gameplay)
as well. The yard's Wide Grip and Diagonal pick studies remain candidates.

The blue water bottle is a single serving of sweetened lemon water.
Fresh merchants start with ten bottles at three coins
each. Existing merchant stock stays as saved. The bottle uses the food
meter and restores five percentage points. A full meter rejects it.
The bucket still transports world water. There is no thirst meter or
bottle refill loop.

**Esc → Player → First-person clipping protection** keeps local sleeves,
hands and equipment visible against nearby surfaces. The normal mode
changes their depth in the existing render. **Detailed first-person
shadows** uses the separate hands camera. Both follow the active player's
eye and lens. Neither mode changes a strike, its timing or its range.
Disabling protection lets the world hide the tool during the same stroke.

The [crouched tool check](../issues/h01-world-controls/README.md#crouched-tool-camera)
uses the local material-contact yard. Its visible survivor vest follows
the interpolated belt and shoulder sockets. The camera, grip and attack
ray keep their normal placement. This fit is separate from the depth
settings above and the F2 skeleton comparison.

In that standalone encounter use **F9** between swings to compare
[three stationary crouches](../issues/h01-world-controls/README.md#first-person-crouch-comparison).
Use the fitted survivor in first person. Hold Ctrl and look down to
compare the waist, knees and tool return. The choice is local to this encounter.

The [renderer](../addons/player_runtime/first_person_view.gd) accepts
`first_person_parts()` and `first_person_parts_visible()` from a mounted
character with separate arm meshes. The [binding](../addons/player_runtime/first_person_parts.gd)
includes attached items. Swapping the visible mesh refreshes its material.
Third person uses ordinary world depth, including when a shovel enters
the ground. The gameplay ray still decides what a tool can hit.

The standalone [study yard](../addons/addon_character_calibration/yard.study.tscn)
has **Tab** to swap between tools and unlimited samples. This shortcut
does not run in a game world. Read the
[lab controls](../addons/addon_character_calibration/README.md) for the slots.
In the local [grip trial](../issues/h01-world-controls/README.md#supply-grips),
select **5** for dried berries. The right hand holds the edge of the
original tray while the left takes a portion. Use **9** for the 05B
empty hand and **Tab** then **2** to compare the fitted hatchet grip.

### Supply hand checks

Open [yard.tscn](../addons/addon_character_calibration/yard.tscn) with **F6**.
Use **Tab** to switch racks. Compare **6** (manual) and **8** (journal) with
**9** (empty) on the supplies rack. The thumb should brace the front cover,
three fingertips should contact the back, and the little finger should support
the bottom. With **3** (bread), look for the thumb pad braced against the near
crust and compare the angle of the nail during the lift and return.

For the [full review](../issues/h01-world-controls/README.md#held-item-thumb-review)
try **2–5** for food and **1** for water. On the tools rack compare the
hatchet (**2**) and bucket (**7**). Use left click, then right click for a
full bucket with building disabled. These same grips follow the corresponding
inventory items in a world. Yard samples stay in the yard.

The open grips use the bread thumb base on the 05B hand. Choose a matching
`Form` for a new item, register its surface in `CONTACT` or `SAME_CONTACT`,
and include its ID in `REVIEW_GROUPS` in the [replay](../tests/study_supply_grip.gd).
A family pose is a starting point. Verify the pad, nail, supporting fingers
and thumb web against the actual mesh before sharing another item's pose.
Only use the hatchet fist when the thumb should close over the fingers.

For a new [grip](../addons/addon_character_calibration/anatomy/hand_standard.gd),
keep the stock object. Choose contact points before setting its
[attachment](../addons/addon_character_calibration/anatomy/palm_item.gd).
Review these together in the [replay](../issues/h01-world-controls/README.md#supply-grips).

1. Compare 05B against the unbent survivor. Measure fingertip thickness
   across the finger axis and check the palm outline from wrist to little
   knuckle. Comparing poses with each other can miss a crushed reference.
2. Keep the 05B section widths, joint lengths and texture seams when
   rotating the fingers. Use the fitted axe as the closed-hand reference.
3. Check contact against the intended surfaces and sightlines. Touching
   the back of a book does not establish support from below.
4. Review the palm, outer edge and back with the item hidden in the
   observer camera. Check the equipped view at rest, in use and on return.
   Switch through an empty slot and check the returning item's material.

### Paired hand standard

Frame first-person actions for a right-handed player. Keep the tool
and leading hand on screen right at rest, through the opening movement
and on return. Let the working edge cross the sight for contact and
follow-through. For a two-handed pickaxe, the right hand leads near
the head and the left braces the butt. Check the actual camera view
at rest and as each action starts. A right-hand attachment alone can
still put the entire working end on screen left.

Use the unbent [survivor](../authoring/lab_survivor/README.md) for volume,
current 05B for empty-hand posture and the fitted axe for a closed grip.
Author the pair once in the fitted GLB. Keep the right palm, thumb,
index, seam positions and both skin charts together. Reflect the finished
mesh in wrist space with matching UVs, material and flex weights. Wrist
motion, individual finger bends and contacts can differ by task.
[SurvivorHands](../addons/addon_character_calibration/anatomy/survivor_hands.gd)
selects the published pair. Only comparison fixtures rebuild the earlier pair. Keep new geometry
out of that code and out of individual item scripts. A generated resource
must identify the GLB it came from. Rebuild stale resources from that
file. Never repair a cached mesh at startup.

Use the [current review](../issues/h01-world-controls/README.md#left-hand-support)
for both empty and loaded poses. The yard has no hand version selector.
Use the embedded unbent construction mesh as the reference for dimensions
and attachment points. The [fitted GLB](../authoring/lab_survivor/README.md#fitted-survivor-source)
opens on 05B by default. Its editable power grip resamples the original
index and its fitted packet keeps the exact wrist-local reference.
The authoring file includes both camera-relative and full-body actions.
For foreground inspection use the embedded FirstPerson camera with an
FP_ clip at 60 Hz with immutable tracks retained. Keep the two optical wrist nodes independent of the
body skeleton. A second grip solver on these tracks would double the fit.

For any new item read [the current fitted source](../authoring/lab_survivor/README.md#starting-a-new-weapon-grip)
through `fitted.gd`. Check the input geometry and its chart before
applying a pose. Derive the chart per hand from the pose. PowerGrip
and Slide both use the shaft layout. Cup and Relaxed use the open
layout. Measure the actual web and grip contacts in wrist space. Never
carry a vertex number or a socket offset from one layout to the other.
Compare both posed hands to their own inputs in the final camera.
The [shared thumb and wrist review](../issues/h01-world-controls/README.md#shared-thumb-wrist-and-forearm)
separates shape, material and seating. Measure the thumb web and the
pad individually. Keep the nail and distal section together through
the final hinge. If the nail faces away, change the grip or approach
of the arm. Keep skin, forearm shape and thumb thickness in the GLB.
A clean pair of hands still requires a contact check against each
other as well as against the tool.

1. Run `py -3 -B authoring/lab_survivor/check_hands.py` from TerraForest.
   That check covers the unbent construction. Verify the current poses
   separately with [the active hand checks](../authoring/survivor_controls/README.md#publishing-an-authored-hand-change).
   For the construction, reflect local X once,
   reverse triangle winding, reflect normals and preserve atlas and flex
   weights. Keep the 921-vertex base and five 241-vertex chains in order.
   [Reference lengths and pad thicknesses](../authoring/lab_survivor/check_hands.py)
   measure the centreline from first free ring to tip and the narrowest
   opposite chord across ring 11 (zero-based) perpendicular to the local
   axis. The 0.30 mm tolerance is specific to this source. Review deliberate
   changes against the old model before updating measurements. A matching
   defect on both sides can pass a mirror comparison.
2. Bend whole sections about joint centres. Rotate normals with the skin.
   Check for collapsed pads, pinched webs, sudden changes of taper, reversed
   joints, surface crossings and nails wrapping onto the palm. Measure
   each posed digit against its own source. Document intentional sculpting
   separately. Map the rebuilt right index by landmarks, since additional
   rings and split UVs shift vertex offsets. Copy each split vertex from
   its source at both ends of a gesture and preserve equal shader flex,
   or the nail and thumb seams can open during the blend.
3. Use the [paired proof](../issues/h01-world-controls/README.md#paired-hand-review).
   Inspect back (knuckle cascade and nails), palm (webs and thumb opening),
   thumb edge (saddle), little edge (wrist taper and pad thickness), then
   fingertips (curl, gaps and collisions). Compare at the same scale.
   Check the eye view separately. Review a neutral material when shading
   hides the outline.
4. Repeat with the object visible and hidden, through reach, contact, release
   and return. Include the supporting hand under the bucket and during
   food transfer. Verify that empty hands return unchanged. Record side,
   pose, angle and failed measurement when rejecting a result. Passing the
   source check alone cannot certify deformation or contact.

### Calibration yard arm camera

The [Working trial](../issues/h01-world-controls/README.md#camera-relative-hands)
solves the complete raised arm chain in camera space with a single
standing reference. Both visibility modes share this behavior. Pass the
real lens transform to the final arm placement once. Use the actual
shoulder positions for the vest, full-body presentation and traversal.
Keep pitch and crouch amounts out of grip reach, wrist flexion,
elbow guides, sleeve orientation, windup and follow-through. The first-person
view retains breathing, steps, horizontal turn lag and impact recoil.
Hit testing still uses the real eye height, aim and range.

The standalone yard already uses `first_person_parts.gd` with
`first_person_depth.gd` to keep the hands and equipment visible in
front of the trousers. The opt-in [working crouch](../issues/h01-world-controls/README.md#working-crouch-and-pickaxe)
instead reuses the world's detailed-shadow camera and composite.
Only the arm roots and attached meshes enter this viewport. The vest,
pelvis, legs and world keep their ordinary depth. Both lenses use the
same pose, projection and recoil offsets. V restores the original
culling masks and stops the extra viewport in third person.
The yard keeps shadow-only arm and equipment instances on the
body layer during the split pass so the player still casts a full
shadow. These instances follow the same meshes and blend shapes.
Add `--single-pass-arms` to the study command to compare the same
body movement with the previous depth protection.

In this trial, the sliding pick uses the same contact clock and two
hand positions along the handle in both views. The eye pose places
the tip on the sight line. The third-person presentation fits both
arms to a single rigid tool in player space. Only the physics contact
can apply damage. Switching cameras never grants a second hit.

### Shared graphics preference

**Esc → Graphics → Lock vertical field of view (FOV)** optionally holds
the player camera at 61° or a chosen 55°–95°. The [control](PLAYER_UI.md#lock-the-field-of-view)
stores `lock_fov` and `fixed_fov` under `[camera]` in `user://player_view.cfg`.
The checkbox starts unchecked. Reset takes the active player's default
from the original camera at setup or the lab scene before it loads user
settings. Reset keeps the lock checked. The host applies the preference on
world entry, player changes and edits. Original keeps weapon motion while
suppressing FOV pulses.
The lock disables the personal FOV field under Player. The wheel still
cycles the belt. The standalone yard keeps its own lens controls.

## One player scene, two hosts

Edit [player_view.tscn](../addons/addon_character_calibration/player_view.tscn)
and [its script](../addons/addon_character_calibration/player_view.gd) to
develop the lab character. Run [yard.tscn](../addons/addon_character_calibration/yard.tscn)
with F6 for the course. Both the yard and a TerraForest world instantiate
that same component. It owns [H01](../addons/addon_character_calibration/mannequin.gd),
the [motor](../addons/addon_character_calibration/motor.gd), stance, foot
and H01 wall probes, arm solve, [interpolation](../addons/addon_character_calibration/presentation.gd),
eye camera, first/third person and look sensitivity. The world does not
instantiate the yard, fixtures, bench, instruments or another HUD. The
Windows preset includes the player component and excludes the course.

Press **Alt + 7** with the belt in the [standalone yard](../addons/addon_character_calibration/README.md#try-the-cottage-steps)
to exercise unmarked stairs, a high step and a low ceiling. **T** restarts
the run and **M** toggles the movement meter. These controls belong to
the course. The shared player motor also handles the real cottage prefab.

The [yard stations](../addons/addon_character_calibration/README.md#try-the-new-stations)
on **Alt + 8**, **Alt + 9** and **Alt + 0** exercise the same climb, swim and item attachment
code as the world. The host passes a ladder source and pose lookup,
chest depth and vertical input to `configure_traversal`. It passes the
selected item ID and mesh to `hold_item`. World selections use the active
item provider or existing pickup batches, including the shared bucket and
generic packed fallback. The rack loads the same seven models through
`item_models.gd`. The basic grip uses a compact display scale.

Both hosts read the same scene defaults and `user://character_calibration.cfg`.
Changes to hand state, lens, eye target, perspective, interpolation and jump
grace are saved from the actual controls. Personal settings take precedence
over scene defaults on later mounts. The yard alone can select the native
comparison motor. In TerraForest, Lab always uses its standalone solver.
The existing world body supplies collisions and position. Only one motor
integrates it. The host checks terrain and building readiness, bounds and
save ownership. H01 respects the world's collision mask. The yard's special
stair surfaces remain part of the yard. In a world, the motor checks the
actual step top, headroom and path of the capsule. No extra geometry
enters an existing save.

The original tool rig remains allocated for the existing item and combat
interfaces. Lab hides the whole rig, disables its processing and prevents
hidden attacks. When a character supplies `action_presenter()`, the
tool view forwards the selected item, receives a contact once per swing
identity and routes completion or cancellation to the action owner.
The character never edits a block, inventory or resource itself. Switching
off cancels the presenter, releases H01, restores native contacts,
the previous camera mode, the rig and its controls. The existing HUD
keeps its own hints and interaction prompts. World entry fly-in and player feel controls
belong to Original. During prediction the network controller owns the
capsule and camera. The selected survivor keeps the same hands and action
presenter without a local motor. Leaving restores local control. Switching
during a vehicle ride, network session or editor camera is unavailable.

## Multiplayer firearms

Select the player before joining. The carbine (7), Ranger (8) and PX9 (9)
stay on the selected body through draw, locomotion, shot, reload and
holster. Survivor uses one [firearm presenter](../addons/addon_character_calibration/anatomy/firearm.gd)
in the prediction view and on peers. Its item clock owns the visible
magazine and the two hand targets. Replication still sends the original
equipment and action messages. Animation events do not apply damage or
transfer rounds. Each viewer's explicit Original selection keeps the
legacy presentation on that viewer.

[Rebuild and verify weapon motion](../authoring/survivor_controls/README.md#multiplayer-weapon-motion)
after editing the source clips. The [asset pipeline](ASSET_PIPELINE.md#default-activation) binds
KORVEN and VORAN to those same actions for Survivor. Each viewer chooses
the presentation locally. Original keeps its existing character rig.

## Adding or retiring a base

The existing [runtime host](../addons/player_runtime/player_view.gd) and
[selection registry](../addons/player_runtime/view_selection.gd) live in
`player_runtime`. Only the two addon folders above supply player choices.
The trusted ID and label tables keep executable paths out of world saves.
A new player scene can register another ID and label there. The Addons and
Player controls are built from the installed IDs.

* A full base is a Node3D scene. The host checks `can_mount(actor, replacing)`
  and calls `mount(actor, persist, mask)`. The lab temporarily attaches its
  motor script to the existing unscripted CharacterBody3D, retaining its
  RID and capsule. On `unmount()` it removes the script. The host frees the
  scene. Keep owning references to the world outside the component.
* The controller calls `travel` and `speed_bound` for residency, then
  `simulate` and `crouching`. The presentation host uses `look`, `reset_pose`,
  `sample`, `present`, `view`, `look_yaw`, `look_pitch`, `eye_actual` and
  `jump_requested`. A scene receives a mouse delta and movement requests.
  The host keeps raw input, action dispatch, HUD text and UI focus. A
  scene may describe preferences through `player_options()` and accept
  validated changes through `set_player_option(value, key)`. TerraForest
  builds the controls and removes them on a switch.
  A scene with its own camera implements `set_fov_override(degrees)`
  to apply a fixed angle and restore its own lens when passed zero. It
  supplies `default_fov()` for the Graphics reset control.
  Original is a script adapter for the existing native player and R11
  equipment. [ViewProvider](../addons/player_runtime/view_provider.gd)
  exposes its camera and equipment callbacks.
* A character may return an [action presenter](../addons/addon_character_calibration/anatomy/world_actions.gd)
  from `action_presenter()`. [Tool view](../addons/player_runtime/tool_view.gd)
  binds its contact, finish and item-use signals to the existing host.
  The character advances the visible action in `present(alpha, delta)`.
  Report contact once with the starting identity, even if a long frame
  crosses the impact time. Cancel before replacing the slot or model.
  The host validates the slot, session, reach and target at contact. Only
  the world can damage, grant, spend, place or transfer water. Without a
  presenter a mounted scene keeps the original action restrictions.

* For a new visual using the existing lab motor, set `player_visual_scene`
  to a Node3D that implements `apply_calibration_pose(sample)`. H01 remains
  the lab's dimensional reference. No extra player addon is needed.
* Missing or retired saved choices resolve to Survivor with a notice.
  If Survivor is unavailable, select Original explicitly to launch it.
  Startup otherwise stops before save initialization. Use `--player-view=original` or
  `--player-view=lab` as strict, temporary user arguments. The earlier
  `calibrated` ID is an alias for Lab. Temporary, offscreen and read-only
  sessions do not store the selection or calibration preferences.

## Planned deprecations

The Addons page lists the Original human view, the PX9 pistol and
Zombie R4 under **Planned deprecations**. The human view keeps its
existing restore action, and the pistol keeps its trial settings.
The [repository register](DEPRECATIONS.md) also tracks Ranger rifle
presentation and art migrations outside the player menu.
[Zombie A](ZOMBIE_A_WORLD.md) is the world default. Select **Zombie R4**
in the Dev Spawner to spawn a legacy resident. The player view selection
does not change either zombie.

1. Review the current H01 grip, climbing and swimming on authored equipment,
   player-built ladders and lake shores. Keep gameplay input, inventory
   and effects under host control.
2. The independent [Clyoan switch](../addons/addon_clyoan_weapons/README.md)
   now defaults to VORAN and KORVEN for Survivor first person. Preserve
   Original and the opt-out. Before removing either fallback check equip,
   fire, reload, interaction, item drops and restoration on all remaining
   camera, character and multiplayer paths.
3. Keep the two zombie profiles independent of the player toggle and
   verify both when changing population storage or multiplayer playback.

## Verification

Run the following inside TerraForest. The comparison opens an existing
snapshot with saves and derived cache disabled. Use `--view-review` for
world captures and `--yard-review` for the standalone stair station.
Checks use private desktops and the
[receipt lifecycle](DEVELOPMENT_RETENTION.md). Check IDs below are the
time portion of `reports/checks/20261221T<time>Z/run.json`.

```powershell
py -3 -B tools/run_godot_check.py player_view_selection --headless --require "VIEW_SELECTION failures=0"
py -3 -B tools/run_godot_check.py character_calibration --headless --require "CALIBRATION failures=0"
py -3 -B tools/run_godot_check.py player_feel_trial --headless --require "PLAYER_FEEL_TRIAL failures=0"
py -3 -B tools/run_godot_check.py player_view_compare --isolated-render --timeout 150 --require "VIEW_COMPARE failures=0" -- --compare-slot=Island_1703_720fdf74 --view-review
py -3 -B tools/run_godot_check.py player_view_compare --isolated-render --timeout 150 --require "VIEW_COMPARE failures=0" -- --compare-slot=Island_1703_720fdf74 --player-view=lab
py -3 -B tools/run_godot_check.py player_presentation --headless --require "PASS "
py -3 -B tools/run_godot_check.py px9_world --headless --timeout 150 --require "failures=0"
py -3 -B tools/run_godot_check.py universal_item_drop --headless --require "failures=0"
py -3 -B tools/run_godot_check.py physical_item_drops --headless --require "failures=0"
py -3 -B tools/run_godot_check.py drop_key_standard --isolated-render --timeout 150 --require "failures=0" -- --no-captures
```

Godot 4.7.2 Steam, private Windows desktop, Vulkan Forward+, RTX 4050 Laptop.
Base revision `704fdda4`, with three pre-existing PX9 import edits.
Island 1703 SHA-256 was
`dfcdddb55f5c6a9533b09ce658ce2e032e5a51b93c155790d994fee1386d187b`.

* `170142362326` verified selection, configuration preservation and common
  lab settings. `170157909778` verified the Original response.
  `170207519272` checked six stations, both yard motor choices, 2,485 H01
  vertices, standing and crouched eyes and both wrist targets.
  `170219925820` exercised existing multiplayer presentation.
* `165602637253` exposed a physics callback running before mount, a locked
  self-free during unmount and a disabled collision space in the test.
  The host now controls processing and frees the retired component after
  unmount. `165709935704` showed that freezing terrain also removed the
  floor. Live movement checks now run after restoring world processing.
  `165842563845` passed the Original → H01 → Original round trip and a
  standalone jump and landing. A compiler pass with 1,968 compiled scripts
  was rejected when a test input changed during compilation.
* With each addon physically absent in turn, `170318914835` loaded the lab
  alone and completed the jump. `170409379612` loaded Original alone. Both
  addon folders were restored before the rendered checks.
* `170512820489` ran Lab → Original → Lab. `170709274886` ran Original →
  Lab → Original. Both used the Addons and Player controls and checked
  camera ownership, inactive R11 attacks, H01 hands, third person, restored
  pickaxe attacks, pose, inventory, progression and source file integrity.
  They also checked a live jump, landing and network driver bind and close
  without starting a network session. The three review images in each
  receipt show the control, Original and H01. Add `--view-review` to
  the lab command to repeat the image capture.
* `170758673066` passed 55 PX9 world checks with Original. The universal
  drop check `171008862776` passed 1,280 assertions, physical drops
  `171021472582` passed 197 and the isolated G key check `171034971012`
  passed 33. All runner receipts reported private desktops.
* The first [protected compilation after the switch tests](../reports/project_script_compilation/ebad7c28b0cb4623d790b44b71b937c2610e79fee485fad6bc16b8888138ddbb/run.json)
  passed for 1,968 of 1,968 scripts with unchanged inputs. The startup
  index check, 64 launcher and retention tests and three launch policy
  tests passed.

### Vertical FOV checks

```powershell
py -3 -B tools/run_godot_check.py player_view_compare --isolated-render --timeout 150 --require "VIEW_COMPARE failures=0" -- --compare-slot=Island_1703_720fdf74 --compare-fov --view-review
```

The optional FOV replay runs the 48,000-sample and 120-frame workloads
below for Original and H01, at 75° and 61° each. It uses the project
defaults in the read-only test. With both flags the three images show
Graphics and both 61° cameras. The graphics preference test
`172449859247` exercised saving, reopening, temporary overrides and
preserving unrelated camera preferences. The yard `172940444419` and
Original player feedback `173004781281` checks passed. The final
[protected compilation](../reports/project_script_compilation/152e16be0b4ba21e4ce614956ae86075c222b701515189f7f39aeac9a20e9ee9/run.json)
compiled all 1,968 scripts with unchanged inputs.

The first two runs used the unchanged camera logic and set the cameras
to 61° directly for the second pass. The lab wheel then moved the lens
to 74°, one step from its own 75° setting. Original still pulsed the
lens on shots. The last two runs used the lock. The initial prototype
`172513582306` reset to 61°. The revised checkbox `172823858557` resets
to the active player's default while retaining the personal lab lens
for unlock. Only the Original 61° hash changed, from 3056661676
to 2606360971, as the fixed lens suppresses the firing pulse.

| Check | Original CPU 75° / 61° | H01 CPU 75° / 61° | Viewport CPU / GPU | Peak private / dedicated GPU bytes |
|---|---:|---:|---:|---:|
| 172102694580 | 515.625 / 531.25 | 2140.625 / 1843.75 | 1948.074 / 4055.130 | 4269346816 / 1493434368 |
| 172315869530 | 546.875 / 546.875 | 1796.875 / 2046.875 | 1827.028 / 3646.281 | 4067778560 / 1491075072 |
| 172513582306 | 1015.625 / 640.625 | 2531.25 / 2343.75 | 2554.348 / 4071.843 | 4302364672 / 1499013120 |
| 172823858557 | 515.625 / 437.5 | 2015.625 / 2046.875 | 1831.780 / 3467.548 | 4173463552 / 1492320256 |

Player CPU columns show thread time per pass in ms. Viewport timings include
all four passes in ms. Peak bytes cover the whole process. Individual
`VIEW_COST` and `VIEW_RENDER` entries include elapsed times, cycles,
net object and static byte changes, static peaks, draws and primitives.
The first prototype's unlocked Original sample retained 1,998,464 bytes
and had five fewer live objects. Other timed samples had zero net
change in objects and bytes. Transient allocation events are unmeasured.

Timing is inconclusive. The tests overlapped a game session, visible
geometry varied and the first prototype exceeded both baseline CPU
totals. The final checkbox run was within or below the baseline ranges.
The new preference remains unchecked by default. Repeat under
idle conditions with matching visible work before making cost claims.

### CPU, render and memory evidence

The [comparison](../tests/player_view_compare.gd) pauses the restored
world and replays 400 sequences of 120 view samples at 1/60 s. Each
sequence requests movement, a turn, one shot and a stop. The timed loop
excludes travel and switching. Hashes cover a separate 120-sample pass.
Rendering is a separate 120-frame viewport total after 24 warm-up draws.
All times below are totals in milliseconds and memory is in bytes.

A and B measured the same earlier R11-only calibrated adapter before
replacing it with H01. They used the former `--player-view=calibrated`
argument. That argument now resolves to the lab. H01 samples the actual
mannequin, contact probes, arm and leg poses and camera interpolation.
It ignores the 400 requests for weapon feedback. Its hash includes the
right hand, camera and FOV. The Original hash includes the tool and FOV.

| Check | Player | Pose hash | Thread CPU / elapsed | Cycles | Net objects / static bytes | Peak static bytes |
|---|---|---:|---:|---:|---:|---:|
| 164236298333 | Prior R11 adapter A | 3509648369 | 390.625 / 388.240 | 950193057 | 0 / 0 | 930277716 |
| 164315764968 | Prior R11 adapter B | 3509648369 | 390.625 / 390.997 | 969187685 | 0 / 0 | 930745068 |
| 170512820489 | Lab | 587018041 | 1609.375 / 1671.083 | 4115982489 | 0 / 0 | 929593975 |
| 170709274886 | Original | 3919875657 | 468.750 / 463.579 | 1146540923 | 0 / 0 | 928897868 |

| Check | Render CPU / GPU ms | Draws / primitives | Peak private commit / dedicated GPU bytes |
|---|---:|---:|---:|
| 164236298333 | 428.385 / 877.416 | 400019 / 456851618 | 4062425088 / 1492000768 |
| 164315764968 | 445.563 / 875.320 | 400019 / 456851618 | 4208336896 / 1492254720 |
| 170512820489 | 524.870 / 863.919 | 399899 / 456240698 | 4242321408 / 1492320256 |
| 170709274886 | 430.824 / 895.955 | 398725 / 458059842 | 4240084992 / 1495797760 |

Original matched the pre-extraction pose hash and fell within the earlier
CPU range below. Lab took about 33.5 µs per view update and Original took
9.8 µs. The additional mannequin work and different visible geometry
prevent an equivalent-work comparison. Restored poses and rendering
work varied. Zero net changes do not quantify allocation events. The
results leave frame stability and total cost during travel open. Original
was the default at the time of this trial. The current selection and
legacy fallback are described at the top of this page.

### Earlier R11 experiment

These measurements predate H01 integration. In this table Calibrated
means the retired R11 adapter. Unchanged A and B measured TerraForest
before the Original extraction using the same 48,000-sample sequence.

| Check | Version | Pose hash | Thread CPU / elapsed | Cycles | Net objects / static bytes | Peak static bytes |
|---|---|---:|---:|---:|---:|---:|
| 161036692709 | Unchanged A | 3919875657 | 421.875 / 420.288 | 1032280464 | 0 / 0 | 930227866 |
| 161139514723 | Unchanged B | 3919875657 | 500 / 502.304 | 1230962463 | −5 / 1137080 | 909083080 |
| 162256567158 | Original alone | 3919875657 | 406.250 / 419.837 | 1024748279 | 0 / 0 | 927482816 |
| 162108120514 | Calibrated alone | 3509648369 | 390.625 / 406.394 | 984411503 | −5 / 1704576 | 913301409 |
| 162615004991 | Both, Original | 3919875657 | 562.500 / 558.539 | 1386089830 | 0 / 1267244 | 912320379 |
| 162716952155 | Both, Calibrated | 3509648369 | 406.250 / 409.223 | 1015476226 | 0 / 1896344 | 938391202 |

| Check | Render CPU / GPU ms | Draws / primitives | Peak private commit / dedicated GPU bytes |
|---|---:|---:|---:|
| 161036692709 | 505.047 / 821.466 | 400394 / 434974928 | 4205228032 / 1510170624 |
| 161139514723 | 487.113 / 826.190 | 392965 / 455772730 | 4194668544 / 1520242688 |
| 162256567158 | 489.423 / 834.450 | 397466 / 456795528 | 4210962432 / 1510170624 |
| 162108120514 | 477.902 / 807.306 | 392696 / 455767876 | 4202500096 / 1520402432 |
| 162615004991 | 435.879 / 888.866 | 394405 / 455807290 | 4205649920 / 1502466048 |
| 162716952155 | 436.101 / 884.664 | 400224 / 456856088 | 4228259840 / 1495801856 |

**Inconclusive for cost.** Original reproduced the baseline output. One
integrated Original CPU result exceeded both baselines. Both final GPU
totals were higher. Restored positions differed between some runs and
draw counts varied. Process-wide net changes cannot measure transient
allocations. The timed loop excludes switching, the interaction update
and live travel. Earlier round trips `161607774117` and `161653041971`
used an intermediate adapter. They remain available for diagnosis.

Earlier failures remain recorded. Storage rejected the generic reservation
(`160813677504`). The fixture now declares bounded output. The first
sandboxed restore lacked certificate and water data access (`160956545775`).
The approved protected run succeeded. An inferred type prevented startup
(`161516463874`, stopped and corrected). A check compared the transform
origin instead of the rotated wrist (`161946842902`, corrected and rerun).

### Before promotion or a commit

* Repeat alternating comparisons at matching settled poses, with the
  same visible work and clocks. Compare the shared H01 scene in both
  hosts. Measure allocation events, switching, motor and collision work,
  interaction cost and frame intervals during travel, stairs and combat.
  Follow [frame headroom](FRAME_HEADROOM.md).
* Exercise clean editor imports, missing-provider browser recovery and
  each installed combination in an admitted export. Godot warned about
  the existing raw `general_world.png` load during restore. The regenerated
  startup index also incorporates previously stale entries.
* Playtest moving hands, sight lines, crouching and low ceilings, test
  tool restoration in combat, and compare moving clients and authority
  in live multiplayer. Network prediction currently requires Original.
