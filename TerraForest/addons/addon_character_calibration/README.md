# Character calibration lab

Open [yard.tscn](yard.tscn) in the TerraForest editor and press **F6** to
play the scene. The yard and **Esc → Addons → Survivor** use
the same [player scene](player_view.tscn). Change the character, motor or
view there to update both. The yard contains the course, meter and bench.
The Windows preset excludes those fixtures and includes the player.

Press **F1** in either standalone yard for [Zombie A](infected/README.md).
The encounter starts in the open lane facing the infected civilian.
Watch him turn into the approach, then sidestep his swipe. A can finish
the swing through a single punch. Land two quick punches to the head
or use the hatchet to stagger him. Two punches to the same leg or one
chop injure it. A second leg injury brings him down. Stay clear
of his head as he drags himself within ankle-biting range. The HUD
reports distance, state, your lab health and his. Press **T** to reset
or **F1** to go back to your station. Visiting another station also ends
the encounter. **Esc** pauses both actors.

| While Zombie A is active | Effect |
|---|---|
| F, then left click with empty hands | Raise hands if lowered, aim at A and punch within 1.40 m |
| F4 between movements | Cycle [first-person handling](infected/README.md#first-person-handling) through A Responsive, B Grounded, C Heavy and Original |
| F5 in the F1 encounter | Toggle [Zombie A's voice](infected/README.md#zombie-a-vocals). T restarts the exchange with the current setting |
| Right click in A, B or C | With hands raised and empty, use the right palm to shove A in the chest during his windup |
| 1–6, then left click with the tool belt | Strike within 1.81 m. Damaging blows and punches spray blood. Slot 2 in [B Grounded](infected/README.md#one-handed-hatchet) adds the dedicated hatchet stroke and a stained edge |
| U / O / Backspace | Apply a light hit / stagger / fatal hit at any distance |
| `[` / `]` | Injure his left / right leg. The second leg hit causes a fall |
| `,` / `.` | Disable his left / right arm. Try it before the fall |
| V / H | Switch perspective / hide or show the lab readout |

Use the survivor for melee. Try a straight to the head, then swing
the hatchet low or across one shoulder. Sidestep through the windup
to change the angle. A fatal hit transfers momentum to a jointed body.
Reach it again with the hatchet to move it. The remote reaction keys
work with either player model. Compare Backspace during a chase with
Backspace during a crawl. Neither combatant loses inventory or health
in a saved world.

Watch his right shoulder for a swipe. Both hands coming up together
signal a grab. Back away before he bites, or strike him during the catch.
You always keep control of movement. A swipe costs 22 lab HP, a bite from
a grab costs 36 and an ankle bite costs 16. His pace and windup vary
between rounds. Use the same keys in
either yard. For attended play, passing `-- --zombie-a` opens directly in
the encounter. Add `--grounded-voice` to start paused in first person
with empty hands, B Grounded and vocals on. Click to begin. This preset
only applies to the attended session. Add `--pickaxe` to those two
arguments to start at the [granite sample](infected/README.md#two-handed-pickaxe)
with slot 1 equipped, Heave selected and the F8 sliding grip active.
Swing into clear air to try the [shorter downswing and follow-through](../../issues/h01-world-controls/README.md#pickaxe-downswing).
Break the stone with two left clicks, then press
**T** to face Zombie A with the same right-handed grip.
For the [shared contact trial](infected/README.md#material-contacts), use
`-- --zombie-a --grounded-voice --material-contact`. Try empty hands and
the whole melee rack on the granite and standing log. Tap left mouse
for one swing or hold to repeat after recovery. Aim down at the fallen
body to check physical impacts. This trial starts paused with F8 active.
It leaves the pickaxe-only comparison available.
For [swing comparisons](infected/README.md#melee-swing-candidates) use
**F6** to cycle Heave, Overhead and Original. **F7** switches
between a lab-only long axe and the hatchet. Use **F8** to try
the [sliding grip](infected/README.md#sliding-grip) on **1** or the
long axe. Compare **2** hatchet and **6** torch with **F6** independently.
Add `--hand-tools` to `--zombie-a --grounded-voice` to start paused
on the hatchet with Heave selected and the sliding grip ready on both
long tools. The torch starts on Heave and remembers its own F6 selection
during the trial. The `--pickaxe` preset takes precedence when supplied.
Add `--zombie-low` for the previous crouched stance and
damage, `--zombie-light` for the faster opponent or `--zombie-classic`
for the original single-swipe opponent.

Both playable yards and the game use the [packaged survivor](anatomy/presentation.res)
on a fresh lab profile. The selected character, hands, grips and actions follow
the addon through a world switch and **Last World**. An explicit model or
camera preference stays in effect. The prior bake at `survivor.res` is kept
as a control. Only authoring checks select the local build output.
Press **P** to compare the human and the original
H01 mannequin in place. At station **1** the human also stands to the
left of H01 while selected. **V** shows the back of the character and
**F** raises or lowers the hands. Both models use the same eye height,
camera, movement, collision shape and held item.

With the survivor selected in either yard, **F2** compares the current
survivor and the [57-bone rig](../../docs/HUMANOID_RIG.md) on the same
player. Use **V** for third person and **F3** to show the rig through the
clothes. **P** still selects H01. The comparison is local to this lab visit.
The current survivor remains the default. The first switch builds the skin.
Try switching while crouch-walking, sprinting, jumping, climbing the steps
or carrying a tool. The rig drives third-person movement, including ladders
and swimming. Existing gestures and grips follow the moving skeleton.
First person retains the established 05B hands and camera.

To try the [hatchet carry](../../issues/h01-world-controls/README.md#hatchet-carry),
open [yard.study.tscn](yard.study.tscn) with **F6**. Choose the human
with **P**, first person with **V** and raised hands with **F** if needed.
**2** equips the existing TerraForest hatchet. On the forest trail
(**Alt + 4**), walk with **W**, hold **Shift** to sprint and release both
to see the wrist settle. Look down at the yard tiles to inspect the thumb.
Look along the handle to see where the four fingertips meet the palm
and how the thumb crosses the index and middle fingers.
Press **8** for empty hands, then **2** to check the grip again.
The [palm-first grip](../../issues/h01-world-controls/README.md#palm-first-hatchet-grip)
applies automatically to the study human in slot **2**. The shaft seats
against the palm below the thumb web. The fingers keep their 05B lengths
and curl around the existing oval handle. Compare the
[thumb base and palm](../../issues/h01-world-controls/README.md#thumb-base-and-palm)
from the side and in first person. For the recorded
comparison use a 77° vertical FOV, 1.65 m eye height and **H** to hide
the belt and readout. The grip is awaiting visual review.

The study yard mounts the TerraForest belt when the HUD and native
inventory are installed. **1–0** or the **wheel** selects a slot.
**8**, **9** and **0** give empty hands. **Y** still cycles the rack.
Hold **Alt** for station numbers and wheel FOV adjustment while the
belt is installed. **H** hides the readout and belt. The rack inventory
lasts only for the session. The regular yard keeps the shortcuts below.

The [study survivor](anatomy/survivor_hands.gd) starts with
[05B empty hands](../../issues/h01-world-controls/README.md#05b-empty-hands),
the rebuilt index and the [corrected thumb](../../issues/h01-world-controls/README.md#thumb-texture).
Use **F** if the hands are lowered. The [paired hand standard](../../docs/PLAYER_VIEWS.md#paired-hand-standard)
applies the right hand's palm, thumb and finger fit to both sides.
The same palm texture follows the left hand through bucket support
and food transfer. Only the right hand grips the hatchet. Its thumb
crosses the curled fingers while the left hand stays relaxed.
Lowering the hatchet keeps the fingers around the handle. Third person
aligns the grip with the world-space forearm. Swimming and climbing
still stow the tool.

Use **Esc → Addons → Survivor** to enable
[world hand actions](../../docs/PLAYER_VIEWS.md#world-hand-actions).
The world keeps its own belt and controls. Choose Original by turning the
lab off. The addon switch is sufficient for the current 05B hands, fitted
grips, punch, swings and item gestures.

Try the [shared tool poses](../../issues/h01-world-controls/README.md#shared-tool-poses)
with the study human in first person and hands raised. Start with **2**
and **left-click** once. The hatchet draws back, cuts across the reticle
and returns to the current walking or standing pose.

Approach the side of a block and repeat the swing. With the TerraForest
renderer installed, both yards draw the study survivor's local arms and
attached tool with foreground depth. The same stroke plays next to the
block and in open space. In third person, the blade can enter the surface
during follow-through. The stationary comparison model uses world depth.

In [yard.study.tscn](yard.study.tscn), use **V** to see the
[third-person actions](../../issues/h01-world-controls/README.md#third-person-actions).
The survivor can start with lowered hands and will return to that stance.
Try the same clicks while standing, walking or holding **Ctrl**. A change
of view, model or tool interrupts the motion. If the chase camera has
pulled in against a wall, move clear before starting a new action.

| Study belt | Action |
|---|---|
| **1** pickaxe, **2** hatchet, **3** hammer, **5** shovel, **6** torch | Left-click to swing. All use the fitted hatchet hand and the selected tool's timing. |
| **4** assembly tool | Left-click for a short working tap. |
| **7** bucket | Left-click to scoop. When the level rises and settles, click again to pour. Right-click also pours away from the building bench. The left palm supports the pail. |
| **8**, **9**, **0** empty | Hold **L** to point. Release to relax. Left-click to punch. |
| **Alt + 6** building bench | Right-click to place. In first person the tool briefly lowers. In third person the free hand points while the other hand keeps the tool. |

**Tab** swaps the study belt between tools and supplies and remembers
the selected slot on each. Select a supply, then **left-click** in either
view. The rack lets you repeat gestures without changing a saved inventory.

| Study supplies | Action |
|---|---|
| **1** water bottle | Raise the spout and tip the bottle |
| **2** apple, **3** bread | Lift a bite in the right hand |
| **4** beans, **5** dried berries | Take a portion with the left thumb and index finger |
| **6** manual, **7** letter, **8** journal | Read with both hands |
| **9**, **0** empty | Punch or point |

To inspect the [supply grips](../../issues/h01-world-controls/README.md#supply-grips),
use **Tab**, then **5**. The thumb and first two fingers hold the
original tray at one corner. Left-click to take a berry, then
try **4** for a cylindrical grip and **7** for a thin edge. Press **V**
to repeat in third person. These fits are local to the study survivor.

These are yard rehearsals. Swings cause no damage and the bucket moves
no water. The bench still places real test blocks. Changing slots cancels
the current action. The normal game's controls and HUD are unchanged.

Try the [right straight](../../issues/h01-world-controls/README.md#right-straight)
in this study yard. **Left-click** once with raised empty hands in first
person. Use **Y** to cycle back to empty hands if carrying a sample.
At the study bench (**Alt + 6** with the belt), **right-click** places a block, **Delete**
removes the targeted block and **Z** undoes an edit. Left-click still
punches when aiming at a block. This motion preview deals no damage.

Open [anatomy/studio.tscn](anatomy/studio.tscn) with **F6** for the
[uncapped skeletal human](../../issues/h01-world-controls/README.md#anatomy-and-skeleton).
Press **W** to start or stop the [textured walk](../../issues/h01-world-controls/README.md#textured-walk)
on the refined arms. **C** switches between the full outfit and the
shoulder close-up. Turn with Left and Right. **R** returns to standing
and **T** extends the arms. The moving marks show the lab's 1.4 m/s pace.
These are local studio poses only. Press **1** to restore the earlier
dressed figure or **5** for the neutral upper body.

Press **U** in the studio to watch the [uncapped survivor look around](../../issues/h01-world-controls/README.md#upper-torso-gaze)
in perspective. Turn the camera with Left and Right while the motion
continues. Press **U** again for the still portrait or **1** to exit.

Press **S** in the studio for the [restored survivor](../../issues/h01-world-controls/README.md#survivor-facial-identity).
The uncapped head opens in perspective. Press **I** in the textured
view to glance, blink and return to rest. **S** compares the restoration
with the previous sculpt at the same angle.

Press **H** for the [refined face](../../issues/h01-world-controls/README.md#perspective-face-refinement).
Press **H** again to compare it with the previous rebuild at the same angle.
**F** opens the [earlier comparison](../../issues/h01-world-controls/README.md#face-and-camera-comparison)
and switches between that rebuild and the original jaw study.
Use **G** for neutral grey or skin, **O** for orthographic or perspective
and Left and Right to turn. **1** restores the original studio view.
These controls apply only in the fitting studio.

For [jaw and forearm close-ups](../../issues/h01-world-controls/README.md#jaw-neck-and-forearms),
start the studio with **F6**, then press **J**. The fitted character
uses the narrower shoulders and relaxed posture. Press **N** for the
neck, **E** for an elbow, **L** to change arms and **W** to walk.
Use Left and Right to turn. Press **J** again in a fitted view to
switch between the earlier and rebuilt surfaces without restarting
the stride. **C** returns to the whole body from either close-up.

For [relaxed posture](../../issues/h01-world-controls/README.md#relaxed-posture),
press **P** from the opening view to see the fitted figure with the
narrower shoulders. Press **W** to walk. In the fitted views **P**
switches between earlier and relaxed posture at the current stride
and angle. Turn with Left and Right and use **C** for a closer look.

For the [revised shoulders in motion](../../issues/h01-world-controls/README.md#shoulders-in-motion),
press **B** from the opening view, then **W** to walk and **C** for
the upper body. In the fitted outfit or grey views **B** switches
proportions at the current angle and stride. **5** frames the grey
torso and **T** and **R** change the pose. The playable yard and
world character keep their earlier proportions.

Use **T** for the T-pose and **R** for relaxed standing. Up and Down blend
the poses. Left and Right rotate the view. Use **1** for the body, **2**
for the arm, **3** for the isolated hand and **4** for the shoulder.
For the [unclothed grey study](../../issues/h01-world-controls/README.md#grey-upper-body),
use **5** for the torso and both arms, **6** for one shoulder and **7**
for a low view of the [inner armpit](../../issues/h01-world-controls/README.md#inner-armpit-fold).
Press **R** and turn toward the back to inspect the
[relaxed rear fold](../../issues/h01-world-controls/README.md#relaxed-rear-armpit).
In the grey views the [rear light](../../issues/h01-world-controls/README.md#rear-light-at-122-degrees)
casts a shadow so the ribs can block it. Dressed views use their original lighting.
For [closer views](../../issues/h01-world-controls/README.md#upper-arm-and-abdomen),
**8** follows the upper arm, **9** follows the elbow and **0** centres
the abdomen. **D** follows the [deltoid](../../issues/h01-world-controls/README.md#shoulder-to-upper-arm)
and tilts the side view above the outstretched arm in T-pose. Rotate
past 90° for the [deltoid and triceps comparison](../../issues/h01-world-controls/README.md#deltoid-and-triceps).
Use **L** and the left and right arrows to inspect the
[rear fold and arm contours](../../issues/h01-world-controls/README.md#posterior-axillary-fold)
from behind. The study ends at the neck and waist.
Return to **1** to compare the clothed survivor.
See the [underarm and finger close-ups](../../issues/h01-world-controls/README.md#underarms-and-finger-bases)
and [earlier pose comparisons](../../issues/h01-world-controls/README.md#shoulder-and-hand-fit).
**L** switches sides. **Space** curls
or opens the fingers. These controls belong to the fitting studio.

At station **1** in [yard.study.tscn](yard.study.tscn), **K** cycles the
reference beside H01 through relaxed, T-pose and the earlier display.
The reference and player share the packaged model. **P** changes the playable
model. Both yard scenes use this survivor for the station **1** comparison
and for the [revised face and workwear](../../authoring/lab_survivor/README.md#survivor-shape-and-workwear).
For the
[revised elbows, rolled sleeves and walking swing](../../issues/h01-world-controls/README.md#survivor-arms),
lower the hands with **F** and use **V** to walk in third person.
The [underarm and finger close-ups](../../issues/h01-world-controls/README.md#underarms-and-relaxed-fingers)
compare the empty-handed stance and walk against the previous study.
The [thumb and shoulder close-ups](../../issues/h01-world-controls/README.md#thumb-web-and-shoulder-plaid)
use the same walk with a reshaped thumb web and a fitted plaid sleeve.
The [lower body review](../../issues/h01-world-controls/README.md#pelvis-trousers-and-boots)
shows the continuous trousers and articulated boots from six angles.
The [knee close-ups](../../issues/h01-world-controls/README.md#knee-folds-in-motion)
compare the folds while walking, crouching and climbing the second flight at **3**.
The [crouch and stair close-ups](../../issues/h01-world-controls/README.md#crouch-and-stair-contact)
show the seat and boots in the local human study. In `yard.study.tscn`,
use **Ctrl** to squat and walk straight up and down the right flight at **3**.
The [walking study](../../issues/h01-world-controls/README.md#survivor-walking-pace)
uses a 1.4 m/s human walk and follows the height and depth of the yard steps.
Use **F6** on `yard.study.tscn`, **P** for the human and **V** for third
person. Lower the hands with **F** and use the right flight at **3**.
The [crouch and stair balance study](../../issues/h01-world-controls/README.md#crouch-and-stair-balance)
folds the trousers at the hips and times the weight shift to the planted
boot. It reads the local trouser shader when the study human is selected.
Uncheck **Study Gait** in the study scene for the [previous 5.5 m/s walk](../../issues/h01-world-controls/README.md#normal-speed-full-body-review).
The cap is omitted in the studio replays only.

For the [third-person crouch study](../../issues/h01-world-controls/README.md#third-person-crouch),
run `yard.study.tscn` with **Study Gait** enabled and the study survivor
selected. Use **V** for third person and hold **Ctrl**. Check the stance
with empty hands on **8** and with the hatchet on **2**. Take a few short
steps, reverse, release movement while staying low, then stand. **F**
lowers the arms. The study leaves the motor and camera settings alone.

Approach the survivor at station **1** and step to either side. His
eyes follow you within a limited angle, with short glances and blinks.
The playable survivor uses the same eyes in third person. In first
person the eyeballs are hidden and blinking leaves the camera clear.

In a world, select **Esc → Player → Human survivor (off for H01)** while
using the lab addon. The choice is shared with the yard. A custom visual
scene takes precedence. [Model source and rebuild instructions](../../authoring/lab_survivor/README.md)
and [render comparisons](../../issues/h01-world-controls/README.md#playable-survivor)
are available for development.

In TerraForest the world owns the toolbelt, HUD and interaction keys.
Use **Esc → Player** for H01 settings and **Esc → Graphics** for the lens
lock. The wheel cycles the belt, **F** toggles the headlamp and **E**
interacts. These course shortcuts apply only in the standalone yard.
When the belt is absent, use station numbers and the wheel without Alt.

| Yard controls | Function |
|---|---|
| P | Swap between the human and H01 without resetting the pose |
| 1 through 0, wheel | Select a toolbelt slot or cycle the belt |
| Tab | Switch between the tool and supply racks |
| Alt + 1 through 6 | Eye level, doorways, stairs, forest, slopes, building bench |
| Alt + 7, T | Load the cottage steps, restart the selected station and clear measurements |
| Alt + 8 | Face the wooden ladder. Hold W to climb, release to hang, use S to descend or Space to jump off |
| Alt + 9 | Swim across the lane. Hold Ctrl to dive, Space to rise or Shift to swim faster |
| Alt + 0, Y | Visit the tool rack, cycle through seven TerraForest items and an empty hand |
| WASD, Shift, Ctrl, Space | Move, sprint, crouch, jump |
| Mouse, Alt + wheel | Look and adjust vertical field of view |
| C, E, [ and ] | Change reference distance, compare eye heights, adjust by 1 cm |
| F, V, M, H | Raise hands, change perspective, measure, show readouts |
| X, G, I | Swing door, toggle continuous stair support, toggle interpolation |
| B, Q, R, right mouse, Delete, Z | Toggle building, choose shape, rotate, place, remove, undo |
| Esc | Pause or resume |

## H01 reference

The [front T-pose](../../issues/h01-world-controls/images/h01-t-pose.jpg)
uses the original H01 shells and materials, with open hands and horizontal
arms. Recreate it from the project directory on an isolated desktop.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --require "CALIBRATION failures=0" -- --yard-review --t-pose
```

The check writes a 2048 × 2048 JPEG named `h01-t-pose.jpg` inside the
receipt directory. The photo uses its own camera and studio lighting.
It leaves the player and the standing yard reference in their usual poses.

## Try the new stations

Start at **Alt + 0** and select an item with **Y**. Visit **Alt + 8** or **Alt + 9** and
walk forward. H01 puts the item away during climbing and swimming and
shows it again on land. The meter includes vertical speed and chest
depth in water. The deck is 3 m high and the lane is 2.30 m deep.

The rack reads TerraForest's existing item models and names. The ladder
uses the existing wooden ladder mesh. Both require the corresponding
TerraForest resources. The pool uses a test surface and ramps. The world
supplies its own water queries, ladder collisions and belt selection.

## Try the cottage steps

Press **Alt + 7** and walk straight ahead through the middle doorway. Walk
backwards to descend. Repeat while sprinting, crouching or stopping
partway up. Four 25 cm steps give a 1 m rise. The entrance is 1 m wide
and 2 m high above the landing. These are plain static boxes built on
the first visit. The yard runs independently of the building addon.

* **Left** has a 32 cm step. Walking should stop at the edge.
* **Right** has a 25 cm step with 1.70 m of clearance above it. Walk
  into the obstacle, then hold **Ctrl** to pass underneath.
* **3** returns to the original two stair flights. **G** switches their
  support mode. Station 7 uses the same boxes in either mode.

**M** toggles the meter. Horizontal speed uses actual travel. Rise is
relative to the starting foot position. Peak vertical travel is the
largest absolute height change in one physics tick. Airborne ticks count
every tick without support, including intentional jumps. Use **T** before
each run. **H** hides the entire readout.

See the [comparison with the actual cottage](../../issues/h01-world-controls/README.md).

## Shared character

Both hosts default to the standalone lab motor. For a comparison in the
yard only, set **Prefer Terraforest Motor** in the Inspector. **J** toggles
the lab motor's 100 ms ledge jump grace period. The player settings for
hands, perspective, eye height, sensitivity, FOV, interpolation, double-tick
smoothing and jump grace share `user://character_calibration.cfg`. In the
world, course and building controls stay out of the player. **G** retains
its regular item drop function. Hosts can supply a `player_visual_scene`
implementing `apply_calibration_pose(sample)`. H01 remains the reference for
measurements even when hidden. Character creation is independent.

See [source and changes](PROVENANCE.md) and [original rights](RIGHTS.md).
The R3 reference used TerraForest revision `76c8f809`, specifically
`demo/controller.gd`, `addons/characters/runtime/human_view.gd`,
`addons/player_runtime/native/movement.cpp`, `addons/structures/README.md`,
`tools/generate_prefabs.py` and `addons/structures/prefabs/doorway_model.tres`.
The original recorder and launcher remain in the supplied archive.
