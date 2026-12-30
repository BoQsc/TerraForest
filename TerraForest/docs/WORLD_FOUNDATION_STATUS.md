## Infected civilian A

The [two-handed axe](../issues/h01-world-controls/README.md#two-handed-axe)
is an opt-in standalone yard trial. The player approved a one-time
lab-only checkpoint and push on 2026-12-28. Investigate the reported
left-hand distortion on both two-handed tools. Check wrist motion and
the wrist-to-forearm transition during the lift, strike and recovery.
Review live chopping, the view switch,
moving targets, range limits and steep cuts. Check matched CPU and GPU
cost, temporary allocations and real weapon clearance before wider use.
World harvesting, axe assets and the saved player setup stay unchanged.

The [camera-relative hands](../issues/h01-world-controls/README.md#camera-relative-hands)
trial keeps first-person posture independent of the stance. On 2026-12-28
the player approved a one-time exception to checkpoint and push the
standalone lab and its dependencies. The ten actions and 32 contacts
passed. GPU time increased in both runs and temporary allocations remain
unmeasured. Repeat the matched render comparison with allocation tracing
and verify live stance transitions, supplies and other player hosts before
any wider activation. Normal world play remains unchanged.

The [working crouch and pickaxe](../issues/h01-world-controls/README.md#working-crouch-and-pickaxe)
is a local yard trial. Verify the stance and full-body swing in live
motion, including moving targets, slopes, changing aim, obstructed
cameras and switches during a strike. Separate the extra render pass
from pose cost and repeat the matched comparison with allocation
tracing before promotion. The F2 rig and world still need independent
verification. Keep ordinary depth protection available.

The [F9 crouch comparison](../issues/h01-world-controls/README.md#first-person-crouch-comparison)
stays local to the standalone material yard. The original pose remains
the default. Review the paired footage and test crouching, standing and
stepping with both tools before choosing a pose. Check the selected pose
against live obstacles, the separate humanoid rig and loaded world timing
before promotion. The stationary replay cannot establish those results.

The [crouched tool camera](../issues/h01-world-controls/README.md#crouched-tool-camera)
trial keeps the visible vest attached in first person in the material-contact
yard. Before wider use, verify the live view during movement, shoulder
and waist proportions, temporary allocations and matched CPU and GPU cost.
The F2 comparison skeleton and normal world remain outside this trial.

[Material contacts](../issues/h01-world-controls/README.md#material-contacts) tracks the opt-in lab trial for bare hands, the tool rack and the long axe. The world and lab use the same work distances and base material damage. The lab adds hold-to-repeat, a separate sound when timber breaks, surface rebound and blood on physical hits after death. Live listening, moving strikes, arm clearance and matched cost including transient allocations still need review before promotion. Preserve the approved F8 checkpoint and world harvesting, wear, repair and digging rules.

[Pickaxe downswing](../issues/h01-world-controls/README.md#pickaxe-downswing) records the approved 38-tick F8 lab checkpoint. The one-time exception covers the pickaxe and its calibration dependencies. Keep it out of world play pending moving and obstructed strikes, matched GPU timing and transient allocation checks.

[Hatchet and pickaxe follow-up](../issues/h01-world-controls/README.md#hatchet-and-pickaxe-follow-up) tracks the new hatchet framing, continuous pick stroke and independent torch choice. The player prefers Heave for the torch for now. Crosscut remains available only for historical checks. Return to the F1 trial for player review, moving and obstructed swings, transient allocation data and CPU, GPU and memory comparisons before promotion. Preserve the [sliding grip](../issues/h01-world-controls/README.md#sliding-grip) axe, original pick sounds and [earlier evidence](../issues/h01-world-controls/README.md#melee-swing-candidates). World equipment and mining stay unchanged.

[Two-handed pickaxe](../issues/h01-world-controls/README.md#two-handed-pickaxe)
is a local B Grounded first-person trial. It puts the pick and leading
hand on the right, with a two-hit granite fixture and separate miss,
stone and Zombie A reactions. Review live timing, movement, equip and
transient allocation cost and repeat the CPU/GPU comparison before
considering normal play. The world still uses its existing actions.

[Shared melee reach](../issues/h01-world-controls/README.md#shared-melee-reach)
applies in F1 to the four punch styles, palm shoves and six toolbelt
attacks. World combat stays separate.

[Zombie A vocals](../issues/h01-world-controls/README.md#zombie-a-vocals)
are a local F5 option in the F1 yard. The normal world and its Stillwood
sounds are unchanged. Check spatial direction and interruptions on a live
device, memory at activation and repeated matched runs before promotion.

The [first-person handling comparison](../addons/addon_character_calibration/infected/README.md#first-person-handling)
is a local F4 trial after entering F1. The original guard remains the
default. The player rejected the extended guard and weak feedback.
The [revision and fixed-aim replay](../issues/h01-world-controls/README.md#first-person-punches)
restore the fitted resting pose and original reach. Playtest contact and
recovery. Check the first exchange's retained memory and repeat matched
CPU, GPU and allocation measurements before promotion.
The pickaxe exception covers the lab dependencies only.

The [one-handed hatchet](../issues/h01-world-controls/README.md#one-handed-hatchet)
uses B Grounded in first person in that same lab. A miss carries through.
A confirmed hit checks the blade and triggers a short pull free. Repeated
tests matched the three contacts in the replay. GPU time and retained
memory rose. Keep the trial local while profiling and testing live feel.
The [impact review](../issues/h01-world-controls/README.md#visible-hatchet-hits)
covers directional spray and blade staining on damage. Check close and
glancing contact on moving limbs in play. Repeat the matched render and
allocation checks before considering wider use.

The [local study and measurements](../addons/addon_character_calibration/infected/README.md)
use the [57-bone rig](../addons/addon_character_calibration/anatomy/humanoid_57.gd). The separate encounter scene demonstrates
a dragging gait, planted turn, chase, swipe and two-handed grab on a
scripted path. The earlier chase remains available for comparison. The
[reaction study](../addons/addon_character_calibration/infected/reactions.tscn)
adds a separate limping pursuit, two recoverable hits and forward and
backward deaths on a level floor. **F1** in either [yard](../addons/addon_character_calibration/README.md)
now tests one live opponent, native movement, moving turns, variable
pursuit and a swipe or interruptible two-hand grab and bite. The F1
trial adds persistent limb injuries, a live fall, native crawling
pursuit and an ankle bite on the open floor. Directional melee hits
turn the struck joints. A fatal hit transfers the pose to a 15-part
Jolt ragdoll with [player, limb and floor collision](../issues/zombie-a-ground-contact/README.md). Damage
is local to the yard. The [weight study](../addons/addon_character_calibration/infected/README.md#weight-and-resistance)
slows pursuit and lets A strike through light hits. The [stance comparison](../addons/addon_character_calibration/infected/README.md#stance-and-damage)
puts A close to eye level, broadens the shoulders and increases damage
from swipes and bites. The player approved this lab baseline on
2026-12-28 with a one-time performance exception for the F1 encounter
and its dependencies. The longer approach uses more motion guards.
Repeat matched CPU, GPU, pose and bind memory checks and review
floor contact before extending the baseline beyond the yard. Uneven
ground, saved damage, population and a switchable world addon still need
separate navigation, gameplay, performance and activation verification.

## 2026-12-21 - First-person view comparison

The [survivor walking check](../issues/h01-world-controls/README.md#survivor-walking-in-terraforest)
keeps TerraForest travel speed while matching the lab walk and crouch
cadence. Check for visible foot sliding during third-person play before
revisiting the stride length. The standalone yard retains its own speed.

The [stair and held tool checks](../issues/h01-world-controls/README.md#diagonal-stair-entry-and-held-tools)
cover oblique cottage entry, held chopping and repeated terrain edits with
the lab active. A read-only Last World replay now clears all three lanes
of a stone flight with 35–39 cm of exposed first rise using W alone.

**2026-12-28, visually approved.** The [shared raised hands](../issues/h01-world-controls/README.md#left-hand-support)
use the finished right fit for both sides. The yard no longer offers
hand versions. See the [matched measurements](../issues/h01-world-controls/README.md#paired-hand-cost)
for the pose loop, hand rendering and support gestures.
The pose check passed. The user accepted the measured GPU cost of
about 0.0045 ms for this hand revision only. Keep the approved visuals
and repeat the matched contact test when changing the material.
The closed hatchet calibration is separate. Its little finger wraps the
shaft more tightly than the relaxed hand. Keep the existing shaft fit
until its contact and proportions can be reviewed together.

The [paired hand review](../issues/h01-world-controls/README.md#paired-hand-review)
restored both little pads to 12.43 mm in the isolated study. The user
approved the [mirrored left hand and revised arm motion](../issues/h01-world-controls/README.md#left-hand-support)
for the bucket and food comparison. At the sampled berry lift the wrist
bend fell from 39.16 to 12.88 degrees. Keep this study opt-in while
other gestures and normal gameplay remain unverified.

The [player addon trial](PLAYER_VIEWS.md) keeps Original as the default.
The lab toggle mounts the yard's H01 character, camera and standalone
movement on the existing player body. Its course stays in the yard. The
guide records local checks, timing evidence and remaining verification
for travel, multiplayer handoff and exported installations.

The [hatchet carry](../issues/h01-world-controls/README.md#hatchet-carry)
in `yard.study.tscn` uses the real TerraForest toolbelt and a disposable
rack inventory. The grip correction puts the thumb and curled fingers
on the near side of the shaft. Try slot **2**, then **8** for empty hands.
The [local grip trial](../issues/h01-world-controls/README.md#hatchet-grip-close-up)
fits the fingers to the oval handle. The [shared thumb skin](../issues/h01-world-controls/README.md#shared-thumb-skin)
uses the current empty hand's mapping, seam splits and tints for the
hatchet and standard item grip. The local [wrist correction](../issues/h01-world-controls/README.md#hatchet-wrist-alignment)
seats the shaft diagonally and keeps the hand aligned through full look
pitch, raising, lowering and third person. The [one-handed study](../issues/h01-world-controls/README.md#one-handed-hatchet)
restores finger lengths and gives the palm its own texture. The
[thumb and finger rebuild](../issues/h01-world-controls/README.md#thumb-and-finger-rebuild)
checks triangle crossings. The [contact study](../issues/h01-world-controls/README.md#grip-pressure-and-thumb-contact)
preserves the previous fit. The [hatchet hand rebuild](../issues/h01-world-controls/README.md#hatchet-hand-rebuild)
keeps the finger bones straight between joints, closes the webs and
restores the palm texture at the base of the thumb. Its first-person
preview uses the same rack tool and carry motion. The primary thumb
mapping is shared with 05B. The [palm and fingertip fit](../issues/h01-world-controls/README.md#hatchet-palm-and-fingertip-contact)
seats the finger pads against the palm and rounds the thumb under the nail.
Its checks cover pad area, finger thickness and creases across the webs.
The [thumb tip study](../issues/h01-world-controls/README.md#hatchet-thumb-tip)
corrects the outward bend and checks the end clearance and nail orientation
from both sides of the grip.

The player rejected the small, boxy grip in the [December 26 snapshot](../issues/h01-world-controls/README.md#hatchet-thumb-tip).
The [05B rebuild](../issues/h01-world-controls/README.md#05b-hatchet-grip)
restored hand scale, but the shaft still sat out towards the fingers.
The [palm-first fit](../issues/h01-world-controls/README.md#palm-first-hatchet-grip)
seats the handle under the thumb web before closing the digits. All
24 measured sections now have palm skin within 0.41 mm of the shaft.
The grip keeps the same 05B digit lengths and texture. At 77° vertical
FOV the apparent scale at the palm landmark averages 98.8% of the open
hand while standing and walking. The [thumb base and palm](../issues/h01-world-controls/README.md#thumb-base-and-palm)
refit fills the hollow visible under the straight thumb. The saved
grip fails the new surface and web checks. The refit passes them with
the existing supporting fingers and nail position. The subsequent
[finger placement study](../issues/h01-world-controls/README.md#hatchet-little-finger)
moves the middle, ring and little fingers down the handle while keeping
the index and thumb fixed. The player rejected the earlier taper change.
The [thumb shape study](../issues/h01-world-controls/README.md#hatchet-thumb-shape)
then raises the knuckle and angles the thumb across the index and middle
fingers. All four finger positions stay fixed. Review the new profile
and spacing at rest and in motion.

The [third-person crouch](../issues/h01-world-controls/README.md#third-person-crouch)
is a study survivor animation. Inspect the staggered stance, bent elbows,
trailing heel and turn in the yard. Check that the [rolled sleeves](../issues/h01-world-controls/README.md#crouch-sleeve-alignment)
follow both forearms as the chest turns. Keep the existing gameplay player
and H01 unchanged. Before promotion, confirm the silhouette in play and repeat
the cost comparison in the intended host with matched rendering conditions.

The [supply grip checkpoint](../issues/h01-world-controls/README.md#supply-grips)
uses 05B and the fitted axe as the right-hand references. Review the
free fingers in the berry pose and repeat the CPU, allocation and GPU
comparison before promotion. Equipping was cheaper in the last replay,
but the 864-tick action sequence used more CPU cycles. The opt-in
[outer palm study](../issues/h01-world-controls/README.md#outer-palm-and-book-support)
checks fingertip thickness against the unbent hand and support under
the book. Empty-slot switches now keep the intended materials. Review
the berry hold. The user approved the [bread thumb placement](../issues/h01-world-controls/README.md#bread-thumb-placement)
in first person for an opt-in checkpoint.
The [held item thumb review](../issues/h01-world-controls/README.md#held-item-thumb-review)
carries that placement to the other open grips. The opt-in
`--rest-grip --grip-fit` snapshot passed all 44 thumb checks, but both
yard runs took more GPU time. It remains disabled by default.
Repeat the 864-tick comparison at matched load, isolate startup memory and confirm
the GPU cost of the restored materials before enabling the study.

The [world hand trial](../issues/h01-world-controls/README.md#world-hand-actions)
connects the local study survivor to real tool use, harvests, placement,
food, drink, reading and interactions. The yard can rehearse supplies.
Compare the same tree species, damage, loot, wear and controls in both
views. Original remains the normal choice. The trial requires the
[local bake and switch](PLAYER_VIEWS.md#world-hand-actions). The local
arms and tools use first-person depth protection. Swing paths are
independent of walls and terrain in both views. Before promotion, repeat
the measured work under matching streaming and GPU load, review first-person
visibility, climbing and swimming in play, and check allocations and slow
frames. A portable survivor bake and
network action mapping are prerequisites for export and multiplayer tests.
Firearms belong to a future weapon addon. Keep the existing weapon path
with Original.

The [third-person actions](../issues/h01-world-controls/README.md#third-person-actions)
in the study yard use the existing action timing with separate poses for
the survivor's arms, shoulders and torso. Compare left-click with empty
hands, each tool and the bucket. Check the chase camera, crouch and
mid-action view changes. The world trial above uses these strokes.
The added animation cost and the visual result are under review.

The [yard tool poses](../issues/h01-world-controls/README.md#shared-tool-poses)
now reuse the fitted hatchet grip for all seven rack items. In the study
yard, check the swing on **2**, point with **L** on **8** and place a block
with **right-click** at **Alt + 6**. Slot **7** rehearses scoop and pour.
The lab has no damage or water transactions. Review the motion, grip and
timings in person. Before promoting this lab checkpoint, compare synchronized
actions and GPU cost under matched load, including the host HUD and existing
gameplay events. The supply rack previews inventory use. Revisit wake-up
and weapon variants when their corresponding character systems are ready.

The [first-person pitch study](../issues/h01-world-controls/README.md#first-person-pitch-stability)
keeps the raised hands, visible forearms and tools in the same frame
as the player looks down. In the lab the maximum hatchet shift fell from
412.41 px to 0.0011 px at 1080p. Check the framing in person, including
switching tools, punching and approaching walls. Keep this
change local to the study survivor. Paired GPU results varied by action
and the separate yard runs cost more to render. Repeat the same movement
trace at matched clocks and load, including the same HUD, before enabling
the change for normal play.

Keep this checkpoint in the lab. The thumb shape study matched motion
and draw counts. Five single-yard replays with the same preflight
checks had identical net memory retention. One revised run exceeded
the controls in viewport CPU and GPU time. Check at comparable load
and GPU clocks. The earlier [paired render study](../issues/h01-world-controls/README.md#paired-rendering-and-review)
found a repeatable increase at the enlarged thumb-end angle. Standing
and walking differences were within control spread. Matching the visible
area of the hand and tool reduced the difference at the thumb end.
Check first equip and carry with the same world HUD and comparable GPU
clocks before considering regular play. Compare memory with identical
preflight checks. The pitch study checks the sleeve attachment when looking
down and covers the other belt tools and the right straight.

The [right straight](../issues/h01-world-controls/README.md#right-straight)
is a local first-person motion trial in `yard.study.tscn`. Left-click
with empty hands raised to try the faster extension and lower recovery.
The study bench uses right-click to place and Delete to remove. Get
feedback on timing before adding other punches. The first fit costs CPU time and
the moving hand adds GPU work. Profile both again before considering
normal play. The preview has no hit detection or damage.

The [05B empty-hand pose](../issues/h01-world-controls/README.md#05b-empty-hands)
with the rebuilt index and corrected thumb is the study survivor's
default. Both standalone lab scenes prefer the study bake when present.
The fitted hatchet keeps the relaxed left hand. The yard has one
hand configuration. The world component can load that
survivor locally with `-- --lab-study-survivor`. Ordinary worlds still
use the installed model, whose hands have different vertex layouts.
The [selection checks](../issues/h01-world-controls/README.md#study-survivor-defaults)
cover the component and both yards. Resolve the higher rendered CPU
times and first-fit cost, verify allocation counts, package compatible
hand data and replay item switches in a real world before promotion.

The [upper torso gaze loop](../issues/h01-world-controls/README.md#upper-torso-gaze)
shows the restored face in motion from three perspective angles. It stays
in the fitting studio pending visual review and a playable rig comparison
covering the added pose work, higher GPU timings and transient allocations.

The [survivor’s restored portrait](../issues/h01-world-controls/README.md#survivor-facial-identity)
is ready for visual review in the fitting studio. The original brow,
cheek and mouth contours have been fitted to the current moving eyes.
Keep the playable face unchanged pending likeness review, repeatable
GPU cost measurements and a check of the full playable gaze sequence.

The [playable survivor comparison](../issues/h01-world-controls/README.md#playable-survivor)
includes [the perspective face refinement](../issues/h01-world-controls/README.md#perspective-face-refinement),
[the face and camera comparison](../issues/h01-world-controls/README.md#face-and-camera-comparison),
[the jaw and forearm fit](../issues/h01-world-controls/README.md#jaw-neck-and-forearms),
[relaxed posture](../issues/h01-world-controls/README.md#relaxed-posture),
[the shoulder fit in motion](../issues/h01-world-controls/README.md#shoulders-in-motion),
[the narrower grey shoulder comparison](../issues/h01-world-controls/README.md#shoulder-girdle),
[the textured fitting studio walk](../issues/h01-world-controls/README.md#textured-walk),
[the rear light at 122°](../issues/h01-world-controls/README.md#rear-light-at-122-degrees),
[the relaxed rear armpit](../issues/h01-world-controls/README.md#relaxed-rear-armpit),
[the inner armpit fold](../issues/h01-world-controls/README.md#inner-armpit-fold),
[the deltoid and triceps comparison](../issues/h01-world-controls/README.md#deltoid-and-triceps),
[the shoulder to upper arm transition](../issues/h01-world-controls/README.md#shoulder-to-upper-arm),
[the rear armpit and arm contours](../issues/h01-world-controls/README.md#posterior-axillary-fold),
[the upper arm and abdomen](../issues/h01-world-controls/README.md#upper-arm-and-abdomen),
[the grey upper body](../issues/h01-world-controls/README.md#grey-upper-body),
[underarms and finger bases](../issues/h01-world-controls/README.md#underarms-and-finger-bases),
[shoulder and hand close-ups](../issues/h01-world-controls/README.md#shoulder-and-hand-fit),
[the skeletal reference and fitting studio](../issues/h01-world-controls/README.md#anatomy-and-skeleton),
[crouch and stair balance](../issues/h01-world-controls/README.md#crouch-and-stair-balance),
[the 1.4 m/s human walk and stair trials](../issues/h01-world-controls/README.md#survivor-walking-pace),
[the earlier full-body movement at 5.5 m/s](../issues/h01-world-controls/README.md#normal-speed-full-body-review),
[crouch and stair contact in both directions](../issues/h01-world-controls/README.md#crouch-and-stair-contact),
[knee close-ups for walking, crouching and stairs](../issues/h01-world-controls/README.md#knee-folds-in-motion),
[six views of the rebuilt trousers and boots](../issues/h01-world-controls/README.md#pelvis-trousers-and-boots),
[earlier uncapped full-body views at rest and walking](../issues/h01-world-controls/README.md#uncapped-full-body-review),
[thumb web and shoulder plaid comparisons](../issues/h01-world-controls/README.md#thumb-web-and-shoulder-plaid),
[standing and walking close-ups of the sleeves and hands](../issues/h01-world-controls/README.md#underarms-and-relaxed-fingers),
a [local arm and walking comparison](../issues/h01-world-controls/README.md#survivor-arms),
a [survivor shape and workwear study](../issues/h01-world-controls/README.md#survivor-shape-and-workwear),
[lab-only head and neck motion](../issues/h01-world-controls/README.md#head-and-neck-motion),
[revised eyelid motion and an uncapped portrait](../issues/h01-world-controls/README.md#eyelid-and-inner-corner-revision),
rotating eyes and visitor tracking,
the rebuilt shoulders and connected hands. Press **P** in the
yard or use **Human survivor** on the lab's Player page. The lab test
remains local. Review close-ups, pose extremes and item contact in play,
then repeat the matched cost checks with allocation tracing before promotion.
The studio's **F** portrait uses a cached local face sculpt. Review
the cheek and chin profiles with both projections. Before yard use,
measure construction and render costs, then verify full blink and
gaze travel on the moving character. The current eyelids are posed.
The fitting studio's **J** comparison keeps the updated neck and elbow
deformations separate from the playable character. Verify the extra
fitting cost, memory, full head turns and equipment grips after visual
review and before adopting the fit in the yard.
The fitting studio's **P** comparison changes neck carriage, spinal
motion and weight transfer. Foot contacts passed. The cost measurements
varied between runs. Keep this trial local pending visual review,
allocation measurements and repeatable pose and rendering costs before
testing it with the yard's gaze and equipment.
The narrower shoulders remain a studio variant. **B** now changes the
shoulder fit in grey and in the fitted walk. Review the sleeve and vest
clearance during arm swing, then retest hand clearance with equipment
and check pose and mesh construction costs before gameplay adoption.
The eyes add two draws when visible and increase standing pose CPU work
and memory. Isolate gaze updates, repeat the yard comparison under matched
clocks and check the exported character before any default change.
The latest lid revision also needs investigation of a 0.75 MiB increase
in peak static memory during matched six-second portrait checks.
The [ear and sideburn revision](../issues/h01-world-controls/README.md#sideburns-and-earlobes)
stays in `yard.study.tscn` with the rest of the study. Check the
attachment at the cheek and the temple taper in motion. The revised
unladen gait brings the elbows in. Check the armhole and hand clearance
through running, raising equipment and crouching. The second CPU sample
was slower and the pool test had a high GPU total. Repeat matched
measurements with transient allocation tracing before promotion.
Both earlier torso runs
submitted 11.8% more primitives and took longer on the GPU. Review the
profile, raised shoulders, cuffs and pocket fit in motion. Reduce hidden
geometry and measure the material and mesh costs separately. Repeat
the same head and torso checks and verify yard and world costs before
replacing the installed resource.
Profile the skin shader, shadow passes and first load with matched GPU
conditions before considering promotion.

[H01 controls and stairs](../issues/h01-world-controls/README.md) records
the reported wheel and stair problems. World input stays with TerraForest,
with lab settings under Player. Verify other buildings, oblique movement,
vehicle handoff and performance before wider acceptance.
The [yard's seventh station](../addons/addon_character_calibration/README.md#try-the-cottage-steps)
reproduces raw steps and doorway clearance with movement readouts.
Stations 8, 9 and 0 exercise basic climbing, swimming and carrying.
H01 uses existing TerraForest meshes. The [T-pose reference](../issues/h01-world-controls/images/h01-t-pose.jpg)
preserves the current body before human proportions and PBR detail work.
Review the grip and real ladder and shoreline transitions before promotion.
Tool use and animation remain separate work for the equipment pass.
The [planned deprecations](PLAYER_VIEWS.md#planned-deprecations) separate
basic lab abilities, the weapon trial and the later zombie replacement.
The pistol and zombie still need independent implementations before
they can switch or be removed.

The [Clyoan weapon study](../authoring/ranged_weapons/README.md) keeps
VORAN and KORVEN poses, newly generated CC0 effects and sound outside
gameplay. The [KORVEN thumb pad](../issues/ranged-hand-rig/README.md#korven-thumb-pad)
has six wrist-local guides and a reversible narrowing preview on the
rounded left palm. Both rifles cleared the static checks at the same K20
grip and pad depth. The denser mesh increased rendering cost. The maintainer
requested the 2026-12-30 authoring snapshot in `c6d5f364` and approved the first
[KORVEN motion](../issues/ranged-hand-rig/README.md#korven-motion). The isolated
iron and Holo clips bind both hands to the narrower grip. The four-shot action
returns to the starting pose with no new intersections in 301 samples.
The right index still falls 20.9 mm short at discharge. The shared survivor
and gameplay are unchanged. Player use still needs trigger contact,
paired GLB and full-body checks, reload validation and verified costs.
The [VORAN grip guides](../issues/ranged-hand-rig/README.md#voran-grip-guides)
mark both palms, thumb pads and nails against the supplied pistol view.
The F267 grip is unchanged. Review the curves before fitting the mesh,
then verify the hidden fingers, hand contact and both five-angle views.
Earlier handling results below predate
this surface. The [shared hand rig](../authoring/hand_rig/README.md) fits
joint rotations to the weapon, other hand and moving magazine during
authoring. Both grips cleared the sampled finger, hand and prop tests
after a [thumb crossing during pickup](../issues/ranged-hand-rig/README.md).
The VORAN grip was rejected. Keep the prior nail and wrist study for comparison.
The later original-hand attempt still penetrated the pistol. The separate
[workbench](../authoring/hand_rig/README.md#original-hand-workbench) now reads
the fitted GLB for both hands. The earlier construction mesh bypassed
the approved fit. The cylinder now seats within 0.04 mm of both palms
and four fingers per hand. The thumbs brace against the index fingers.
The [wrist and thumb comparisons](../issues/ranged-hand-rig/README.md#wrist-and-thumb-comparison)
use the fitted GLB hands and actual model triangles. VORAN and both KORVEN
variants passed the isolated pose and sampled handling checks, including
the support thumb and index on pickup. The rifle checks now also sample
both interphalangeal joints on each support finger. This test cycles one magazine.
Review the remaining thumb and wrist differences with the maintainer,
then test a separate spare, live weapon actions and both arms on the full
body before integration. Keep this in authoring pending visual and cost
review. Existing gameplay and shovel hands are unchanged.
The low KORVEN carry and 600 RPM study bursts remain presentation choices.
The linked checklist tracks third-person fit, host and co-op ammunition,
addon activation, drops, persistence and cost checks before integration.

## 2026-12-15 - Regional water saves and failed exits

[Water checkpoints](../issues/water-save-contacts/README.md) now read and
write bounded regions without the 160 MiB whole-buffer limit. A failed
final save keeps the world open for retry. Both native builds passed the
large fixture, and Hidden Haven reopened unchanged. Live simulation and
per-region limits remain. Interactive confirmation is pending.

## 2026-12-15 - Desktop input during automated Windows checks

[Headless and rendered checks](../issues/mouse-capture/README.md#background-checks-on-windows)
use private Windows desktops with no interactive console input. The runner
checks that the new desktop is inactive before launch. Direct and nested
probes confirmed that Windows denied cursor movement and confinement.
All 36 focus and 16 loading checks passed. Across 19,512 samples Godot
never owned the foreground window or keyboard focus on the user's desktop.
The original process was unidentified. If symptoms return, check the
process and `result.private_desktop` receipt. Player confirmation during
routine work remains open. Normal gameplay retains the October 31 focus policy.

## 2026-12-15 - Solo and shared playtest follow-up

[The parity checklist](COOP_PLAYTEST.md) records guest and host controls,
four passing network profiles and a successful restart on `f8dba78f`, plus the manual
two-computer procedure. The [open delay](../issues/coop-item-input/README.md#solo-and-shared-playtest-follow-up)
needs guest movement and view timestamps. The 100 ms replay saw a 523 ms
prediction interval without injected loss, even with no disabled input frames.
Check the actual public join and post-restart progress with both players
before declaring Internet play verified.

## 2026-12-15 - Save and quit feedback

The [quit notice and timing checks](../issues/player-navigation-menus/README.md#save-and-quit-feedback)
cover the first visible frame, a repeated click and save integrity.
The real host log lacked a click timestamp. Use the new quit events
after a populated world exit to identify any remaining delay, including
whether it continues after the final save. No disk speedup is claimed.

## 2026-12-15 - Lakeside dig and guest movement

[Guest playtest and remaining checks](../issues/coop-item-input/README.md#lakeside-dig-and-guest-movement)
tracks the post-`e8eae460` playtest. A committed shoreline edit without
resident water metadata now reaches the guest. The test compares
water, ground and collision while the guest remains connected.
Retest on two computers with the same build. Check movement, consecutive
digs near the lake, the visible water surface, boulder fragments, paid
placement, party labels in both maps and first-visit trader guidance.
Keep the failed runs and any new capture-stage diagnostics with the issue.

## 2026-12-15 - Manage world

[Manage world](../issues/trader-travel/README.md#manage-world) shows a count
on the selected save and remembers each world's checklist. Confirm the
desired changes together before hosting. Verify an
owner-approved writable update, reopening the same save, and a two-computer
trip on matching builds. The local island check preserves the original save.

## 2026-12-15 - Island trader rides

[Blackridge island rides](../issues/trader-travel/README.md#blackridge-island-rides)
add an owner-confirmed road stop to suitable existing islands and survey
new mine sites for a return ride. Keep the final walk, one customer seat,
writable save and two-computer review explicit.

## 2026-12-15 - Terrain and block planning remains incomplete

The [vertical surface experiment](../issues/terrain-building-contact/README.md#vertical-surface-ownership)
reproduced missing stacked floors and raised landings independently of
the mine. The isolated native build resolves the seven test cases during
planning. The 2,816 shape and orientation combinations check separate
floor reservations. This is not a proof of mesh separation everywhere.
The trial clears four additional frame contacts but adds 112 terrain
triangles and 4,032 retained bytes in the measured mine area. Keep it
disabled and uncommitted. The current playable build, saves and Manage
World behavior are unchanged.

## 2026-12-15 - Blackridge lower workings

[Terrain crossing the weigh house deck](../issues/terrain-building-contact/README.md#blackridge-weigh-house)
is open again. The original mine check misses the lower timbers. A headless
seed 1703 fixture found eight terrain triangles level with the boards. A
deck-only cut cleared the sampled overlap in memory. A separate frame still
failed. Require final surface checks for both generation and explicit upgrades,
then verify the deck, supports and route in motion after reopening.

[Last Shift](../issues/coal-mine/README.md#last-shift) extends the first
trader mine and adds an owner-confirmed upgrade before hosting. Keep the
two-computer run, human route review and real writable save/reopen open
until a consenting owner tests an island on both machines. Verify one
reservation, 16 objectives, all five chests, a missed jump, the walking
bypass, bell audio, one reward each and a repeat after reopening.

The [confirmed rebuild](../issues/coal-mine/README.md#confirmed-rebuild)
replaces conflicting work inside the reviewed mine bounds and returns
update failures to the browser. The browser kept the simulated failure
visible after a refresh. Verify an interrupted writable update reopens
the prior checkpoint. Keep this separate from ordinary quest activation.

[Visited islands](../issues/coal-mine/README.md#visited-islands) tracks a
skipped update near the entrance and the separate water capture failures
later in that play session. Keep the final autosave and quit failure open
until the same gameplay can be reproduced and a writable checkpoint
survives both save paths and reopening. The authorized island check is
read-only and cannot establish those results.

## 2026-12-14 - Guest input during shared world changes

[Guest stuck after a door and a dig](../issues/coop-item-input/README.md#guest-stuck-after-a-door-and-a-dig)
tracks the later playtest on `1119dbf7`. The guest remained at update 18
until disconnect. Separate local processes reproduced the stall and
the lost follow-up swing. Both fixes passed 60 host and 239 guest checks
in `20261214T214235Z`. Repeat on two computers with the players apart.
Open a door, dig twice and check that both players see each change and
can walk and dig again.
If the guest pauses, match the host's target to the guest's reported
stage and installed update.

[Guest waits and missing animations](../issues/coop-item-input/README.md#guest-waits-and-missing-animations)
tracks Clyoan's session, failed checks and the local guest results.
**Two-computer review remains open.** Use the same revision on both
machines. Repeat quick digs, door movement, placement, drops and item
changes from both sides. Match any remaining pause to the host and guest
timing events. Check the moving avatars, tree fall and settling bodies
in simultaneous recordings. The original guest video was unavailable.

## 2026-12-15 - Runtime headroom for new content

**16 December 2026 · M1 decided. M2 blocked, 1 of 2 attempts used.**
The [five milestones](RUNTIME_MILESTONES.md) and [ownership decisions](RUNTIME_DECISIONS.md)
stand. The [first comparison](RUNTIME_SIMULATION_STEP.md) matched the
fixed encounter and stopped at unmatched walking controls. Reopening
[diagnosis](RUNTIME_SIMULATION_ATTRIBUTION.md) stabilized game inputs
and kept Legion Quiet Mode. Clock spreads of 32.03% and 11.18% still
exceeded 10%. Neither route qualifies. No candidate or promotion.

Across 3,613 measured steps the host and bodies often exceeded 3 ms
alone. Nine remainders also exceeded 3 ms without them or boundary
probes. All 19 roster decreases coincided with over 1 ms after the
physics timer and before the server marker. Collision publication and
the interval through the next signal also had separate spikes.

The [fixed subsystem study](RUNTIME_SIMULATION_FIXED_COSTS.md)
then recorded 8,112 headless steps with the same live-actor
outcomes across four runs. Shape installation, first contacts and
deleting unpublished rigs are measurable costs. With 13 actors and
no saved bodies, the same tick took 0.161 and 4.128 ms at the server
boundary in the two direct runs. Late scene spikes occurred both
before and during deletion. The three historical events still lack
a demonstrated complete correction. No new gameplay run or attempt.

The [complete step design](RUNTIME_SIMULATION_DESIGN.md) keeps
the ordered actor update, physical publication, disposal and server
completion on one timeline. An offline review of 10,831 walking
and 8,112 fixture steps found 81 repeat misses in 1,701 closely
matched direct pairs. Even a hypothetical eightfold actor reduction,
sevenfold tail reduction and halving other measured callbacks still
miss five lighter walking steps with uncovered time held. No measured
bound supports those savings. [Keep the attempt reserved](RUNTIME_SIMULATION_DESIGN.md#what-would-justify-the-last-attempt).

The [physics timing study](RUNTIME_SERVER_BOUNDS.md) split the
last window at engine physics completion on 4,056 new headless steps.
The intervals through physics end were disjoint at 353 of 1,697
matched positions. Earlier long stalls still count. Preserve both
sides of the handoff and all scene work in the deadline. The original
stalls still need an identified cause and a measured correction.

The [joint timeline](RUNTIME_SIMULATION_TIMELINE.md) places scene
completion, worker observations and handoff on the same clock. Of
4,056 further fixture steps, seven missed with project work free.
B1936 spent at least 16,011.5 µs through physics end after the
scene marker. B1553 spent 3,508.5 µs between deletion sentinels.
The traces cannot assign a specific worker wait. [Require ownership
and the complete correction](RUNTIME_SIMULATION_TIMELINE.md#return-condition)
before reopening. M2 remains at 1/2.

The [engine job calibration](RUNTIME_ENGINE_JOB_CLOCK.md) assigns
claimed jobs, waits and retirement to the same clock. A 2.7 µs job
preceded a 2,968.4 µs task wait. In another step main executed a
3,363.3 µs collision job while its worker timer read zero. Two
cross-tick controls failed and actor results differed. No pair ran.
Keep [M2 at 1/2](RUNTIME_ENGINE_JOB_CLOCK.md#return-condition) pending
equivalence, scheduler coverage and a complete step correction.

The [actor witness](RUNTIME_ACTOR_DIVERGENCE.md) traces the first
difference to spawn X before physics. Equal yaw later yields different
movement, followed by changed contacts, routing and damage. Following
worker tasks across ticks recovers one control. The third still fails
in both traces. Keep the ordered design and M2 at 1/2.

The [implementation plan](RUNTIME_IMPLEMENTATION_PLAN.md) closes research
and records the first local component. Prewarming saved shapes reproduced
the geometry and motion but increased combined cost in every pair.
Keep the ordinary path. Physics completion and handoff still need a
measured solution inside the complete step.

The [ordered physics owner](RUNTIME_IMPLEMENTATION_PLAN.md#ordered-rig-registration)
restored the original movement and contacts. Keeping masked bodies and
deferring rest-pose joints cut median rig setup time by 50.8%. The
[combined calibration](RUNTIME_M2_INTEGRATION.md) restored the first
solved pose and tracked all 24 final callbacks through retirement.
Later contacts and timed restoration vary between controls. The prototype
missed 330 of 2,028 steps. Live shape installation alone exceeded 3 ms in
all nine activations. Settlement tick 2360 remains unbounded. Keep the
work local and off pending exact delivery through wake, cancellation,
pressure and release, plus a measured whole-step solution.

The [world step](RUNTIME_IMPLEMENTATION_PLAN.md#world-step) supersedes
individual timing trials. [Fixed work grants](RUNTIME_M2_INTEGRATION.md#deterministic-work-and-exact-reuse)
made all 876 service states repeat, but changed natural delivery. Exact
reuse helps repeated poses. First use, inconsistent wake contacts and
engine completion still block integration. The new fixture missed 270 of
2,028 steps. Its schedule differs from the earlier fixture. The remaining
comparison stays reserved until one design covers all due work on both routes.

The [in-game resident lifecycle](RUNTIME_M2_INTEGRATION.md#resident-lifecycle-in-the-game)
now matches live movement, contact reports, exact save bytes and restored
poses in the tested scene after reinstating original joint creation.
The path remains local and off. Admission and first physical use exceed
3 ms. Natural delivery varies and wake contacts differ after restoration.
Require one complete correction including engine handoff before M2 resumes
performance comparisons.

The [M2.4 collision owner](RUNTIME_M2_INTEGRATION.md#collision-readiness-in-the-game)
prepares the actual death pose locally. Workers own geometry and the world
thread owns physics. Exact initial shapes and first solve matched. Cold
first use took 10.2296 ms, two admissions took 22.8752 ms and the two
deaths together took 20.0842 ms. Wake contact records and restore timing
still vary. Keep normal play unchanged. Reopen this component only with a
design for the whole cold and overlapping work, including admission and
first solve. Require identical outcomes and every complete step at or
below 3 ms. The [runtime structure](RUNTIME_IMPLEMENTATION_PLAN.md#runtime-structure-and-engineering-rules)
identifies the owners and tests.

The [M2.5 rules](RUNTIME_M2_AUTHORITY.md) and [first-use implementation](RUNTIME_M2_FIRST_USE.md)
are local and disabled. A complete standard body appears on eligible
tick 73. The world now owns unused actors, pose jobs, original ordered
registration and the first solved record. Cold and primed model histories
retain their separate outputs. Warm admission cost fell. In the
[measured component](RUNTIME_M2_FIRST_COSTS.md) both first activation
and two simultaneous deaths ran slower in the paired trials. Refill and
saved preparation can each exceed 750 µs. Do not promote or spend the
remaining comparison. Return with an exact construction and registration
path that bounds all due controller, engine, catch-up, handoff and
disposal costs together. Require every retained step within 3 ms, including
the outstanding settlement tick 2360. Keep historical migration failures
and verify the original save, motion and complete ordered decisions.
One streamed control diverged at observation 3 despite matching the
recorded initial inputs. Preserve it and require repeatable streamed
controls before crediting any gameplay saving.

The [reusable collision test](RUNTIME_M2_RIG_LIBRARY.md) and its
[measured decision](RUNTIME_M2_RIG_COSTS.md) keep M2.5 blocked.
The model-only path reduced 13-actor setup while matching fixed and
crowded outputs. It still missed the steady budget. The reusable
geometry removed first-use construction but changed the very first
contacts and 614 saved bytes. The two streamed controls repeated the
good historical result. Both rigid runs diverged at observation zero.
Retain the local implementations disabled. Resume with original
registration and equivalent active shapes, a bound on all preparation
and actor work under depletion, and a measured scene and server bound
at every retained tick. Require identical outcomes, zero service calls
over 750 µs per draw and zero complete steps over 3 ms on both routes.
Keep the remaining comparison reserved.

**Current architecture decision.** Stop timing variants of this rig.
Keep model preparation with the original physics as the local reference.
The [two-model presentation check](RUNTIME_M2_PRESENTATION.md)
verified two independent cameras, a distant observer in the main game,
no-view play, late replacement, retirement and restoration. The display
queue removed secondary mesh construction from admission. Complete step
costs were mixed. Keep the implementation local and disabled. Direct engine
report hashes vary. The original source rig remains. Network peers and
production LODs still need [separate checks](RUNTIME_IMPLEMENTATION_PLAN.md#visual-detail-and-simulation-relevance)
when those consumers are introduced.
The [actor workload](RUNTIME_M2_WORKLOAD.md) sets six ordinary or
sixteen encounter residents, up to twelve separate physical bodies and
simultaneous arrivals, deaths and wake. Both six-actor samples missed
3 ms on some pursuit steps. Every full pursuit step with sixteen plus
twelve missed. Retain the original definition for regression. The [bounded
collision experiment](RUNTIME_M2_BOUNDED_COLLISION.md) removed death-time
hull construction but changed damage from 52.8 to 63.0 under full load.
Its cold entry, arrival bursts and saved recovery still failed. Keep
the trial disabled and the last comparison reserved until a complete
design preserves the required gameplay and fits both time limits.

The [M2 implementation decision](RUNTIME_DECISIONS.md#m2-architecture-for-interactive-limbs)
keeps the existing load and gives the new design interactive major
limbs without individual finger contacts. The [first guard](RUNTIME_M2_BOUNDARY.md)
prevented duplicate turns. The [revised local trial](RUNTIME_M2_PUBLICATION.md)
reduced empty host cycles and time across 135 collision batches.
The trial stays off. Eight of 960 steps missed 3 ms. An interval
between callbacks and a separate engine completion interval each
exceeded the whole allowance. The subsequent [scene and terrain
trial](RUNTIME_M2_HANDOFF.md) reduced the first and post-edit host
costs under pressure. All 1,200 paired trial steps fit 3 ms, including
240 changed-floor steps. One draw took 885.6 µs of the 750 µs allowed
for preparation. Completion costs remained mixed. The trial stays
disabled and the [first gate](RUNTIME_IMPLEMENTATION_PLAN.md#m2-build-order)
remains open.

The [consecutive-turn collision trial](RUNTIME_M2_DRAW.md) kept all
167 registrations and reduced shape builds from 77 to 11. The
move and return fit one 750 µs draw in all five pairs. Two other
draws with actor planning exceeded 750 µs and one step reached
3,044 µs. Keep the option disabled.

The [shared actor and collision trial](RUNTIME_M2_PREPARATION.md)
brought turns 43/44 under 750 µs on both loads. It kept the 167
group registrations while reducing total hull construction including
the two independent sets from 17 to four. Preparation missed on four
of 960 draws, all at first use. A separate complete step missed 3 ms.
Keep this trial disabled too.

The [first-use redesign](RUNTIME_M2_FIRST_TURN.md) kept each required
actor and collider on time in the simulation calendar. Direct support
rays fell from 625 to 62 per detailed run with no mismatched recasts.
Preparing detached bodies increased total pressure registration cost.
The five small runs missed one draw and no steps. Pressure missed ten
draws and five steps, including a 2,773 µs interval after the last
avoidance answer. Preserve the planner locally and leave the trial
disabled.

The [population ownership redesign](RUNTIME_M2_RESOURCES.md)
kept the full logical capacity. The measured encounter used two
physical actors instead of eight. Capacity, wake and hit timing
matched in the standard checks. Pressure met 3 ms on all 600 paired
redesign turns, but six draws missed preparation. Small missed two
draws and one turn. That turn spent 3,507 µs from the navigation
flush marker to the next physics signal. The separate nearby controls
also diverged on turn 36. Keep the implementation local and disabled.
The complete solution and the final comparison remain open.

The [ordered avoidance check](RUNTIME_M2_ORDERED.md) reproduced both
saved outcomes on stock Godot and Jolt. Stable order preserved the
recorded replacement and short live movement. The long live route still
depends on available planning time. Engine completion on turn 25 has no
proven bound. The two ordered first-use misses already exceeded 3 ms
before inspection even excluding preparation and engine completion.
Keep the trial disabled until the [return conditions](RUNTIME_M2_ORDERED.md#decision-for-m2)
and both original routes pass. The final attempt remains reserved.

Retain original safety failures, the separate compatibility decision,
both save paths and full-workload verification as open requirements.

The [shared host trial](RUNTIME_M2_SHARED_STEP.md) reproduced and
prevented a duplicate authority update. Normal play is unchanged.
Close M2.6 only with matching work in the nearby replacement case,
no host regression and measured completion on the retained routes.
The last attempt still requires every deadline in the complete design.

The [33-piece stock trial](RUNTIME_M2_FALLEN_TRIAL.md) is closed.
It passed the ground pile twice but reached 83.658 mm at the left
ankle in the elevated drop. Grip and clearance changed. The original
45-piece rig remains in play with its own 93.709 mm drop failure.
Retain stock Godot and Jolt. No complete 3 ms solution or scored run.

The [replacement collision design](RUNTIME_M2_COLLISION_DESIGN.md)
gives the world ownership of movement, targeting, physical contacts
and persistence. The [local hit reader](RUNTIME_M2_HITS.md) matched the
visible results, retained all 194 target hits when hidden and preserved
physics. Leave it disabled. Playback and admission costs remain mixed,
and the complete step still misses 3 ms. The [physical contact rules](RUNTIME_M2_PHYSICAL_CONTACT.md)
retain exact pose geometry and ordered registration. The [disabled
implementations](RUNTIME_M2_CONTACT_IMPLEMENTATION.md) matched the
16-actor checks. The unchanged M reference exceeded the 80 mm ankle
limit at the far origin. The [disabled trials](RUNTIME_M2_JOINT_SAFETY.md)
met the joint limit there and on the cold ledge. [Reference safety remains open](../issues/zombie-ragdoll-stability/README.md#articulated-contact-2026-12-20).
The [first solver](RUNTIME_M2_JOINT_LOADS.md) lost coverage on a
partial wake and buried a foot by 455 mm. The [coupled solver](RUNTIME_M2_JOINT_CONTACT.md)
completed both piles and the separate wake probe twice. All 120
members slept before each push. It held the peak gap to 20.002 mm,
yet the hand entered the torso by at least 51.3 mm. Ground cost
increased and the elevated runs exceeded 3 ms on 270 and 318 steps
after admission. The [articulated follow-up](RUNTIME_M2_ARTICULATED_CONTACT.md)
handled six partial steps and avoided the earlier hand jumps, but
opened a wrist to 101.585 mm on the drop. The ground repeat differed
at step 51. The temporary engine was removed. Close solver work and
retain [stock physics](RUNTIME_IMPLEMENTATION_PLAN.md#stock-physics-boundary).
Keep the combined collision test closed. The translated boot still clips the floor.
The ledge response increased penetration at step 15. Verify remaining
interactions, appearance, save compatibility and the entire step before
adoption. Peer corrections remain a proposal.
Test seamless detail changes for characters, cars and weapons
separately in M3.

The [character traffic requirement](RUNTIME_DECISIONS.md#network-boundary-for-characters)
remains in M4. Measure actual per-peer bytes for unchanged actors and
for a single moving limb as well as join, reactivation and recovery.
No transport change was made here.

The [final attempt](RUNTIME_SIMULATION_ATTRIBUTION.md#stop-before-the-last-attempt)
requires changed evidence for comparable clocks and a supported
whole-step correction, including the unresolved server and scene
spans. Require ordered parity, identity-level callback and lifecycle
coverage, resource checks, zero steps over 3 ms and separate unprofiled
gameplay results. No retry for a valid miss. Drawing and streaming,
connected and modular content at scale and final hardware and human
checks remain blocked.

The following 15 December evidence records the original investigations.
Use the milestone order for any further work.

**Open.** The [100 FPS uncapped and stable 61 FPS plan](RUNTIME_FRAME_PLAN.md)
and [route measurements](RUNTIME_FRAME_EVIDENCE.md) distinguish steady
draw cost, travel hitches, physics catch-up and limiter variation.
The [world architecture review](RUNTIME_WORLD_REVIEW.md) ranks the
next tests. Across two saves [all 6,672 single-tick settlement frames](RUNTIME_SPRINT_POSITIONS.md)
exceeded 10 ms. Trace changes through application, first consumption
and release before deciding whether pass reuse or fewer owner writes
can pay for validation during movement. The
[practical trials](RUNTIME_FRAME_TRIALS.md) separate shadow updates
from crossings, reject automatic query grouping and reduce the cost of
reselecting unchanged ground cover in two frozen views. Preserve those
local controls. The dense saved view exceeds budget on both sides of
the draw boundary. Trace structure and light submissions plus concurrent
cover, terrain and water work before enforcing a shared allowance. Keep current
character art as a test load pending replacement. The [ground-cover sprint](RUNTIME_COVER_ADMISSION.md)
found all pages fit in both controls. Sorting only waiting uploads
matched the ordinary plan on both routes. Two apartment recordings
and a settlement trial changed source during capture. The apartment
candidate missed 61 on 173 frames. The valid settlement repeat
missed on 774, including 569 without selection. Trace waits after
callbacks, two-tick costs and verify refill order in motion.
The [207-page comparison](RUNTIME_COVER_FIDELITY.md) matched the
reference at shared fade times and preserved plant picking. Both
live-clock variants and the control differed on the first three frames.
The [larger refill test](RUNTIME_COVER_FIDELITY.md#does-changing-pooled-child-order-affect-the-image)
matched all 1,320 frame pairs, including 1,056 with reordering.
Revisit first appearance and interaction in dense overlapping cover
on the full routes before adoption. The [turn comparison](RUNTIME_TURN_MARKERS.md)
matched 5,676 frames. In a separate [driver study](RUNTIME_DRAW_COSTS.md)
all 4,397 blocking fence calls matched the prior submission.
The lighter trace still misses 10 ms on 3,421 of 3,625 frames if all
timed calls cost zero. Tie redundant writes to their consumers,
compare work entering the shared opaque list and test transparent
cost separately. Keep the four-light workload, high-clock runs,
replacement content and apartment crossings open. The observer
remains local and ineligible for qualification.
The [surface study](RUNTIME_SURFACE_WORK.md) found fewer commands
in all 3,557 matched positions with shared surface geometry, yet
both full routes missed 61 more often. Preserve the local trial.
Measure selection, buffer replacement and retirement independently.
Require unchanged moving views, positive collision recovery, resource
replacement and full-route timing under matched conditions. Fixed
views alone leave those requirements open.
Even removing the measured
cover and terrain times leaves both routes below the return criteria.
The [fixed-step trials](RUNTIME_TICK_TRIALS.md)
reconciled 7,218 ticks and confirmed the cost of publishing body transforms.
The full-body split preserved the sampled outcomes but gave mixed timings.
Keep the 48-body bare contact mismatch open. The [native view
batch](RUNTIME_VIEW_BATCH.md) matched sampled poses, contacts and 36
scripted 1080p images. It nearly halved explicit writes at two steps
per draw, but both 48-body single-step peaks worsened. Keep it local.
Measure direct changes from simulation and verify interpolation and
authoritative pose dependencies before replaying both routes.
The [spacing study](RUNTIME_SPACING.md) reproduced the effects of
navigation work timing on later damage. The native scan matched all
five per-tick streams under both recorded schedules, with lower median
spacing costs. Two schedule swaps still had higher peak host cost.
Keep the trials local. Test bounded service across groups, stale
decisions, application tick, save and connected authority before
returning to full-route qualification. Continue through shared queries,
coupled edits, simulation, saves, co-op and content scaling.
The [extension design](RUNTIME_EXTENSION_DESIGN.md) demonstrates
data-only packs using one saved and replicated owner. The
[native selection test](RUNTIME_NETWORK_SELECTION.md) matched packet
bytes and improved six synthetic cases. Sparse service was inconclusive.
The [per-peer batch](RUNTIME_NETWORK_SELECTION.md#one-batch-per-peer)
preserved ordering and payloads, with nine leads, five inconclusive
results and three longer worst rounds. Keep all trials local.
The [queue comparison](RUNTIME_NETWORK_CAPACITY.md) failed the
three-second drain check twice at the highest ordinary load.
Immediate motion delivery remains in place. Validate the first
limiting resource and age of received state for each workload.
Measure real session dispatch, loss,
reconnect, guest application, memory and equivalent-content cost
before enabling anything. No network or packaging saving is credited
toward solo rendering or overall frame qualification.
The [storage audit](RUNTIME_STORAGE.md) adds projected free-space
warnings and a read-only inventory. Co-op renderer caches accounted
for about 641 MiB of recent archive writes. Track per-role archive
growth at the next rendered suite and preserve the original cold
controls. Verify any warm reuse against storage, startup, first-use
timing and exact role isolation before changing the test lifecycle.
The [camera coverage trials](RUNTIME_PAGE_TRIALS.md) found a useful native
whole-page query at the settlement. Retain it locally. Per-draw lookup
lost time, the apartment view had no eligible pages and two image checks
were unstable. The [camera replay](RUNTIME_CAMERA_REPLAY.md) checked
individual wall hints on real camera paths over the final revision.
A cheaper search saved few submissions and the saved interval worsened
by 184 µs on average. Stop work on a dedicated camera worker. Revisit
only with a wider consumer and verified net savings. Live publication,
edits, other views and moving review remain unqualified.
The [scheduling replay](RUNTIME_PIPELINE_REPLAY.md) rules out a
physics-only split at the recorded costs. Screen a larger producer
against its actual consumption cost before adding a worker. Measure actual input age,
handoff work, expiry and draw tails before considering generalization.
The [water probe](RUNTIME_WATER_PROBE.md) preserved all paired packets
and shortened simple fills. Digs were mixed and the large wet cut used
a different solver. Keep the experiment local. Measure real receiver
and packet work, then repeat the full edit deadlines. A review-ready
world lacked two collision targets. The separate wait control passed.
Retain the immediate failure until target timing is demonstrated.
Both routes missed the 10 ms design budget. Close only with the
[route, reserve, parity and presentation evidence](RUNTIME_FRAME_PLAN.md#execution-and-acceptance)
for a stated workload and hardware cohort.

## 2026-12-14 - Settlement movement and camera turns

**Open.** The [Wild Forest settlement turn](../issues/runtime-performance/WALKING_LAB.md#settlement-turn-in-wild-forest)
covers a dense view near the recorded slowdown. Rendering and physics both
contribute to late frames. The depth test changed pixels, grouping resident
checks cost more work and grouping props missed the movement target.
The [16 m shadow update](../issues/runtime-performance/WALKING_LAB.md#tree-shadow-mask-at-the-16-m-crossing)
cost several milliseconds on two draws when reassigning the same texture.
Reuse remains a local trial because clocks varied and overall results were
mixed. The [renderer wait](../issues/runtime-performance/WALKING_LAB.md#repeated-turns-and-straight-travel)
also occurred during straight travel. Eight workers increased overall
misses. Keep the default scheduler and capture worker waits in the slow
draw. The [local shadow test](../issues/runtime-performance/WALKING_LAB.md#local-shadow-costs)
found redundant prop submissions. [Frame accounting and native lamp tests](../issues/runtime-performance/FRAME_PATH.md)
separate the first stall from subsequent catch-up frames. A relocated lamp
matched the original pixels. Movement results are mixed. Check edit and
retirement invalidation, preparation spikes and moving images. Require
[matched comparisons and visual
and interaction parity](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
on both routes before adopting a change.

## 2026-12-14 - Last World frame pacing

**Open.** The [continuous recorder](PLAY_SPIKES.md) passed the isolated
adjacent-hitch and shutdown check after a failed first teardown. The
[live measurements](../issues/runtime-performance/README.md#last-world-frame-pacing)
show both isolated long frames and sustained slow travel. Replay the affected
areas and equipment changes under comparable clocks, identify the costly
phases, then apply the [full route and parity gates](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
before adopting a fix. Normal 60 Hz play cannot establish uncapped 61 FPS
headroom. Keep the graphics, interactions and world quality unchanged.

## 2026-12-14 - Survival toolbelt icon contrast

The [before and after views](../issues/toolbelt-icon-contrast/README.md)
document the reported pale veil. The source check covers the five starter
items at 1080p. Review the revised icons in play and check other scales
and translucent addon art before extending that conclusion.

## 2026-12-14 - Player HUD packages

The [player HUD guide](PLAYER_HUD.md) covers the classic and optional
survival views, composition rules, comparison receipts and scope of the
visual checks. The source fixture covers 1080p. Before broader acceptance,
review other display sizes and the live survey during travel, then collect
matched world, GPU and memory measurements on the same route. The isolated
refresh comparison cannot establish those results.

## 2026-12-14 · Trader selection

The [food purchase check](../issues/town-loot-and-trade/README.md#selected-food-after-a-purchase) now opens Trade and verifies the selected row, the receipt and both inventory changes. The 1080p source case passes. Repeat at other scales before claiming broader visual acceptance.

## 2026-12-14 · Host movement and the FPS readout

The [reverse-order delayed walk](../issues/coop-item-input/README.md#delayed-walk-comparison)
failed the frame-time check. Independent analysis of the ordered draws
found a 3.92 FPS gain in the host's slowest 60 frames and a 3.24 FPS
loss for the guest. Keep the trial uncommitted. Profile guest scene
callbacks and terrain publication before retesting a replacement.

The [guest terrain cache trial](../issues/coop-item-input/README.md#guest-terrain-cache-trial)
cut host draw gaps over 33.33 ms from 205 to 70 in a one-minute
immediate walk. The guest reused 87 local records after a restart.
The delayed walk's slowest second and the guest's worst interval
regressed. The local change remains uncommitted. Profile cold terrain
builds, surface callbacks and physics catch-up. Repeat both cases
and check warm joins, memory and moving coverage on separate computers
before acceptance.

The [two-window CPU measurements](../issues/coop-item-input/README.md#cpu-spikes-after-joining)
show 185 of 205 host draw gaps over 33.33 ms in the first 15 seconds.
A stationary control reproduced the slowdown before walking. The guest
finished 159 terrain meshes in the first 30 seconds.
Separate local competition from server cost with a second PC. Identify
the blocking call in the guest's separate 548 ms frame before attributing
it to any subsystem. No performance change was accepted.

The [local camera trial](../issues/coop-item-input/README.md#first-person-motion-between-physics-ticks)
removed repeated camera positions in both completed host walks. The
guest matched 93 of 93 moving view samples. At 51.48 and 46.66 FPS the
host still had 149 and 349 intervals over 33.33 ms respectively. Another
run disconnected after a 4.32 s guest stall. The workloads differed.
Keep the trial local pending matched comparisons and visual review.

The [one-minute host walk](../issues/coop-item-input/README.md#host-movement-and-the-fps-readout)
reproduced stale host and guest FPS labels and uneven host rendering.
The local HUD fix reports draw rate and mean and peak frame times.
Before the camera trial, the HUD repeat measured 46.48 FPS versus 51.49
in the baseline.
Keep the runtime edits uncommitted pending matched comparisons.
Host movement smoothness remains open. Isolate the slow views with paired
CPU and GPU timing, including a guest on a second machine. Require the
[travel comparisons](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
before accepting any performance change, then repeat the connected walk.

## 2026-12-13 · Active zombie capacity

The [1080p island benchmark](FRAME_HEADROOM.md#active-zombie-crowds)
in `bee63990` recorded 6.57 FPS with 50 extra active zombies and 3.53
with 100. All moved. Every frame missed 58 FPS, and simulation fell
behind. The default remains six ordinary residents and 16 in encounters.
Reduce per-tick movement and presentation costs, then validate one
authoritative pool and complete host and guest updates. Repeat the
full-quality route comparisons and the capped and uncapped checks
before raising the limits. Two-machine verification remains open.

The [first optimization trials](FRAME_HEADROOM.md#first-50-zombie-optimization-trials)
reached 20.54 FPS in the best capped island run. The version that
restored hidden parts during damage recorded 14.30 and 17.45 FPS.
It also missed more arena frames. All experimental runtime changes
were removed. Use the timing and pose checks in `8e72b036` when
isolating capsule movement and draw submission. Verify active changes
to world geometry before sharing readiness work.

The [next movement and rendering trials](FRAME_HEADROOM.md#capsule-movement-and-skinned-rendering)
reached 28.12 and 28.53 FPS with 50 extra zombies. Both sustained 60 Hz
physics but missed 58 FPS on every draw. A 31.32 FPS variant changed
three walking images. No runtime trial remains installed. Use the
[movement checks](FRAME_HEADROOM.md#comparing-movement) in `f84b7558` to
compare stair and crowd contacts. Resolve live pursuit variation, test
changes to terrain during movement and cut the combined 23.07 ms per
tick and draw before repeating the full route and multiplayer checks.

[Parallel clip evaluation and movement trials](FRAME_HEADROOM.md#parallel-animation-and-island-movement)
reached 43.16 FPS on the island but repeated at 28.49. The
[animated stair replay](FRAME_HEADROOM.md#animated-stair-replay) in
`e33d47ce` matched body and pose hashes under fixed inputs. Live
replay, dynamic ragdoll clearance, a lost actor, a one-second stall,
moving visuals and stable frame times remain open. No runtime trial
was promoted. Compare equivalent clock and scene loads, establish
why an actor retired, and validate contact timing through damage and
edits before retesting the full routes.

[Instrumented island repeats](FRAME_HEADROOM.md#island-repeat-variability)
showed that GPU time recovered when the other game closed, while CPU
load and extra physics steps still varied. The 50-actor control needed
10.30 ms per tick plus 11.83 ms per draw outside physics. Reduce the
cost of live contacts, group updates and draw submission together,
then require equivalent load, unchanged images and the full route and
multiplayer checks. The new diagnostics leave gameplay unchanged.

[Blocked walking and contact trials](FRAME_HEADROOM.md#blocked-walkers-and-animation-timing)
reached 49.12 and 50.61 FPS in separate capped trials. The repeat
still missed 58 FPS on 424 of 608 frames. The [compression replay](FRAME_HEADROOM.md#compression-replay)
checks per-actor stop and restart, motion, pose, contact order and
damage timing. Keep the existing runtime until live pursuit, changing
geometry, contact transitions, full-quality travel and multiplayer
pass with consistent headroom. The next comparison needs time spent
in the initial approach separated from the blocked phase.

## 2026-12-13 · Saint Brigid Cathedral sleepers

In `87e3f0f7`, newly generated cathedrals have 40 sleeper positions across
five levels. The shared encounter limit remains 16 active bodies. Existing
saves and the smaller church are unchanged. The [building population record](../issues/building-zombie-population/README.md#saint-brigid-cathedral)
links the normal Metropolis plan, furnished placement checks, guest
animation captures and fresh-process population replay. A full browser
journey and packaged two-computer session remain open. Check approach,
wake timing, crowd frame times and persistence after reconnect before
accepting the encounter in live play.

## 2026-12-14 · Guest controls after digging

The [guest freeze](../issues/coop-item-input/README.md#guest-stuck-after-digging)
recurred after the queue retry fix. The host waited 53.993 seconds for
confirmation of view 3. Local tests reproduced two waits during scene
installation. A distant water mesh could hold up a nearby dig, and distant
terrain could require collision outside the guest's loaded area. Both
regressions now pass. The original host log lacks the guest's exact stage.
Repeat with both games updated on the affected internet connection. Verify
walking and gathering after each edit by either player. Match any new
`session.peer_view` report to the host's next `input` for that revision.

The [host chat log](../issues/coop-item-input/README.md#host-chat-reports)
now records public reports with the same clock as gameplay events. Local
guest and host checks passed. The old logs lack chat, so further reports
from the original session remain unknown. Verify name filtering after
disconnect on the next two-computer run before the logs rotate.

## 2026-12-14 · Host digging and player visibility

The [follow-up investigation](../issues/coop-item-input/README.md#host-digging-while-a-guest-watches)
reopened the December 13 result after the host lost sight of the guest
in Wild Forest. Testing the opposite direction alone had missed losses
during host digging. A paired run found 136 missing frames on the guest
and a later movement gap of 27.508 s. A repeat with separated motion
still lost 23 frames on the guest during a 594 ms host pause.

Existing remote poses can now cross an outstanding world update while
local physics remains fenced. Only accepted server ticks can age a
missing actor beyond three ticks of extrapolation. This replaces the
temporary two-second hold. Explicit retirement and stale individual
actors remain covered.

The [final local session](../reports/coop_gameplay/s05_hud_scene/20261213T222139Z/run.json)
passed 56 host and 223 guest checks. Two actual host excavations and
a three-second pause included 341 camera checks with the guest in
frame. The guest saw the host in all 538 sampled frames despite a
732 ms update gap. No missing body was recorded through subsequent
gathering on either side. The [compilation check](../reports/project_script_compilation/7533787a935dea7704e9e6b484f13286067eaaaeaeb45a62e934d9554082db55/run.json)
covered 1,932 scripts.

**Still open.** The reproduced losses were in the guest window. The
host uses a physical guest body and never lost that model in the
Island tests. The protected runner only accepts its pinned Island save.
Use the new host visibility, obstruction and movement events to match
any recurrence in Wild Forest to its precise camera and terrain state.
Require reproduction and a matching host verification before closure.
Separate-computer testing and the cause of the earlier long collision
wait remain open.

### 2026-12-13 · Player visibility through terrain edits

The [motion regression](../issues/coop-item-input/README.md#players-disappearing-during-terrain-edits)
reproduced the loss of an avatar during a 750 ms world update. The guest
holds the last drawn transform while waiting for the replacement world
view, with a two-second limit from the last accepted tick. Fresh movement
resets the display clock. Ordinary expiry and movement validation remain
in force. The three focused suites passed 108 checks. The
[two-process Island test](../reports/coop_gameplay/s05_hud_scene/20261213T213954Z/run.json)
found zero hidden characters in 851 host and 1,219 guest frames through
gathering, terrain mining and building. The guest joined in 28.626 seconds
on this run. The issue links the earlier failed installation and the
original playback failures. [Compilation](../reports/project_script_compilation/7212fd05dd640040a2e4f8143280dec2a27bf261c42759992487ce778e1567cb/run.json)
covered 1,932 scripts and the generated API reference matched.

The guest did the digging in this earlier local run. The December 14
follow-up above supersedes its timeout and adds the host digging case.

## 2026-12-13 · Nearby player and zombie feedback

The [multiplayer feedback checks](../issues/coop-item-input/README.md#nearby-player-and-zombie-feedback)
cover spatial footsteps, held torches, reloads and cancellation, zombie
voices, contact effects, two walking clips, shared ground-cover previews
and third-person driving. Shared tool hits also alert nearby residents.
The [rendered control](../reports/checks/20261213T211022359224Z/run.json)
exercises the listen host and a simulated observer. The
[Island repeat](../reports/coop_gameplay/s05_hud_scene/20261213T210733Z/run.json)
passed 50 host and 217 guest checks in two processes on one PC.
The guest completed one reload without a stale second request.
All protected entries matched. The first run's out-of-range torch
check, duplicate reload and earlier control failures remain linked in
the issue. [Compilation](../reports/project_script_compilation/05350ae99bfbe4a51caa8b5414a49c21d5c75748ed1ba6a138d93b89d88cc478/run.json)
covered 1,932 scripts. The generated API reference matched. The
[audio runtime](../reports/checks/20261213T211235437445Z/run.json)
passed 52 checks including voice limits, muting and loop cleanup.

The guest took 37.635 seconds from connecting to joined, above the
30-second target. Startup performance remains open. Repeat on separate
machines with both players taking turns, compare playback over speakers
and verify the interrupted poses and distance falloff under network delay.

## 2026-12-13 · Multiplayer shot sounds and surface marks

The [shot feedback regression](../issues/coop-item-input/README.md#silent-shots-and-missing-surface-marks)
exposed a gap in the previous playback check. A voice could report that
it was playing while the weapons mixer received silence. The session now
owns the simulation tick while spatial audio and mark timers keep running.
Nearby guests receive the host's confirmed surface, material and orientation,
including the firing guest. Soil, sand and snow now take a softer mark.

The [original mixer failure](../reports/checks/20261213T202237843119Z/run.json)
and [rendered control](../reports/checks/20261213T203848694029Z/run.json)
cover the listen host and a simulated observer. The
[transport test](../reports/checks/20261213T202747867522Z/run.json) covers
ordered ENet delivery. A [two-process run](../reports/coop_gameplay/s05_hud_scene/20261213T203546Z/run.json)
passed 47 host and 214 guest checks. Both mixers registered sound and
the inspected guest captures show the placed brick and terrain marks.
[Compilation](../reports/project_script_compilation/79f9fe9b21a2a708cd1929317833fc769a8c5cd2b1628d26a0520d0ca2f40bce/run.json)
passed for all 1,932 scripts and the regenerated API reference matched.

Compare speaker levels and the appearance of the marks
on two physical machines when available. Both players should hear a single
report per nearby shot and see one mark at each static impact.

## 2026-12-13 · Shared zombie searches

In `b85d5850`, players can [search nearby fallen zombies](../issues/coop-item-input/README.md#searching-defeated-zombies-in-shared-play)
with **E** on a listen server. This also fixes the host's storage timeout,
repeated requests and an interaction conflict with parked cars. The
[session](../reports/coop_gameplay/s05_hud_scene/20261213T121719Z/run.json)
passed 43 host and 198 guest checks with an empty-cache join of
29.511 seconds on one PC. The focused suites passed 2,148 assertions.
[Script compilation](../reports/project_script_compilation/934a11ce04a7660a63ad2c81f417bd0aa1a24b81f87bb7f6b06ddb8d0ee4085b/run.json)
covered 1,932 scripts and the generated API reference matched.

The saved-body and inventory tests cover competing claims, a native
save round trip, and delivery to late viewers in simulation. On two
computers, repeat a simultaneous withdrawal, save, restart and reconnect.
Compare the same body, the remaining stack and both private inventories.
The current test uses a single host and guest on one PC and checks late
arrivals separately. Dedicated hosting remains unqualified for this flow.

## 2026-12-13 · Multiplayer presentation

In `e2eca40d`, the [observer and placement checks](../issues/coop-item-input/README.md#nearby-player-effects-and-placement-previews)
cover material effects, spatial voice requests, reloads, firing and sustained preview
visibility. The [Ranger checks](../issues/developer-spawn-catalog/README.md#2026-12-13--driving-camera-and-wheels)
cover the independent camera and replica wheels. The normal two-process
session passed 231 checks. Its empty-cache join took 31.835 seconds.
[Compilation](../reports/project_script_compilation/33727b444d715bf62ee41d292a4da127f91bf1e0a9841dc68e9b9bf378460e36/run.json)
covered 1,932 scripts. The API reference regenerated and verified.

These tests ran on one PC. When two machines are available, compare
audio levels, animation timing, close-obstacle camera behavior and
reverse wheel travel with each player taking a turn driving. Keep the existing
[gameplay limits](../issues/coop-item-input/README.md#remaining-work) open
until those cases have evidence.

## 2026-12-13 · Frame stability and richer simulation

[Frame time and world scale](FRAME_HEADROOM.md) tracks the agreed work on
crossings, shared preparation budgets, reuse of world queries, simulation
tiers and content scaling. The 61 FPS and 20% headroom gates are open.
The [rejected trial](FRAME_HEADROOM.md#rejected-trial-of-13-december-2026)
had worse slowest 60-frame rates on both routes. The experimental runtime
and binaries were removed from local integration. Require repeatable gains
without regressions before committing any successor. Moving visual parity,
RAM warnings, integrated density and persistent simulation remain open.

## 2026-12-13 · Ground cover and storage follow-up

[Ground cover filtering and locality](WORLD_RENDERING_CONTRACT.md#ground-cover-filtering-and-locality)
separates exact record work from the opt-in scheduling change. The latter
needs repeated matched-clock improvements and moving visual review with
unchanged terrain, silhouettes, collision, picking and coverage before
promotion. The full frame target, RAM warnings and player review remain open.

The [read-only pack experiment](BINARY_WORLD_FORMAT.md#indexed-model-experiment)
verified 8,456 original model blobs. Native indexed save and multiplayer reads need
bounded lookup, interrupted-write recovery, current/backup and active read
leases, corruption and repair tests, old-save fallback and matched cold and
warm measurements first. Do not migrate player saves on the strength of a
format experiment. Shared world queries and GPU range uploads beyond cover
remain open until profiles show repeated work and parity under edits and travel.

## 2026-12-13 · Building verification storage

[Duplicate fixture retention, repeated admission and release check reuse](DEVELOPMENT_RETENTION.md#building-release-check-reuse-2026-12-13)
cover the building suite. The failed dependency check is retained. The next
two suites passed with one verified fixture. Future test families need their
own exact member lists and restoration checks before adopting the same lifecycle.
No world, graphics or player-data change in this milestone.

## 2026-12-13 · Window resize quality

The [Windows resize fix](../issues/windowed-mode/README.md#smooth-window-resizing)
applies the 16:9 lock before Windows changes the client area. All eight
handles kept their opposite edges fixed. The built-in menus scale immediately
and adjust font sizes after a pause. This supersedes the [deferred lock](../issues/windowed-mode/README.md#locked-window-resizing)
for native drags. On the next foreground run, check for vibration during slow
mouse drags, across monitors and after restoring a maximized window.

The user rejected the [forced redraw](../issues/windowed-mode/README.md#redraw-during-growth)
in cce1777e. Dragging felt worse and the black strip remained. The window
again uses normal frame delivery. Confirmed zero extra draws and a filled
corner on the next frame. Before another change, compare the visible edge
and pointer in foreground recordings of a menu and loaded world. Both 1080p
reruns kept occlusion off, missed the frame-time target and raised RAM
warnings. The saved route had a 132.782 ms hitch in fullscreen. On the next package build, repeat the resize and F11 checks on a
foreground desktop at multiple DPI settings. Confirm readable labels, aligned
clicks and restored fullscreen sizes. Earlier package evidence covers mode
selection only.

## 2026-12-13 · World browser Quit

[Quit timing and cancellation checks](../issues/browser-responsiveness/README.md#browser-quit)
show the window minimized in 7-10 ms. Process shutdown still takes about
0.21-0.24 s without a long-running job. The minimized draw stall reproduced
with simulated jobs and passed after the fix. On the next foreground run,
check immediate dismissal and eventual process exit during real generation
and photo capture. The isolated checks used no saved world for either job.

## 2026-12-13 · First menu input

The [direct game startup comparison](../issues/browser-responsiveness/README.md#direct-game-startup-2026-12-13)
measured median time to first Survey input at 1.28 s, down from 1.75 s.
The linked checks cover all five themes, addon menus, invitation joining,
creation and Continue Last World. Cold Steam launch and packaged fallback
image review remain open. The pre-existing gameplay index mismatch is
recorded with the source checks.

## 2026-12-12 · Host impacts and local join timeout

The [host contact regression](../issues/coop-item-input/README.md#missing-tool-impacts-while-hosting)
reproduced four absent bursts followed by a blocked swing before the
guest channel opened. The host now assumes its gameplay role when its
profile binds. Six alternating terrain and block contacts passed. Check
the visible effects with real mouse input on the player's world.

The [138-second join investigation](WORLD_LOADING.md#reported-138-second-timeout)
records the remaining timing risk, the interrupted test and the verified
restart pair. The cached join reached play in 22.728 s and the empty
cache took 33.079 s. Repeat the affected world and capture the waiting
stage on any recurrence. There is no two-computer timing qualification.
The run used the [additive protection receipt](../reports/coop_gameplay/s00_protection_reconciliation/20261212T213916Z/run.json)
with all 4,579 original entries and the current 17 additional entries.

## 2026-12-12 · Shared gameplay follow-up

[Player-facing instructions](MULTIPLAYER_HOST_JOIN.md#driving-zombies-and-item-actions-on-a-listen-server)
and the [issue record](../issues/coop-item-input/README.md#shared-gameplay-follow-up)
cover on-foot PvE, health and safe return, map and water controls, trade,
the first expedition and reinforced doors. The original host keeps its
existing storage owners. Guests use world-specific profiles. New code is
0BSD and there are no new assets.

The [join timing follow-up](WORLD_LOADING.md#gameplay-follow-up-on-december-12)
records a slow cached join, the arrival queue regression and the latest
measurements. The supported additive guard at
`reports/coop_gameplay/s00_protection_reconciliation/20261212T203519Z`
retains all 4,579 original digests plus the 17 additional entries for
this run. An earlier protection preflight refused changed supplemental
entries before launch. Personal saves and the default manifest stayed intact.

Further parity requires the following work.

- [Party tracking](../issues/coop-item-input/README.md#party-tracking)
  links teammate names, HP and distance to matching map and compass
  badges. The same confirmed profile rejoins its party on a running host.
  Repeat a full disconnect and leader transfer on two computers.
  [Shared markers](../issues/coop-item-input/README.md#shared-map-markers)
  let members follow one another's named icons without importing personal
  markers. Local checks covered editing, late joins, older saves and removal.
  Review crowded labels and delivery during travel on two computers.
- [Shared quests](../issues/coop-item-input/README.md#shared-location-quests)
  show who needs pack space and how many targets remain. Use Y or N for
  invitations. Any member can activate a single reservation at the
  location, with one claim per eligible player. Large guest catalogs are
  bounded by private storage. The [world browser](../issues/coop-item-input/README.md#party-tracking)
  retries network loss with a one-use invitation to return to a retained body.
  Verify cancellation, delayed return and restored guidance on two computers.
- [Server and party chat](../issues/coop-item-input/README.md#server-hud-and-admin-access)
  keep separate drafts and histories. Typing blocks movement. The server
  sends party messages only to members and omits them from public chat logs.
  Players shows ping and quality. Confirmed profiles can retain admin grants.
  Review announcements, autosave messages, remote headlamp direction and
  delayed chat on two computers. Check late joins and partial damage using
  the [board synchronization test](../issues/coop-item-input/README.md#door-motion-in-shared-play).
  Admins can use Destinations, map travel and local diagnostics. A saved
  island run covered guest travel and cancellation after role removal.
  Check distant arrival and correction with two networked computers.
- [Multiplayer door motion](../issues/coop-item-input/README.md#door-motion-in-shared-play)
  passed 102 local construction checks on December 14. Verify both
  perspectives, mid-swing joins, obstruction and reconnect on two machines.
  Joining clients receive current board counts in pages. Damage updates
  those counts while the server keeps its lock records private.
- [Shared zombie searches](../issues/coop-item-input/README.md#searching-defeated-zombies-in-shared-play)
  now have local coverage for two viewers, one claim, persistence and
  late delivery. Verify a restart and reconnect across two machines as
  described in the December 13 follow-up.
- [Rowboat shape and handling](../issues/rowboat/README.md) covers the skiff,
  launch height and a short native basin trip. Review steering, braking and
  camera framing on a real lake, including a shallow bank and both clients.
  The existing shared seated pose and remote snapshots lack a rowing cycle.
- [Shared vehicles](../issues/developer-spawn-catalog/README.md#multiplayer-passenger-seats)
  show equipped clothing on the Ranger and rowboat seats. Local rendered
  checks cover the actual boat benches and late boarding. Verify
  late joins, disconnects, camera recovery and shoreline exits on two computers.
  Town rides use the host's route follower and the booking player's purse.
  Verify full drives, refunds on early exit, unclaimed reservations and
  restart on two machines. The expedition passenger can reboard at the
  mine. Local checks cover free return, stopping, and disconnect. Verify
  the two road legs and pickup in a live world on both computers.
- [Shared quest resets](../issues/coop-item-input/README.md#shared-location-quests)
  preserve player changes by default. Hosts and admins can explicitly
  reserve full site replacement with the saved original. Any party member
  can start the reserved reset. Verify interruption, recovery, concurrent
  edits, rewards and persistence across two machines using the
  [paired checklist](COOP_TWO_COMPUTER_VALIDATION.md#party-and-vehicle-follow-up).
- Verify remote use across two physical computers and compare shared
  effects, private health, stock, inventory, saves and rejoin behavior.
  Dedicated servers need the equivalent simulation owners before they
  can use these listen-server paths. No dedicated or two-computer
  qualification is claimed.

## 2026-12-12 · Local joins with a populated cache

Two client logs showed 64.223 s and 64.067 s. Changes in `45bc3bd8`,
`f31ee1bb`, `5b1cd7e2` and `ded0aff9` reduce cache file opens, explain
local verification, leave resident startup to the host and prioritize
missing structure data. New code and tests use 0BSD. No assets changed
for this work.

[Measurements and retained checks](WORLD_LOADING.md#repeat-joins-with-a-populated-windows-cache)
include a failed client zombie timeout, a 39.753 s repeat with a long
boulder wait and the final two-process run. The latter reached shared play
in 28.543 s empty and 28.392 s after restart. Both are below 30 s for
that pair only. [Player confirmation](../issues/join-dialog-lifecycle/README.md#repeat-joins-with-thousands-of-cached-products)
remains open. Repeat with the original client cache after idle time,
record request through joined and compare verification and scene times.
Review the progress text in the browser. Physical-device and internet
acceptance remain separate.

## 2026-12-12 · Listen server gameplay

The relevant commits are `bf6be9e2` for the native seat binding, `e5abd8a6`
for item actions and `af63b7e3` for shared simulation and regression tests.
The changes use original Codex-assisted 0BSD code and existing game assets.

The [shared controls](MULTIPLAYER_HOST_JOIN.md#driving-zombies-and-item-actions-on-a-listen-server)
cover a single driver per vehicle, server-side zombie targeting, per-player
reloads and paid barrel placement. The host keeps the 60 Hz session clock.
Native movement follows a local vehicle binding until the host parks it.
The host runs the existing resident pool and navigation budget, then sends
the current actors and their animation clips. Joining clients only display
these residents. The test drives the Ranger. Other adapters, including
boats, still need their own driving, parking and late-join trials.

Receipts under `reports/checks/` record the following checks.

- `20261212T193213714122Z` passed 52 isolated desktop checks. It exercised
  the on-screen controls, a second physical player and separate profile,
  seat competition, disconnect, forced AI pursuit, contact routing, reload
  totals, placement costs and simulated client views. It also checked the
  proximity index for a vehicle already in a checkpoint. The launcher
  confirmed the saved island was unchanged. It reported a 4.01 GiB RAM
  warning. This run does not establish a performance target.
- `20261212T193111991862Z` passed 47 headless checks and preserved the
  fixture. The earlier attempt `20261212T192800123630Z` could not capture
  a mouse to move on foot. The headless branch now submits native samples
  at the session input port. Desktop coverage still uses keyboard events.
- `20261212T192540416874Z` passed the native movement regression including
  prediction and neutral controls on input loss. `20261212T193323773760Z`
  passed 171 loopback transport checks with full vehicle and zombie frames
  after the storage refusal in `20261212T193300771254Z`.
- Controls, inventory, construction, character presentation, the toolbelt,
  G input, physical drops, universal drops and carried objects passed in
  `20261212T192150867157Z`, `20261212T192159238404Z`, `20261212T192206043378Z`,
  `20261212T192213843527Z`, `20261212T192222082112Z`, `20261212T192245911633Z`,
  `20261212T192308228504Z`, `20261212T192317474170Z` and `20261212T192552684938Z`.
  The first carried-object retry `20261212T192324564082Z` exceeded the
  reports allowance before launch. The supported retention pass archived
  superseded logs, leaving receipts and saved worlds in place.
- The generated API reference passed its freshness check. The full script
  compiler forecast exceeded the reports budget by 655,040 bytes before
  launch. Repeat after normal retention makes space. No cap was raised.

The [item report](../issues/coop-item-input/README.md) and
[vehicle and zombie report](../issues/developer-spawn-catalog/README.md)
retain the original failures and two-computer reproduction steps. The
additive guard above allowed the one-machine restart campaign to run
while preserving the historical manifest. Repeat the individual actions
with real remote input, widely separated players, adverse network
conditions and a save/restart. Compare positions, seat release, hostile
contacts, inventory and obstacle counts on both screens. Visual review
and full restart qualification for these actions are pending. The
[gameplay follow-up](../issues/coop-item-input/README.md#shared-gameplay-follow-up)
supersedes the original connection-only health, in-place recovery and
missing primary action limitations. Dedicated simulation still needs
equivalent world, merchant, resident and player owners.

## 2026-12-15 · Apples and loose town supplies

The [food and reading rules](GAMEPLAY_EXPANSION.md#loose-food-and-reading-material-2026-12-15)
cover new districts and an owner-approved pass in older writable towns. The
[item review](../issues/held-item-colors/README.md#loose-town-supplies) tracks
the new models and scoped checks. At the next approved world playtest,
first open a legacy save without approving supplies and check unchanged
tables and storage. Confirm Town supplies on that save, then sample
furnished buildings there and in a new town. Check that
the food and books are visible, reachable and varied, then save after
collecting them and confirm the same tables remain empty on restart.
Repeat with two clients to check matching visuals and a single transfer.
Room fixtures do not establish the frequency across a whole island.

## 2026-12-15 · Held items, placement and drops

The [item standard](ITEM_DROP_STANDARD.md#what-goes-in-the-hand) separates
gathered resources from construction materials and objects. See the
[comparison and review checklist](../issues/held-item-colors/README.md)
for palm measurements, placement feedback and pickup checks. Review the
new views with the player and compare first-person and observer views
on two clients before closing visual acceptance. Fitting the existing
hand pose to a mesh does not certify every finger during movement.

## 2026-12-12 · Server chat, admin tools and held materials

[Server controls](MULTIPLAYER_HOST_JOIN.md#names-chat-and-server-admins)
landed in `31e8b33c` with [input evidence](../issues/coop-item-input/README.md#server-hud-and-admin-access)
in `3180b43b`. [Held-item materials](../issues/held-item-colors/README.md)
changed in `7cbc37ff`. The user supplied a placement sketch for the chat
panel. The work uses original Codex-assisted 0BSD code and existing in-project
art. No new external artwork or dependencies were imported.

Local receipts under `reports/checks/` cover the following scopes.

- `20261212T185716716882Z` passed 29 isolated desktop checks. The headless
  run `20261212T185633219359Z` passed 24. Both preserved the pinned island.
  The earlier temporary host lacked a verified identity and checkpoint.
  The launcher now verifies the existing pinned read-only fixture. The
  headless attempt `20261212T185431393568Z` lacked pointer capture for T
  and F1. The rendered checks exercise those keys and the headless checks
  exercise the corresponding commands.
- `20261212T185406863955Z` passed 41 browser checks. Real loopback ENet
  `20261212T185212473376Z` passed 168 checks. Controls, inventory, construction
  and presentation passed 102, 60, 74 and 45 checks respectively in
  `20261212T185222175401Z`, `20261212T185230196198Z`,
  `20261212T185237264233Z` and `20261212T185245413900Z`.
- Toolbelt, G input, physical drops, universal drops and carried objects
  passed 38, 33, 196, 1,273 and 257 checks in `20261212T185254353610Z`,
  `20261212T185318391354Z`, `20261212T185340578891Z`,
  `20261212T185349511086Z` and `20261212T185356466629Z`.
- The API reference check and 33 launcher and retention tests passed.
  Compilation receipt `reports/project_script_compilation/e1e293a9dbc60dc93861502e53ab75b2004e13798c960208c8d88ee52a40008f/run.json`
  passed 1,929 scripts with stable inputs. A repeat after the test driver
  separated headless commands from rendered input exceeded the reports budget
  by 14,462 bytes before launch. The changed driver passed both focused runs.
  Repeat the full script check when normal report capacity allows.

[Spawn reliability](../issues/developer-spawn-catalog/README.md) covers
host-created residents and presentation on joining clients. See the later
listen server checks above for creature behavior and driving.
Remote admin placement, reconnect and visual checks on two computers remain
open. See the linked issues
for the required evidence. The broad campaign remains blocked by a historical
protected-data manifest mismatch. Reconcile it before rerunning the campaign.

## 2026-12-14 · Failed internet join

**Partial.** The [reported listed joins](../issues/join-dialog-lifecycle/README.md#listed-internet-join-returns-to-the-buttons)
reached the host three times. The old log lacked the guest's reason and
transfer phase. The [join log](MULTIPLAYER_HOST_JOIN.md#tracing-a-failed-join)
now records both. Three subsequent internet attempts reported a native
mismatch. One locally rebuilt host library differed from Git. The
[pushed multiplayer launcher](MULTIPLAYER_HOST_JOIN.md#playing-from-a-windows-checkout-with-local-edits)
loaded the eight expected libraries and passed the local receiver check.
The [Windows launch check](../issues/join-dialog-lifecycle/README.md#windows-launcher-stopped-before-startup)
also passed with Git absent from PATH and a concurrent edit during startup.
The isolated desktop showed the retained error. The subsequent host log
recorded active play after 18.526 seconds and a later peer departure. Repeat on
the affected route with matching current builds and confirm a verified cache,
an active player on both sides and slot release. Keep the internet and
two-device checks below open until that evidence is available.

## 2026-12-12 · Public server browser

[Hosting and joining](MULTIPLAYER_HOST_JOIN.md#public-listing-and-reachability)
now use a dedicated Forge room, with public hosting and optional UPnP enabled
by default in the Multiplayer UI. The host still has to press **Host this world**.
The [implementation and checks](../addons/hub/README.md#checks) are original
0BSD game code. No new runtime library or asset was imported.

The following local receipts are under `reports/checks/`.

- `20261212T181511686248Z` passed 37 checks, including isolated live Forge
  registration, refresh and removal, simulated gateway lease and refusal,
  real loopback ENet admission into checkpoint preparation, and cancellation.
  The first attempt `20261212T180247747363Z` used an incomplete test clock and
  captured freed test nodes. The corrected test uses real world contexts and
  weak references. `20261212T181306460559Z/servers.jpg` was inspected with
  synthetic rows. `20261212T181027776196Z` passed saved-world responsiveness.
- `20261212T180834976926Z` passed Host, private invitation, movement, menu and
  Leave controls with the pinned M05 island read-only. Fixture hashes matched
  before and after. Temporary worlds in `20261212T180105514065Z` and
  `20261212T180351483449Z` lacked a persistent identity or verified checkpoint.
  The first pinned run `20261212T180628903622Z` exposed HUD activation under
  the open menu. The local driver now reapplies the existing menu guard on bind.
  This focused run does not qualify the historical M06 suite, whose broader
  protection manifest differs from current local data.
- Transport `20261212T180421046603Z`, universal drops `20261212T180919255291Z`,
  physical drops `20261212T180927463043Z` and G input `20261212T180936883682Z`
  passed. The [retention record](DEVELOPMENT_RETENTION.md#server-browser-checks)
  describes the archived attempts.

**Open verification** requires two computers on independent networks and a
router the maintainer can test. Confirm a fresh listing, actual UDP lease and
renewal, join through world download into play, slot release, removal on Leave,
expiry on disconnect, and manual forwarding with UPnP off. Record both sides
without addresses or invitations. The live Forge test used synthetic endpoints.
No live router, relayed path or WAN gameplay result is claimed.

## 2026-12-12 · Remote player pose and co-op prompts

[Remote visibility and facing](../issues/multiplayer-movement-presentation/README.md#remote-facing-and-visibility-during-edits)
now survive short world updates in the native regression. Confirm live grass
removal on both screens at the next local join.
[Co-op item input](../issues/coop-item-input/README.md) now includes shared
furniture, terrain and ground-cover placement, unlocked doors, repairs and
consumables in `d57e1a8f`. The construction and rendered input suites passed
74 and 38 checks respectively. Repeat with a fresh host and peer, then save,
reconnect and compare costs, door poses and terrain. The saved-world runner
originally reported only 336 entries. See the updated pinned comparison
above for the current 4,596 entries. Keep the two-device
gate open until an admitted fixture and independent machines are available.
The [remaining gameplay scope](../issues/coop-item-input/README.md#remaining-work)
tracks live verification of barrel placement and reload.

## 2026-12-12 · Co-op toolbelt wheel

The co-op driver now lets the enabled toolbelt receive wheel events.
All 12 input checks passed in a temporary world. A fresh local session is
still needed to confirm physical scrolling on both sides of a join.
[Reproduction, evidence and remaining verification](../issues/coop-toolbelt-wheel/README.md).

## 2026-12-12 · Streaming occlusion

The game now follows the viewport's occlusion setting. In three uncapped
Wild Forest pairs, pooled throughput rose from 65.89 to 81.37 FPS and
the over-budget share fell from 34.0% to 8.5%. GPU clocks were unmeasured
in these runs. **90–120 FPS and violation-free 61 FPS remain open.**
[All frames, controls, tradeoffs and return criteria](WORLD_RENDERING_CONTRACT.md#streaming-occlusion-and-frame-time).

[Apartment street and town sign paging](WORLD_RENDERING_CONTRACT.md#apartment-street-and-town-sign-paging)
tracks a separate first-use stall on the seventh town name. The catalog
replay passed. Cold loading and zero late frames remain open.

<!-- M07-CURRENT-START -->
## M07 · 2026-12-12 · Terrain reuse and character entry

**Terrain and character setup work reduced. Stable 61 FPS remains open.** Wild Forest averaged 58.53 FPS with the 60 FPS cap. Uncapped, 570 of 2,123 frames exceeded 16.39 ms. No matched FPS gain.

[All movement runs, limitations and remaining work](WORLD_RENDERING_CONTRACT.md#terrain-reuse-and-character-entry).
The terrain comparison recorded 147 fewer tile builds during movement at the same final
544 active collision cells. The repeat character test used less time per
mesh pass but added a median frame to admission. Cold admission and the
terrain cache budget remain open. No quality, shadow, distance or frame cap
changes. [Focused checks](../reports/coop_gameplay/s06_aoifocus_mesh/20261212T154828Z/run.json) and
[script, API and binary checks](../reports/coop_gameplay/s06_presentation_closure/20261212T160202Z/run.json) passed. All 11,740
protected files matched. Unstable clocks prevent a paired speedup claim.
Keep severe impairment, stable 61 FPS and physical validation (0/12) open.
No commit or push.

## M07 · 2026-12-12 · Terrain visibility and distant buildings

**Terrain visibility now rechecks installed surfaces after changes. Stable 61 FPS remains open.** Wild Forest averaged 59.01 FPS in normal play. Uncapped, 538 of 2,178 frames exceeded 16.39 ms. No quality, shadow or distance changes.

[Visibility controls, rejected shortcuts and timings](WORLD_RENDERING_CONTRACT.md#terrain-visibility-and-distant-buildings).
All 721 terrain, navigation and actor checks passed. Also passed 46 Python tests, 1,918 script compilations, API generation and 16 native signatures. All 11,740 protected entries matched. The alternating diagnostic
retains a 7.8 s stall. Its cause is open. Checkpoint 197f4305 contains
the earlier performance lab and model query changes. This follow-up remains
uncommitted. Impaired joining and twelve physical computer cases remain open.

## M07 · 2026-12-12 · Movement and structure collision

**Structure readiness queries took 33% less time per call on the saved route. Stable 61 FPS remains open.** At the normal 60 FPS cap the run averaged 59.96 FPS, with 57.34 across its slowest 60 frames. Uncapped, 171 of 2,912 frames exceeded 16.39 ms. GPU clocks differed between tests.

[Native checks and saved movement](WORLD_RENDERING_CONTRACT.md#movement-and-structure-collision).
All 176 focused Godot assertions, 72 Python tests, 1,918 script compilations, API generation and 16 native signatures passed.
All 11,736 protected entries matched. The strict frame budget, impaired
join and twelve physical computer cases remain open. No commit.

## M07 · 2026-12-12 · Performance lab

**Performance lab ready for local movement checks. The lightweight route averaged 55.1 FPS and missed the 61 FPS target.** The slowest 60 frames averaged 44.0 FPS. Both diagnostic views returned to identical pixels, draw calls and primitive counts. The local host and client passed the 128 m route. Movement stalls remain.

[Use the developer menu or command line](WORLD_RENDERING_CONTRACT.md#performance-lab).
All 72 Python checks, 1,918 script compilations, API generation and 16 native signature checks passed.
Normal renderer settings, distance and save data are unchanged.
Stable 61 FPS, impaired joining and all twelve two-computer cases remain open.
The commit stays blocked.

## M07 · 2026-12-12 · Ground cover and camera position

**The player route did not reproduce the extra 549 ground-cover draws. Stable 61 FPS remains open.** Preselected instances matched both views and saved 0.15–0.20 ms of GPU time under the 60 FPS cap. Combining distant groups changed pixels. No game change was accepted.

[Physical movement and image checks](WORLD_RENDERING_CONTRACT.md#ground-cover-during-physical-movement).
All 8,537 movement samples are retained. The candidate buffers
were prepared outside timing. No movement speedup or GPU implementation
is claimed. Normal gameplay and the 11,736 protected entries are unchanged.
Stable 61 FPS, impaired joining and twelve two-computer cases remain open.
The commit stays blocked.

## M07 · 2026-12-12 · Apartment movement

**Stable 61 FPS remains open. Per-object culling gained 6.46 then 0.31 FPS in the slowest window and changed the image. No default change.** The second run missed the repeatability target. A separate ground-cover prototype matched both views pixel for pixel but took longer. CPU affinity did not help.

The earlier camera-only comparison showed 549 additional ground-cover draws and 12 additional prop draws. The physical movement checks above supersede that inference. No quality or distance change was accepted.

[Full route, timing and image checks](WORLD_RENDERING_CONTRACT.md#per-object-culling-at-the-apartments).
The same 11,736 protected entries matched before and after each run.
Strict 61 FPS, impaired joining and all twelve two-computer cases remain open.
The commit stays blocked.

## M07 · 2026-12-12 · Optional model shadows

**Shadow grouping rejected for normal play. The saved route averaged 63.11 FPS by default and 56.29 with grouping. Stable 61 FPS, impaired joins and two computers remain open.** Both camera views matched pixel for pixel. The grouped option stays off by default. The unprofiled default averaged 63.11 FPS. Neither run held 61 FPS.

[Test potential gains first](WORLD_RENDERING_CONTRACT.md#evidence-before-implementation)
on the saved movement route before investing in another renderer change.

[Saved-world evidence](WORLD_RENDERING_CONTRACT.md#optional-model-shadow-batches)
includes the two camera comparisons, model checks,
the unprofiled route and known failures. The 251 focused checks,
1,918 scripts and 16 native signatures passed. Protected entries
matched. Retain the default renderer and existing graphics settings.
No commit while the required gates remain open.

## M07 · 2026-12-12 · Landing and movement follow-up

**The saved building route averaged 56.89 FPS with the 60 cap. The slowest 60 frames averaged 45.61. Uncapped, 732 of 1,847 frames missed 61 FPS. Impaired joins and two-computer validation remain open.** All 1,847 uncapped frames are accounted for. The mean was 61.41 FPS, p99 was 26.456 ms and the slowest 60 frames averaged 47.14 FPS. The strict 13.1148 ms check failed on 1,658 frames.

[Landing, movement and shadow measurements](WORLD_RENDERING_CONTRACT.md#running-and-landing-at-the-saved-building)
cover the camera pulse, spatial queries and cover detail selection.
The native pairs, 1,918 scripts and 16 build signatures passed.
The 11,736 protected entries matched. The next comparison needs equivalent
GPU clocks, the normal Steam launch and free movement near buildings.
Keep the failed runs, impaired network cases and two-computer validation open.
No M07 commit.

## M07 · 2026-12-12 · Movement at the saved building

**Wild_Forest reloaded in 26.63 and 27.27 s. During repeated sprints and jumps, the slowest 60 frames averaged 49.43 FPS before and 54.62 after. GPU clocks varied. Stable 61 FPS, impaired joins and two-computer validation remain open.** The player reported 40–50 FPS during free movement.
The controlled runs reproduced a short dip. Sustained performance on the player's desktop is still unverified.

[Collision and sprint evidence](WORLD_RENDERING_CONTRACT.md#sprinting-and-jumping-near-buildings)
covers the admission stall at X 685, Z 1108 and a native change that
removes duplicate model transform checks. Both native targets built.
The unprofiled uncapped run missed the 16.3934 ms budget on 236 of 2688 frames.
The longest frame rose from 34.97 to 40.86 ms in the two capped runs.

[Script, API and signature verification](../reports/coop_gameplay/s06_presentation_closure/20261212T111350Z/run.json) passed.
The movement and native checks preserved all 11,736 protected entries.
[The final reload](../reports/coop_gameplay/s06_player_life_after/20261212T111258Z/run.json) took 27.268 s and the optional host regression passed.
The last loading and pacing checkpoint is in f685c1ca. The current changes
remain uncommitted. Keep all 12 physical checks, impaired admission and
gameplay, stable movement and interaction timing open.

### Last World and active play at f685c1ca

**Inhabited island is the default for new worlds. Wild_Forest loaded in 26.0 and 27.0 s, down from 56.6 s. Stable 61 FPS, impaired joins and two-PC checks remain open.** No change to existing world recipes or player saves.
[Five rendered UI sets](../reports/coop_gameplay/s06_island_default_after/20261212T100131Z/run.json) passed 87 checks.
Frontier expedition remains selectable. The older generation fixtures
now request their intended recipe explicitly. Full generation reruns are open.

[Last World and spawn results](WORLD_RENDERING_CONTRACT.md#last-world-and-spawn-on-wild-forest)
include identical water, block and object map hashes, 9,480 objects,
1,892 pages and the same pose. The read-only WorldSession check reached
both scene and map readiness at 28.170 s. Confirm the full Steam shortcut,
entry and actual player control independently. These local runs do not
measure network downloads.

Movement still misses the target. At the 60 FPS gameplay cap, the slowest
60 consecutive frames averaged 43.71 FPS at spawn and 56.54 on the repeat.
The building-front walk averaged 60.04 but reached 26.674 ms for one frame.
The uncapped spawn walk exceeded 16.3934 ms on 64 of 3,174 frames.
GPU timings varied too much to attribute the difference to the selector.
Two shader variants failed image checks and were removed. All 15 comparisons
then matched with the original shaders.

[Final compilation and native signatures](../reports/coop_gameplay/s06_presentation_closure/20261212T103547Z/run.json) passed for 1,918
scripts and 16 native targets. The map and planner checks, 21 pacing
checks and 31 Python tests passed. The first compilation wrapper stopped at
the scratch limit during API admission. The repeat reused the existing limits
after retiring only duplicate test map caches with byte-identical copies.
All 11,737 protected entries matched at that checkpoint. The player later
saved normally, changing the baseline to 11,736 protected entries.

### Prior controls on a different island

**61 FPS remains open.** In three uncapped walks, 143 of 9,076 frames
(1.58%) exceeded 16.3934 ms. The slowest took 33.734 ms. Rendering,
distance and quality settings are unchanged. The provisional scheduler
lets an idle terrain worker reuse the current plan while stationary.
The results vary too much to claim a speedup.

All 850 terrain and navigation checks and 31 tool tests passed.
[Compilation and native checks](../reports/coop_gameplay/s06_presentation_closure/20261212T094228Z/run.json)
covered 1,918 scripts and 16 native signatures. All 11,732 protected
entries matched after each walk. The frame changes remain uncommitted.

Earlier work gave terrain delivery and staging a shared budget, moved
town lettering to restore and reduced median setup for a second
character from 203.47 to 2.23 ms. The 24 sign checks and 179 character
checks passed at that checkpoint.

| Test | Result | Remaining work |
|---|---|---|
| [CPU scheduling](WORLD_RENDERING_CONTRACT.md#cpu-scheduling-and-rendering-waits) | Guarded refill had 37 of 3,047, 24 of 3,081 and 82 of 2,948 frames over 16.3934 ms. The two controls had 64 of 2,901 and 51 of 2,999. Verified the four-job limit, interruption and duplicate suppression. | 61 FPS remains open. No reliable speedup. Starting terrain coverage varied. |
| [Draw work](WORLD_RENDERING_CONTRACT.md#separating-long-waits-from-additional-cpu-work) | 229 of 247 locally slow draws used over 30% more main-thread cycles. In one of 467 late draws, the interval after the last CPU marker alone exceeded 16.3934 ms. | Separate render submission from synchronization at full quality and distance. |
| [Interaction controls](WORLD_RENDERING_CONTRACT.md#interaction-controls) | Both saved-position repeats reached a boulder and uneven ground. The comparison hit a 914 ms stall before interaction. The outdoor repeat completed five terrain hits and one explosion with 95 late frames. | Reproduce the stall and compare at the same endpoint. Keep the two invalid runs open. |
| [Uncapped solo walks](WORLD_RENDERING_CONTRACT.md#terrain-delivery-and-town-signs) | Before, 81 of 2,886 frames exceeded 16.3934 ms. After, 40 of 3,037 frames (1.32%) in A, 38 of 2,995 (1.27%) in B and 68 of 2,932 (2.32%) in C. The p99 measurements were 16.727, 16.900 and 18.473 ms. | Separate render waits from scene setup. Recheck physics and terrain attachment on double-step frames. RAM warnings remain. |
| [Render timing](WORLD_RENDERING_CONTRACT.md#what-still-consumes-the-frame) | 256 late frames had matching GPU timings. 0 measured GPU spans exceeded 16.3934 ms. This leaves CPU work, waits and overlap to investigate. | Track CPU time and scheduling through the render interval. Keep the existing renderer and full view distance. |
| [Town signs](WORLD_RENDERING_CONTRACT.md#terrain-delivery-and-town-signs) | Scheduler peak on sign entry fell from 16.569 to 0.356 ms. All three test meshes matched. | Isolated title preparation cost 2.697–63.914 ms each during restore. Repeat cold joins with these changes. |
| [384 m multiplayer walk](WORLD_RENDERING_CONTRACT.md#character-entry-and-frame-pacing) | With extra timing off, the worst return interval fell from 422.102 to 37.022 ms. The route averaged 46.52 FPS and peaked at 96.158 ms per frame. | Both completed walks failed subsequent addon placement. Identify which model collection or revision changed. Repeat through placement, observer confirmation, blackout, Save and clean exit. |
| [Observer join](WORLD_RENDERING_CONTRACT.md#character-entry-and-frame-pacing) | A separate attempt lost the observer. The isolated reply test produced 65–94 messages for 64 jobs. | Account for partial acknowledgements within the existing message and byte limits. Repeat the delayed transfer and two-client checks. |

### Loading checkpoint `4d7403dd`

The two normal joins took 28.292 and 29.339 s on the same PC.

Both runs used an empty client cache and an already running host. Each
passed 37 host and 187 client checks, exited cleanly and preserved all
11,732 protected entries. All 625 measured source entries matched.
Both joins restored 144 local water regions, 171 building regions and
1,027 distant meshes. With 3D disabled, 949 meshes uploaded behind the
loading screen. After reveal the four-mesh limit applied. The remaining
building wait varied from 1.483 to 1.993 s. Timing ends at shared play.
Host boot and Internet latency are outside these samples.

Short walks averaged 39.54 and 35.63 FPS with worst intervals of 53.240
and 75.409 ms. Both missed the active frame target. Entry also had gaps
over a second. Individual building uploads exceeded 11 ms. Compare the
startup stages and upload costs in repeated traces before expanding the
renderer. Measure actual input response separately from admission.

The [384 m dedicated test](WORLD_LOADING.md#dedicated-travel-after-covered-uploads)
passed 351 functional checks on this same PC. With moderate network
impairment, joins took 47.204 and 43.770 s. The moving client crossed
seven cells and returned within 0.837 m. The walk averaged 40.53 FPS.
Its worst interval rose from 325.327 to 422.102 ms across two trials.
The follow-up above repeats this segment with frame markers. GPU telemetry for
the headless host was unavailable.

The [61 FPS investigation](WORLD_RENDERING_CONTRACT.md#active-frame-budget-and-distance)
keeps the existing rendering path. Custom alternatives require separate
opt-in controls and unchanged coverage. A direct compute trial matched
all five image checks with 8,192 transforms but missed more frame budgets.
The isolated indirect draw trial leaked a buffer and remains excluded.

The earlier regional transfer and initial scene preload are in `fe42a8db`.
The original grouped cold runs took 37.654 and 39.863 s. The 27.408 s
result was a warm restart. The previous severe run lost its observer
32.903 s after entry. The image export warning remains recorded.

The frame changes remain unstaged. The final M07 commit is blocked until
the remaining checks and PC01–PC12 pass on two physical computers.

[Cold join timings, failures and checks](WORLD_LOADING.md#cold-regional-entry-after-the-grouped-transfer-checkpoint) ·
[Multiplayer evidence](../issues/multiplayer-movement-presentation/README.md)

<!-- M07-CURRENT-END -->

<!-- M07-MOVEMENT-INVESTIGATION-START -->
Continuation authorized2026-12-11: diagnose join stalls, qualify ordinary movement
corrections/cost, and trace the recurring exit leak. General recurring causes may
be repaired when supported by evidence; unrelated failures stay recorded.
No subagents. Final commit remains gated on required checks and two computers.

Cache-read follow-up: original transfer/scheduler baseline passes612 checks
(`s06_cache_read_before/20261211T174103Z`). The diagnostic actual join passes208
functional assertions, with unchanged saves/source and the recurring single
RefCounted exit leak. Its verbose final report exceeded the1792KiB forecast
(2,531,908 bytes); exact evidence is cold-retained with its original receipt and
selected images kept ready. This is a storage-control failure, not a clean pass.
Receipt:`reports/coop_gameplay/s05_hud_scene/20261211T172952Z/run.json`.
Matched native PDBs identify147/2007 sampled main-thread stacks waiting in
NativeSessionWorld::has_product while cache reads hold its metadata mutex.
The candidate releases that mutex during immutable product I/O/hash work,
drains readers on close and guards corruption recovery with publication versions.
Matched debug/release build and automatic API pass(b14d376e). Cache and scheduler
controls pass617 assertions at`s06_cache_read_verified/20261211T174756Z`;
metadata queries during native concurrent reads peak55us. The first repeat
passed transfer261 then exceeded scratch in scheduler; a256KiB repeated fixture
replaces the added2MiB fixture without reducing aggregate read work or raising
limits. Test-only walking summaries and final report-bound enforcement are
implemented; actual-world join/movement validation remains pending.
The9.7s startup segment also includes prefab setup; it is not yet fully attributed.
Current full-script/native/API closure passes at
`s06_presentation_closure/20261211T175405Z`(API b14d376e). Test-only normal-walk
frame/correction summaries are ready for the actual-world repeat.62 older
completed wrapper/image owners were cold-retained with exact reconstruction,
keeping two newest wrappers per family and the current remote image ready.
Receipt:`reports/retained_artifacts/manifests/coop_gameplay/join_wrapper_retention_20261211T175307Z.json`.
No storage limits, saves or original native/API evidence were removed.
Post-cache integration175637 reached shared play/client122 assertions, then
failed in the test-only walking probe: a generic replicated-value owner has no
stats method. The owned ensemble stopped; all11732 guards/work/inputs match.
The probe now selects NativePlayerReplica explicitly. Actual native-family
preflight passes without diagnostics at`s06_walk_probe/20261211T180445Z`;
real-world repeat pending.
Receipt:`reports/coop_gameplay/s05_hud_scene/20261211T175637Z/run.json`.

Post-cache repeat180515 is incomplete: client174 assertions completed, but host24
stopped before final Save checks when free space fell to1.77GiB against the normal
2GiB reserve. All11732 protected files, working changes and inputs match. The
known client exit leak remains. Three completed walks reached their destinations:
main-frame p99 intervals28.980/30.558/29.515ms,60 corrections and1020 replayed
steps across6.66s. These are isolated one-computer samples, not foreground or
two-device performance acceptance. Largest correction1.834m was already recorded
before these walks; it is not their measured correction amplitude. No storage
limits were relaxed. Free space recovered after process exit without deletion;
the transient allocation cause is not yet attributed.
Receipt:`reports/coop_gameplay/s05_hud_scene/20261211T180515Z/run.json`.
The focused delayed/jittered native arrival probe passes both cases after warmup
with zero corrections/replays, including deterministic2-tick input delay and
0–2-tick extra jitter. No speculative input buffering was added. Actual-world
correction attribution and a complete integration repeat remain required.
Receipt:`reports/coop_gameplay/s06_arrival_probe/20261211T181621Z/run.json`.

Dedicated comparison182641 completes198 functional assertions(host30/client168)
and the owned compound Save with all11732 protected/source/work guards unchanged.
Strict status remains failed only on the known single client ObjectDB exit leak.
Walking frame p99 samples28.561/28.777/19.255ms and52 corrections across5.44s do
not establish stable performance. No two-computer validation is inferred.
Receipt:`reports/coop_gameplay/s05_dedicated_scene/20261211T182641Z/run.json`.
Its23.067s terrain-attachment-labelled startup segment still includes synchronous
prefab preparation. A separate fresh-process factory comparison preserves all18
native cell/attachment outputs exactly while existing shared input retention
reduces total preparation4.380s to2.077s, including1.642s preload. Normal
cooperative startup now uses that existing bounded loader and releases inputs
after template construction. Generation and noncooperative setup keep their
existing ownership. Candidate integrated validation remains required; no overall
load-time claim. Test-only walking camera-residual and host input counters are
added for correction attribution, without periodic production logging.
Receipt:`reports/coop_gameplay/s06_prefab_probe/20261211T183311Z/run.json`.
Candidate full compilation/native/API closure passes at
`s06_presentation_closure/20261211T183940Z`(API f3d72289). The prior183540
launch was refused by the normal report forecast; previous completed integration
is exactly cold-retained, without increasing limits. Diagnostic owner and native
large-coordinate/changing-yaw controls pass at
`s06_movement_attribution/20261211T184056Z`; integrated repeat is next.
Candidate integration184144 completes197 functional assertions(host30/client167) and owned Save;
all11732 protected/source/work guards match. Only the known client exit leak
fails strict runtime status. In this repeat the formerly23.067s grouped startup
segment separates into81.679ms terrain attachment,2466.649ms template input load
and409.775ms construction. This is one actual-world comparison, not a universal
loading target. Walking remains failed: sampled camera residuals reach1.558,
1.100 and1.832m; p99 intervals41.478/23.544/22.902ms. Host aggregate missing-input
ticks1235/2112 include pauses/teardown and cannot yet attribute individual walks.
The next diagnostic adds only test-local start/finish UDP markers and bounded
host summaries, preserving the game protocol and ordinary logging behavior.
Receipt:`reports/coop_gameplay/s05_dedicated_scene/20261211T184144Z/run.json`.
Walk-marker preflight184836 passes, including actual UDP boundaries and sampled
camera residual. Repeat185124 fails during dedicated native startup before a
client is launched; only2 host assertions pass. The original fixture did not
print its existing startup diagnostics, so the next attempt records that reason
on failure. This failure is retained, no production workaround is introduced,
and all11732 protected/source/work guards match. No movement result from this run.
Receipt:`reports/coop_gameplay/s05_dedicated_scene/20261211T185124Z/run.json`.
Dedicated repeat185325 reaches readiness but compound checkpoint publication
fails before opening a session(host5 passes,2 failures); the previous canonical
root is retained. The currently changed production paths do not run in this
pre-session dedicated save. Record this as unattributed, not repaired or waived;
all11732 original protected/source/work guards match. Continue walk attribution
with the ordinary rendered host, which also covers the reported two-window flow.
Receipt:`reports/coop_gameplay/s05_dedicated_scene/20261211T185325Z/run.json`.

Transport attribution185809 completes207 functional assertions(host37/client170),
owned Save and all11732 protected/source/work guards. Strict status still fails
on the known single client ObjectDB exit leak. During ordinary walks, the client
ENet throttle/limit stay1/32, with host missing-input counts24/60,68/172,131/332
(the denominators include both authority actors). Camera residual peaks1.647m
and1.832m remain failed. Receipt:`s05_hud_scene/20261211T185809Z`.
Engine commit ed1daf0bf's ENetMultiplayerPeer::create_server passes the channel
count plus two into incoming bandwidth, ignoring the requested input budget.
Independent installed-engine probe190459 reproduces58/391 received packets;
reasserting the intended host limits before connection gives389/390 at both
4MiB/s and128KiB/s. Congestion handling and native rate/queue budgets remain on.
Receipt:`s06_transport_delivery/20261211T190459Z`; initial diagnostic190355 retained.
The new sustained production-adapter regression fails before the correction:
163 prior assertions pass, sustained delivery fails. All guards match.
Receipt:`s06_transport_limits_before/20261211T190607Z`. Candidate now explicitly
applies the same requested bandwidth limits after server creation; after-controls
pass164 at`s06_transport_limits_after/20261211T190714Z`; sustained input/state
delivery180/180 each(previous input20/180). All guards match. Actual-world repeat
pending. No game wire/prediction tolerances changed.
Source:https://github.com/godotengine/godot/blob/ed1daf0bf/modules/enet/enet_multiplayer_peer.cpp#L61
Test-only marker preflight185534 failed because its mock returned a player owner
as a game.session; corrected mock185551 passes. No production change for that.
Normal rendered launch was initially refused159405bytes over report forecast.
Exact cold retention of the two completed loading receipts161750/162058 recovered
417871ready bytes, with original hashes and full detail archives beside compact
summaries. No budget increase, saves or evidence removal.
Transport-corrected actual repeat190931 records210 passing assertions(host36/
client174) but fails the host remote action-cue assertion; strict client leak
also remains. Owned shutdown Save and all11732 protected/input/work guards pass.
Four walks total one correction/two replay steps with peak applied offset0.09166m;
previous185809 had46 corrections/705 replay steps and1.832m peak. ENet limit32/32
and host missing-input counts0,1,1,1 show the delivery correction in actual play.
Frame p99 samples19.359/35.813/41.523/24.640ms are not performance acceptance.
Receipt:`s05_hud_scene/20261211T190931Z`. Remote avatar consumes action identity
even when the rig refuses a busy action or its tick is ahead of presentation;
focused before/after reproduction and actual repeat are now required.
Action-cue baseline191547 reproduces busy/future consumption failures. Earlier
191509 prototype test had equipment-animation confounding and stays retained.
Cue correction191623 passes167 focused controls, no diagnostics, no worlds;
current full actual-world repeat pending. Source/save guards remain unchanged.
Receipts:`reports/coop_gameplay/s06_player_presentation/{stamp}/run.json`.

Actual-repeat launch refused before runtime: projected reports16,131bytes and
scratch14,409,461bytes over normal quotas. Exact cold retention of completed
diagnostic owners recovers99,458report bytes and27,571,818scratch bytes, keeping
latest before/after owners ready. Existing manifest ownership was preserved
after the first archival attempt refused a provenance mismatch; no deletion
occurred on that refusal. Receipts:`s00_repair_retention/20261211T192233Z` and
`20261211T192341Z`. Limits, source and saves remain unchanged; retry next.

The next launch still exceeded projected reports by93,664bytes because retention
manifests count toward the same cap. Nine already-cold completed actual-session
receipts now keep compact ready summaries, recovering1,063,937bytes; each exact
original receipt/sample array is hash-verified in its existing archive. No new
archive allocation, budget change or dropped check/failure. Receipt:
`s00_telemetry_retention/20261211T192631Z/run.json`. Both refused launches ran
no Godot process. Existing source and saves preserved; repeat queued again.

Actual repeat192655 completes211 functional assertions(host37/client174),
including the formerly failing remote action cues and ordinary owned Save.
All11732 protected/input/work guards match. Only the known client exit leak
fails strict status. Four walks: one correction/one replay step,0.09166m peak
visual residual; p99 frame samples19.431/34.513/55.891/28.457ms remain unqualified.
Remote character scene inspected for visible presence; held-tool posture,
animation/user approval and performance are not inferred from one still.
Receipt:reports/coop_gameplay/s05_hud_scene/20261211T192655Z/run.json.
Full current-source compiler/API and severe admission repeat are next.

Current-source closure194138 passes1918 scripts, reflected API c41a5ea3 and all16
native signatures, with working hashes unchanged. The earlier193942 invocation
compiled all scripts with zero errors but strict status failed on sandbox-only
Windows certificate-store access; same check passes with normal OS access.
Receipt:`s06_presentation_closure/20261211T194138Z`.
Severe ensemble was refused before launch: projected scratch54,060,954bytes over
the unchanged2GiB cap. Closed baseline/render userdata now hash-verified and
cold-retained:44,656,273bytes from original M02/M03 owners plus19,003,334bytes
from the two current zero-world presentation caches. Ready before/after reports
and images remain. Receipts:`s00_baseline_retention/20261211T195320Z` and
`s00_repair_retention/20261211T195419Z`. No saved-world, source or limit changes.
Historical discovery: some November raw receipts were explicitly discarded by
the user on2026-12-03, as recorded in retained_artifacts/INTENTIONALLY_DISCARDED.json.
Those missing payloads were not used as verification; only surviving completed
summaries/manifests and exact current file hashes qualify the archival above.
One retry also recognized the closed M03 'Stopped after confirmed pre-existing
source/binary mismatch' receipt instead of relabelling it as passing. Original
failures and the surviving evidence remain. Severe test retry follows.
Multiplayer feel repair (2026-12-11, uncommitted): background simulation pacing,
native visual reconciliation with a camera collision guard, a slewed remote
render clock and the existing animated character provider are implemented.
Default remote bodies/clothing/held tools now use the world visibility layer;
they do not add another physics body or transmit skeleton poses. Existing
32-byte inputs/104-byte states and publication rates are unchanged.

Focused verification passes161 assertions at
`reports/coop_gameplay/s06_player_presentation/20261211T165851Z/run.json`.
The71-check pacing repeat includes minimized60Hz/zero draws; maximum clock gap
66.718ms before /17.181ms after. Receipt:
`reports/coop_gameplay/s06_session_pacing/20261211T161154Z/run.json`.
Standing/crouched fixture images were inspected; full-world/user acceptance open.
Prior/current human-script placement comparisons both have49 passes/3 failures;
those existing failures remain open. Receipt:
`reports/coop_gameplay/s06_placement_attribution/20261211T160814Z/run.json`.

Earlier actual host/client attempts failed:163058 disconnects before
scene entry after a15s main-thread gap;164506 reaches the real joined scene but
disconnects before private profile/inventory readiness (13 client assertions pass,
2 fail; host stops after20 passes). Both preserve11,732 guarded files and exact
source/working hashes. Receipts:`reports/coop_gameplay/s05_hud_scene/20261211T163058Z/run.json`
and`20261211T164506Z/run.json`; exact raw evidence is cold-recoverable. Attribution
is not established; neither failure is silently classified as pre-existing.
The corrected character-tool proof now executes against the actual rig. Repeat
170508 passes all207 functional assertions (37 host/170 client), including both
remote tool meshes/action cues, ordinary gathering, inventory, paid blocks/addon
placement and real host Save. All11,732 guards and exact inputs/work are unchanged.
Strict result remains failed on the recorded client ObjectDB exit leak. Its
bounded real-world remote-character capture was inspected; no user approval or
frame-time qualification is inferred. Receipt:
`reports/coop_gameplay/s05_hud_scene/20261211T170508Z/run.json`.
The earlier disconnects remain unattributed; one successful run is not closure.

All1918 managed scripts, automatic API extraction and16 native signatures pass on
the current source at`reports/coop_gameplay/s06_presentation_closure/20261211T170156Z/run.json`.
Generated API identity:`80c5b4b713e823d3eedce88a7ca612e24e611d4057e7906c24d9ff1bf2a619e8`.
Startup index freshness and625 unique file-map IDs/paths pass. During28.767s of
actual gameplay, endpoint payload totals are262,699B sent/250,497B received; these
exclude ENet/IP overhead and cannot establish per-lane optimality. Native motion
reports100 position corrections,1675 replayed steps, largest correction2.659m,
native rejection counter0 and no resync request; distinguish spawn/view changes and
ordinary movement before claiming normal solo feel. Full traffic/frame/CPU/GPU
qualification, cold-disconnect attribution, severe/impaired routes and physical
two-computer acceptance remain open. No final M07 commit. The earlier placement run exceeded
its48MiB scratch forecast (125,887,694 bytes); exact evidence was retained and the
revised wrapper enforces its forecast. Normal shared quotas were not raised.
[Findings and closure checks](../issues/multiplayer-movement-presentation/README.md).
<!-- M07-RELIABILITY-RECHECK-START -->
## Reliability rechecks — 2026-12-11

Fresh-process reconnect completed **343 functional checks**. Both hosts and
both clients exited with code 0. The restarted client recovered inventory,
clothing, mined terrain and paid normal and addon buildings with collision.
The world identity stayed the same across different session epochs. First join
received 41,668,960 bytes in 81.668 s and reconnect received 1,630,085 bytes
in 49.112 s. A single pair cannot establish a typical load time. Both rounds
and final verification preserved 11,732 protected files, inputs and work.
**Strict verification failed** on one ObjectDB leak per client at shutdown.
[Completed reconnect](../reports/coop_gameplay/s06_warm_rejoin/20261211T202110Z/run.json).

The [earlier run](../reports/coop_gameplay/s06_warm_rejoin/20261211T200422Z/run.json)
stopped at 333 checks when archiving before the second host finished hit the
2 GiB free-space reserve. The runner now lets the host finish before retiring
the renderer cache on reconnect, still before reuse. An image import warning
remains recorded. The next runner revision uses directory metadata during live
budget checks. The old and new scans agreed on 46,979,225 cache bytes in 644 ms
and 25 ms respectively, with an independent post-exit check. This measures
test overhead only.

Canonical severe cold join remains failed: both clients hit the original 120 s
world-admission deadline while downloading; neither reaches shared play or the
later blackout. 100 ms RTT, 20 ms jitter, 5% loss, 2% duplicates and bursts were exercised.
Transport throttle stays at its intended limit; this does not solve full-world
bulk transfer. The required 32.94 MB includes 27.35 MB of generated-water bodies.
No watchdog, water-readiness, credit or storage limit was relaxed. All 11,732
protected/source/work checks match. This does not replace the separate opt-in
regional-water severe-admission and combined far-route requirements.
[Failure receipt](../reports/coop_gameplay/s06_fault_severe/20261211T195831Z/run.json).

Current 1918-script compilation, all 16 native signatures and automatic API pass
at 19:41:38 UTC, API `c41a5ea30078cca3166fe417a884e71abd3e2e984e5cc7c931440e96d6920150`.
The earlier sandbox certificate-store error is retained; normal Windows access
passes without a game change. Another report admission refusal was resolved by
compacting 11 already byte-exact archived telemetry receipts, recovering 1,070,188
ready bytes at `s00_telemetry_retention/20261211T195810Z`; full originals survive.
Frame/cost, exit leak, severe/impaired routes and PC01–PC12 remain open.
No staging, commit, push, production-default promotion or personal-save edit.
<!-- M07-RELIABILITY-RECHECK-END -->

<!-- M07-JOIN-DIAGNOSTICS-START -->
## Impaired joining — 2026-12-11

The [regional water pair](../reports/coop_gameplay/s06_streamed_water_session/20261211T203330Z/run.json)
reached scene preparation on both clients. Windows paging left 1.34 GiB free.
The 2 GiB reserve stopped the run after 25 checks and before admission. This
result cannot establish whether the earlier five-second timeout is resolved.
All 11,732 protected files, inputs, work and render catalog matched.
The separate writer diagnostic uses a dedicated authority, one normal rendered
client and the same raw UDP impairment and blackout. Only the full pair can
verify independent observers and private state isolation.

The [single-client attempt](../reports/coop_gameplay/s06_writer_probe_severe/20261211T204021Z/run.json)
also hit the reserve at 1.84 GiB. After cleanup, a separate 26,537-byte report
quota shortfall was resolved by [retaining eight complete archived receipts](../reports/coop_gameplay/s00_telemetry_retention/20261211T210613Z/run.json)
and compacting redundant sampling arrays in their ready summaries.

In the [new two-client baseline](../reports/coop_gameplay/s06_streamed_water_session/20261211T210635Z/run.json),
both clients downloaded mandatory data. The observer reached shared play. The
writer stayed at 7,432,723 received bytes from 120 to 150 s, then disconnected
at 158.35 s during scene preparation. The host received no mount message from
that client. This failure occurred before the five-second catalog exchange.
All preservation checks passed. The planned input blackout never started.

After [665 baseline checks](../reports/coop_gameplay/s06_admission_window_before/20261211T204348Z/run.json),
a [focused test](../reports/coop_gameplay/s06_scene_stream_red/20261211T211157Z/run.json)
showed the receiver fetched an optional product while the scene was still
initializing. The receiver now hands over the verified mandatory cache first.
The bound scene starts optional delivery once before waiting for terrain, water
and collision. The connection, manifests, byte limits and deadlines stay the same.
[All 668 checks passed](../reports/coop_gameplay/s06_scene_stream_after/20261211T211247Z/run.json),
including exact optional bytes after the handoff. This isolates the sequencing
change without assigning the network disconnect to a single cause.

In the [regional repeat](../reports/coop_gameplay/s06_streamed_water_session/20261211T211535Z/run.json),
both clients entered shared play in 140.743 and 182.692 seconds. Both finished
the catalog exchange within five seconds. The writer lost transport 48.3 seconds
after entering play while waiting for the observer. The host logged the peer
leaving. The later private inventory and observer failures followed the loss.
60 assertions passed across three processes. No gameplay blackout occurred.
All 11,732 preservation entries matched. M07-T158 remains open. This test uses
opt-in regional water on one computer and does not qualify full-water delivery.

### Moderate impairment and the 384 m return

In the [three-process repeat](../reports/coop_gameplay/s06_streamed_water_far/20261211T212359Z/run.json),
entry took 79.329 and 86.632 seconds. Both players used the same dedicated host.
The moving player reached the far view, crossed seven cells and returned within
0.666 m of the start. The authority observed both endpoints. Gathering, paid
building and addon mutations reached the observer. The 2.7 s input blackout
dropped 220 datagrams. The client recovered with the same identity and private
state. All 11,732 preservation entries matched.

The run failed after 312 passing assertions. The observer checked the fallback
mesh table even when the animated avatar handled the tool directly. That check
now follows the remote generation, equipped item and action. The failed run
stopped the host before normal Save. Both clients reported the known exit leak.
Across the 32 travel legs there were 149 corrections, 6,872 replay steps, a
1.98 m peak residual and a 594.076 ms frame. No smoothness claim is warranted.

Final hashing took the receipt to 2,414,268 bytes against a 2 MiB forecast.
The ready reports exceeded their shared cap by 195,214 bytes. Complete originals
were verified in cold storage before compacting duplicate telemetry. Large
scratch manifests now use lossless XZ after exit. The same 5,788,074 JSON bytes
round-trip with their original SHA-256. The startup dependency generator also
restored the missing building-template preload edge. All limits remain unchanged.

[All 1,918 scripts compiled](../reports/coop_gameplay/s06_presentation_closure/20261211T213607Z/run.json), the reflected API was regenerated
and 16 debug/release signatures matched. The [full repeat](../reports/coop_gameplay/s06_streamed_water_far/20261211T213801Z/run.json)
passed all 333 functional assertions (35 host, 270 writer, 28 observer). Both
remote tools and an animated action were observed. The host saved exactly the
two admitted profiles. The 2.7 s blackout dropped 177 uplink datagrams.
All processes exited zero and all preservation guards matched. The report
totalled 1,754,814 bytes within 2 MiB. Both clients leaked one ObjectDB
instance, so strict verification failed. Across 32 travel legs the writer had
57 corrections, 1,154 replay steps, 1.9184 m peak residual
and a 377.245 ms worst main-frame interval. A successful return and Save
do not qualify responsiveness or the severe profile.

### Shutdown and the background window setting

The [initial probes](../reports/coop_gameplay/s06_exit_before/20261211T214826Z/run.json) exited cleanly after browser
startup, scene changes and cancelled connects. Direct scene loading was clean.
The [startup prefetch](../reports/coop_gameplay/s06_exit_loading/20261211T214923Z/run.json) reproduced the single
ObjectDB leak without joining or opening a world. Freeing a test instance
that never entered the tree produced separate resource warnings and cannot
stand in for normal game shutdown. A [cold shader alone](../reports/coop_gameplay/s06_exit_shader_include/20261211T215218Z/run.json)
leaked one object. Resolving its shared include first eliminated the warning.

The [new regression](../reports/coop_gameplay/s06_exit_shader_red/20261211T215342Z/run.json) failed before the
correction. Shader sources now resolve on the main thread while other resources
remain eligible for the four-request window. [The same shader and all 212 resources](../reports/coop_gameplay/s06_exit_shader_after/20261211T215421Z/run.json)
exited cleanly in the isolated probes. Headless loading took 4.983 s versus
5.179 s in the single earlier sample. The combined test exceeded its 16 MiB
scratch estimate during planning and is invalid for final exit. The
[standalone repeat](../reports/coop_gameplay/s06_exit_startup_only/20261211T215517Z/run.json) passed 21 assertions
without the ObjectDB leak. The separate dummy material RID error occurred
[before](../reports/coop_gameplay/s06_exit_standard_before/20261211T215257Z/run.json) and after. Neither test
establishes the 30 s download-to-play or 60 FPS gameplay target.

Graphics now offers a 15 FPS limit when another window has focus. It defaults
off and preserves the active cap. The [old behavior failed two expectations](../reports/coop_gameplay/s06_exit_pacing_red/20261211T215638Z/run.json).
[All 21 rendered pacing checks and 6 boot settings checks passed](../reports/coop_gameplay/s06_exit_pacing_after/20261211T215718Z/run.json).
With limiting enabled, the isolated live update loop ran 91 ticks in 1.5 s
with a 16.756 ms p95 interval. Network simulation stays independent of redraws.

### Movement under jitter

The [baseline](../reports/coop_gameplay/s06_input_jitter_recheck/20261211T215800Z/run.json) passed 88 controls. A focused [delayed input test](../reports/coop_gameplay/s06_input_jitter_red/20261211T215837Z/run.json)
reproduced the host advancing the same held direction twice before applying
a real release. A late change in direction also waited behind those copies.
The host now consumes only a contiguous identical prefix that it already
simulated while waiting, up to the original six held ticks. A received successor
is required. Input changes keep their order and the physical clock still
advances once per tick. Both [native builds](../reports/coop_gameplay/s06_input_jitter_build/20261211T215906Z/run.json) and [671 controls](../reports/coop_gameplay/s06_input_jitter_after/20261211T220046Z/run.json)
passed, including all 56 replication checks. Save contents and all 11,732
protected files matched. Gameplay, cost and device checks remain separate.

### Local work during download

The [before control](../reports/coop_gameplay/s06_exit_warmup_red/20261211T220526Z/run.json) showed no asset loading during an
authenticated transfer. [Cancellation and both preload controls passed](../reports/coop_gameplay/s06_exit_warmup_after/20261211T220547Z/run.json)
after the change. The installed dependency index supplied 124 non-script
resources with four pending at most. The usual scene pass retained the other
88. No remote resource names, local world creation or early scene mounting
were involved. The remaining rendered resource step took 3.019 seconds versus
6.113 seconds for all 212 resources in isolation. This is a phase measurement.

### Integrated shutdown and entry repeat

The [one-computer repeat](../reports/coop_gameplay/s06_streamed_water_far/20261211T220715Z/run.json) passed strict verification.
The dedicated host passed 35 checks, the writer 263 and the observer 29.
All three exited cleanly. The 32 legs covered 384 m out and back, the observer
saw both tools and an action, and Save completed after a 2.7 s interruption
that dropped 186 datagrams. Protected files, saves and source identities matched.

The moderate link used 50 ms delay, 20 ms jitter, 1% loss and 2% duplication
with opt-in regional water. The writer joined in 72.685 s and the observer
in 89.127 s. Their mandatory transfers took 26.164 and 24.350 s. Work after
transfer still dominates. The writer rendered 4,115 frames over 97.357 s
of movement (42.3 FPS) with 5,835 physics ticks. The worst frame interval
was 323.276 ms. Corrections rose from 149 to 264 and replay steps from 6,872
to 8,699 across the two runs. Background rendering load also changed. No
improvement in play smoothness is established. The 30 s entry, 60 FPS,
default full-water admission, severe transport and PC01–PC12 gates stay open.

### Headless cleanup and source verification

An [intermittently clean rerun](../reports/coop_gameplay/s06_exit_startup_recheck/20261211T221452Z/run.json) and six
small groups initially missed the dummy renderer error. A repeated eight-mesh
load reproduced it. An incorrectly typed serial probe was discarded and repeated.
The [corrected control](../reports/coop_gameplay/s06_exit_material_sequence/20261211T221802Z/run.json) reproduced the
error with four workers and exited cleanly with one model at a time. The
[new startup check](../reports/coop_gameplay/s06_exit_material_red/20261211T221828Z/run.json) failed before the fix.

The headless loader now admits at most one model at a time while textures and
audio can overlap. That trades some headless throughput for correct allocation.
[Three headless stress runs and one rendered run](../reports/coop_gameplay/s06_exit_material_after/20261211T221909Z/run.json)
each completed 90 batches of eight meshes with no warnings. The rendered
window still reached four pending requests. [Startup and cancellation](../reports/coop_gameplay/s06_exit_material_full/20261211T222002Z/run.json)
passed all 22 checks and generation inputs passed eight. The [compilation and
identity check](../reports/coop_gameplay/s06_presentation_closure/20261211T222057Z/run.json) verified 1,918 scripts, the reflected API and all 16
debug/release signatures. The prior 327-check integrated test predates the
headless-only scheduling fix.

### Normal local host and one client

The same test island ran with the normal full water source, the browser
and a rendered game host on one computer. Measurements start when the client
requests the join and end on the first shared-play state. Test preparation
and opening the host are outside this interval.

| Run | Setup | Transfer | Preparation and admission | Join to play |
| --- | ---: | ---: | ---: | ---: |
| [Earlier](../reports/coop_gameplay/s05_hud_scene/20261211T192655Z/run.json) | 5.876 s | 24.017 s | 46.841 s | 76.734 s |
| [Current](../reports/coop_gameplay/s05_hud_scene/20261211T222619Z/run.json) | 6.924 s | 26.199 s | 42.240 s | 75.363 s |

Both offers required 32,941,526 bytes. During the repeat 123 local assets
were prepared during download. The remaining resource step went from
10.365 s to 4.216 s, but setup and transfer together took 33.123 s and
the total only fell by 1.371 s. Scene startup used 10.931 s, leaving
another 27.093 s for readiness, binding, admission and transition overhead.
These stages still need independent timing before further changes.

The earlier client leaked one ObjectDB entry. The current run passed 212
checks (37 host and 175 client) with clean
shutdown. Both clients issued the separate existing general_world.png
export warning. Save, source, render catalog and working-tree checks matched.
Across 4 short movement samples lasting
2.517 s in total, the client rendered
89 frames (35.36 FPS), with 2
corrections and 29 replay steps. These samples
include starts and stops. Neither steady performance nor a repeatable
speedup follows from one comparison. Severe admission, connection loss,
30 s entry, sustained 60 FPS and physical PC01–PC12 remain unresolved.
<!-- M07-JOIN-DIAGNOSTICS-END -->
<!-- M07-MOVEMENT-INVESTIGATION-END -->

<!-- M07-LOADING-INVESTIGATION-START -->
Loading regression investigation (2026-12-11): the maintainer reports ~90s versus
~40s. Current Steam process 1228 logs save load at28.344s and terrain-ready at
103.489s (75.145s gap); these are process times, not click-to-control. Wild_Forest
differs from the older benchmark fixture. Prepared object catalog +127 inputs
verify current. After both user games exited, read-only Wild_Forest attribution
reached readiness in42.592s at cap60; object bake110hits/0misses. Resource loading
7.437s, scene-ready12.757s and later landscape coverage13.110s are major measured
stages. Receipt:`reports/coop_gameplay/s06_loading_attribution/20261211T152901Z/run.json`.
Original saves and working changes are hash-verified unchanged. Strict check
still fails on existing general-image import and ObjectDB exit warnings.
An earlier65MiB scratch forecast omitted the isolated Vulkan pipeline cache and
stopped the first trace;96MiB repeat admission includes that observed cache within
unchanged shared budgets. Original failure evidence is retained. The isolated
read-only result is not a normal mutable-entry, two-instance or before/after
speedup claim. The implemented pacing correction has a matched background-policy pair:
101.220s old15Hz update policy →55.605s new60Hz update /15Hz redraw policy
(45.06% shorter). Both retain full content/readiness and exact save/work hashes.
Receipts:`reports/coop_gameplay/s06_loading_attribution/20261211T161750Z/run.json`
and`20261211T162058Z/run.json`. This single read-only pair is not normal mutable
entry, a universal40s promise, or multi-device performance acceptance. Two earlier
attempts161254/161515 failed to hold the baseline cap and are excluded.
[Evidence, experiment and acceptance](WORLD_LOADING.md#reported-saved-world-slowdown--2026-12-11).
<!-- M07-LOADING-INVESTIGATION-END -->

<!-- M07-JOIN-UI-START -->
Join UI follow-up (2026-12-11, committed in `3ceb87ff`): actual admission now closes the join
dialog; Cancel/X only cancels a pending join and cannot leave an active session.
Pending-only progress shows phases, elapsed time and existing native received/
verified counters, and stops on admission/cancellation. Multiplayer has an
**Open local test client** action using the same executable/source or pack and
separate persistent userdata, with environment restoration and profile ownership.
The existing Steam shortcut is unchanged. No native build, transport deadline,
gameplay loop, source copy, export or generated world is involved.
Original dismissal/cancellation failure is reproduced in
`reports/coop_gameplay/s06_join_ui/20261211T144811Z/run.json`. Final 14 focused
controls and 9 affected-script compilations pass in
`reports/coop_gameplay/s06_join_ui/20261211T145251Z/run.json`; actual child browser
startup/independent userdata/lease, duplicate-click refusal and normal exit pass.
The 145215 test incorrectly treated an open browser as an open playable world;
its failed receipt remains retained and the probe was corrected. Source guards
pass except the planned Godot-generated UIDs; player worlds are not test inputs.
Rendered human review and real gameplay repeat remain required; no performance,
internet, physical-device or whole M07 qualification is inferred. See
[issue and next checks](../issues/join-dialog-lifecycle/README.md).
<!-- M07-JOIN-UI-END -->

<!-- M07-ACTION-LOG-START -->
Normal-play logging follow-up (2026-12-11): the Steam host and isolated local
client logs show loading/save output but cannot reconstruct the player's
Host/Join actions. A small uncommitted follow-up records discrete menu actions,
session changes/refusals/invitation creation (without tokens), gameplay notices
and save/load messages in the existing Godot logs with process/time identities.
The larger draft was removed at the maintainer's request: no polling, periodic
player sampling, new logging node, separate files, worker or retention system.
Six redaction/format/process/bounds controls and seven affected-script compilation
checks pass in `reports/coop_gameplay/s06_simple_actions/20261211T144416Z/run.json`. The test-only Node type comparison
failed on the first attempt and was corrected; that failure remains recorded.
Validation used isolated userdata, opened zero worlds, and preserved working
files except the two planned Godot-generated UIDs. No zero-overhead or FPS claim; before/
after performance qualification remains required before committing this follow-up.
Existing M07 failures and physical-computer acceptance remain open. No player save
is a test input for these focused checks.
<!-- M07-ACTION-LOG-END -->

<!-- M07-LIVE-START -->
<!-- M07-REPLAY-CHECKPOINT -->

M07 remains in progress. The maintainer requested committing and pushing current Git so computer B can pull it. This sharing checkpoint does not complete M07 or pass its final gates. Severe admission, full impaired route, final affected/cost checks and actual two-computer acceptance remain open. The earlier checked transfer overlay is superseded; source, saves and original user changes are preserved.

Retained fixes and checks: native required-terrain windows now request their authenticated missing products through the existing bounded priority scheduler without payload reads or a new queue. The original code reproduces166pass/1newfail121840; corrected overlay/scheduler/transfer/cancellation786 strict checks pass122159. Spatial model88 and atomic view/catch-up339 controls retain their scopes. Scene destruction before/during injected walking safely cancels and releases input (7 controls), and actual failed far runs have no freed-scene errors. All16 debug/release signatures were current121948; full1910-script compiler79ce2973 and automatic reflected APIa3fedf3d pass133051. No duplicate manual API definition. Original render-bake14 fidelity controls pass114237 and raw launchers use its ordinary automatic preflight.

Actual current failures: severe123307 reaches terrain7/7+collision9/9 and the writer enters, but observer final admission expires. Severe124536 receives all8 source definitions and reaches ready but its response misses the host deadline. A narrow transfer-return lane retest passes791 native checks but severe125952 still fails with5/8 source entries; the production and added routing-test edits were restored byte exactly, and original783 strict checks pass130619. No routing experiment or larger production deadline is retained.

Impaired384m cases131342 and133310 complete the outward journey but not the full return/shared gameplay/Save sequence. The first stops at the host300s watchdog; the second uses one-time host gameplay phase accounting after real peer admission and still fails the unchanged outer360s limit. Latest22host/142writer/15observer pass lines do not qualify completion. Both runs preserve all7462/catalog/source/work guards and have no script/engine errors. The far hill/vegetation/held-pickaxe frame was inspected; its1FPS HUD is not performance qualification or a diagnosed hardware cause. Production5s admission/120s bootstrap/120s scene, per-leg12s, queues, budgets and source/readiness fences remain unchanged.

Earlier normal384m/shared gameplay371, moderate247, warm save/reconnect343 and strict inland terrain/tree/ground+water replay105 remain separate scoped proofs. Inland replay is not shoreline acceptance. Source audit corrects prior wording: fault_phase denotes when impairment starts; the fault driver restores the link at the end of gameplay/blackout, not automatically on scene entry. Historical receipts/code identities retain their exact scopes; no universal timing, capacity, performance or device closure is inferred.

Remaining: severe admission and repeated reliability; impaired full outward/return+play+Save within original outer bound; T135/T140/T143/T145/T149/T150 and attributed follow-ups; final affected addon/model/lifecycle/conservation/refund/Save/crash matrix; five matched whole-world cost/fairness/startup/action-view pairs; connected physical-launcher/controller restart/switch; final source/API/native/UID/notices/save/index audit; PC01–PC12. All8 stages still require acceptance. Production defaults stay canonical/full; partial-water/source modes remain explicit test options. Baseline shutdown leaks, shoreline2cm, stable61 and30s loading are recorded without unrelated fixes. All invalid, failed, archived and rejected evidence remains available.

Sharing-checkpoint audit140929 passes:606 mapped paths/88 changed paths/0 unmapped, all16 native signatures current,1910-script compiler/API identities valid, all UIDs and tracker mirrors exact,7462 protected entries unchanged, both user-authored files unchanged and index empty. All34 retained credit notices match. These checks authorize the requested source-sharing checkpoint, not final M07 acceptance.

<!-- M07-REPLAY-CHECKPOINT-END -->
<!-- M07-LIVE-END -->

<!-- M07-PLAN-START -->
## M07 plan — join the host's world and gather/build together (2026-12-04)

M06 is committed as `6dc685ad` for its bounded shared movement/building scope.
This is the historical plan approved before implementation. Execution is now
authorized and checkpoint `6f731a82` is committed; the live entries above and
the file map track completed controls and remaining S00–S07 acceptance. M07 is
not complete, and actual two-computer validation has not passed.

Target: computer A hosts an existing island; B has no saved copy, joins through
the normal menu and receives bounded public world records. Both equip, gather,
drop/collect, use a chest, and pay their own inventories for blocks/published
variants; late join, Save, restart and reconnect preserve coherent progress.
The same connection/native owners handle all domains. Reflection discovers real
contracts; authority/privacy/relevance policies remain explicit once per component.
No duplicate RPC/property schema, per-item network flags or new transport/framework.

The map has 427 paths: 102 change/new candidates, 52 conditional
paths, 267 preserved paths, and6 planning-document entries. This is coverage,
not a claim that every mapped source needs editing. No moves or unconditional
deletions. Resolve G01–G08 before dependent work; run affected original/new controls
before and after each step. Sixteen new controls and R00–R11 are planned, unrun.

Public bootstrap excludes private save sections and credentials. Player profiles
are stable within a host world; connection IDs do not own durable inventory.
Keep M05's authoring-site defaults separate from ordinary per-player construction
costs. Host alone integrates pickups; clients apply native committed views.
Terrain gathering includes depletion, collision and affected water state.

Actual two-computer validation is mandatory: PC01–PC12, independent userdata/cache,
empty-client join with no world copy, normal controls, contention, late join,
addon lifecycle, coherent completed Save/restart and dedicated-host repeat.
Localhost/multiple processes cannot substitute. G08 is unqualified until real
device evidence exists; planning does not invent a second computer or a pass.

Carry M06's exact failures and saved-water fixture limits forward. Any failure
affecting promised gathering/save/shoreline behavior blocks that feature; never
exclude shorelines or disable the failing cache to get a pass. Unrelated failures
remain recorded without repair. Combat/NPCs/vehicles/boats/active buckets, new
survival/crafting, matchmaking/NAT/relay/authentication and capacity milestones are
separate. Stable61, cold30s and rejected world-quality work remain open.

Planning verified4579 protected entries unchanged, with the old5943 missing entries
still unrecovered. Use the existing immutable fixture plus admitted owned overlays
for future mutation proofs; validate that adapter before saves. No full world/
project copies, generated island, export, quota increase or personal-save writes
are authorized by this plan. A future implementation needs separate authorization
and one focused commit only after required checks and physical-device gates pass.

Contracts: [M07 scope](COOP_GAMEPLAY_MILESTONE.md),
[file-by-file map](COOP_GAMEPLAY_FILE_MAP.json),
[two-computer procedure](COOP_TWO_COMPUTER_VALIDATION.md).
<!-- M07-PLAN-END -->

<!-- M06-LIVE-START -->
## M06 — shared movement session and reusable replication (2026-12-04)

M06 is complete for its bounded scope; the containing implementation commit
records S00–S07. All25 planned controls have passing scoped results. Final repeats:
live addon77, read-only domain54, normal rendered client87 and owned-world return28
assertions. The normal Host/Join/Leave flow composes movement and M05 building
authoring on one connection, with prediction, remote avatars, reconnect/expiry,
fresh pinned world views and preserved personal data. A second addon proves live
source removal/reinstall and automatic discovery without router/player cases.

All1863 managed scripts compile; all16 native debug/release profiles remain exact.
Godot-generated UIDs, reflected API/reference, startup index, notices and21 launcher
guards pass. All4579 original protected entries remain byte-identical. An early
test escaped its storage root with9024 bytes of new owned fixture files; the guard
stopped, all originals were unchanged, and only those owned outputs were archived
and retired. The corrected persistence controls use the real backend's storage
seam. No save restoration, playable-world copy, export or quota increase occurred.

CPU/memory145, native relevance40 and complete frame/latency71 scoped proofs pass;
earlier failed/inconclusive candidates remain retained. Actual UDP impairment,
restart and concurrent-baseline proofs are linked from GAME_SESSION_FILE_MAP.json.
The final transport probe publishes current intent at physics cadence and checks
exact payloads; a single unreliable datagram is not treated as a reliable stream.
Legacy whole-patch cache/edit/reload passes60/60; this does not qualify every cache
mode. Ordinary shoreline retains9 of10 exact pre-M06 failure labels.

Existing lamps, parked transforms, water clock/persistence, offscreen focus,
third-person fixtures and an outdated API-unit expectation remain failed without
repair. Saved-lake bucket/barrel fixture limits remain explicitly unqualified;
see the file map for each exact result and retained attempt. Stable61, cold30s,
fast impaired-WAN bulk catch-up, general game-domain networking and world-quality
acceptance remain open. No100-player capacity claim is made. Future combat,
inventory, terrain, vehicles or entities need explicit authority/component policy
and representative validation, using this common transport/source boundary.

See GAME_SESSION_MILESTONE.md and GAME_SESSION_FILE_MAP.json for scope, all file
dispositions, before/after receipts, frozen budgets and retained known failures.
<!-- M06-LIVE-END -->

## M06 execution — admission/ownership refinements (2026-12-04)

Shared-world functional evidence remains:270 native component assertions,8 actual
headless-island assertions and107 rendered Construction/text/drop assertions pass.
S03 now has source candidates for retained-player input reset, prediction-view
reset, canonical save-owner notifications and actual geometry/collision definition
fingerprints. A generic family binding reads the native owner's real description;
it adds policy, not a copied field/RPC schema. The actual registered capture owner
can be resolved through WorldContext without a parallel owner list.

These newest candidates are under an eight-profile native/API build and are not
yet qualified. The original parked-vehicle renderer baseline passes15/16, failing
only its rotated/scaled prototype transform comparison. That failure predates
the vehicle identity addition and is not repaired. Exact receipt is in the map.

Full game admission/lifecycle, live host/client movement, normal Host/Join UI,
M05 binding, proof addon and measured/final qualification remain required. S02
offline cost qualification is still open. No M06 implementation commit exists.

## M06 execution — shared world functional proof (2026-12-04)

The production headless loader passes8/8 assertions on the existing protected
island: actual terrain/structure/forest/boulder collision and saved components
reach ready, without a camera, HUD or phantom player. It opens an explicit pinned
generation view and cannot publish to the protected root. No world was generated
or copied. The same normal-play Construction/text/drop repeat passes107/107.
The native component batch remains270/270, including movement/contact replay.

Headless startup initially missed actor focus and regional block/exclusion paging.
Native readiness stayed false; failed timeout/diagnostic receipts are retained.
The correction shares the original paging call with the scene client and preserves
the existing forest capacity. Shared lamp definitions now load in both roles.
The lamp control retains the exact same three baseline failure labels (33/36)
before and after that change. No C1/prefab repair was attempted.

Every completed run preserves4579 protected entries. Another14,924,982 bytes of
this task's completed scratch were cold-retained with exact reconstruction and
receipt ownership; evidence/saves/source are preserved, budgets unchanged. A
launcher admission that overlapped retention was retried after retention exited;
no runtime ran on that failed admission and no unrelated scanner fix was made.

S02 still needs measured offline cost qualification. Full game admission and
identity/content fingerprints, authority/reconnect lifecycle, the local driver,
normal Host/Join UI and remote avatars, M05 domain composition, second addon and
S06/S07 qualification remain required. M06 has no implementation commit yet.

## M06 execution — headless integration checkpoint (2026-12-04)

The corrected component batch passes270/270 assertions, including first native
authoritative-state restoration, exclusive integration ownership, remote
interpolation/staleness/retirement and native swimming/ladder replay. Original
movement, stance, ladder and transport controls pass. Matching structure/player
debug/release profiles and automatic API extraction pass;4579 protected entries
remain unchanged. The earlier guard/fixture failures are retained and corrected.

The production headless loader now compiles and opens only existing checkpoints;
its actual island qualification is running. It shares catalog entries and
landscape bindings with the scene client, retains native collision/readiness,
and creates no player/HUD/camera. The first run exposed legacy client-only lamp
definitions. Their static content is now explicitly shared API2 data, admitted
through the existing host. This correction still needs qualification.

The unchanged lamp baseline passes33/36 assertions; three C1/prefab/light-placement
failures remain attributed only to the before-change baseline and are not repaired.
Full headless readiness, the normal rendered regression, world identity admission,
live game session/lifecycle, M05 composition, second addon and S06/S07 qualification
remain unfinished. No M06 implementation commit has been made.

## M06 execution — shared world service candidates (2026-12-04)

The original world catalog now has one shared factory. Its rendered Construction
control passes31 assertions. Immutable water views pass42 assertions alongside
88 original terrain-store and50 identity assertions. The native value owner now
uses its own canonical checksummed save envelope; the corrected191-assertion
batch passes. Failed native/API attempts and the initial storage proof remain
retained, with corrections recorded in the file map.

Five original landscape/collision controls pass181 assertions. The unchanged
baseline ecosystem_stream_budget mock fails because it lacks placement_bounds:
two assertions pass, three fail, then a script error/time limit. This pre-existing
failure is recorded without repair. The new headless facade proof passes11
assertions and preserves native authored-stone collision policy. Its earlier
incorrect test expectation remains visible. Every completed receipt preserves
all4579 protected entries. Exact owned cold retention recovered24,810,040 bytes;
no save/evidence eviction or budget increase was used.

S02 is not complete. Block collision-only startup and first predicted-baseline
initialization are awaiting their matched build/repeat. Actual headless world,
game admission/lifecycle, normal host/join UI, avatars, M05 domain integration,
second addon, performance/fault qualification and S07 remain required. No M06
implementation commit has been made; candidate checks do not imply completion.

## M06 execution — native motor and record owners (2026-12-04)

S02's original240-tick native trace remains exactly unchanged. Shared motor
parity and12 eight-step restores pass19 assertions. The native owner batch
passes236 assertions; the delayed-correction batch passes188. A deliberate20cm
authority offset converges under13-frame delayed snapshots and a dropped update,
with at most8 extra replay steps per tick. Input/history wrap through zero passes.
Generic record sources prove sparse relevance, acknowledgements, hiding/reentry,
generation retirement and independent addon removal without router/player cases.

The rendered before-services controls pass107 assertions: shared Construction31,
text entry41 and ordinary item drop35. Every completed receipt preserves all4579
protected entries. Failed compile attempts and the new test's initial parse
failure remain recorded; corrected proofs do not erase them. The intermittent
legacy ENet diagnostic remains unattributed. No unrelated failures were fixed.

S02 headless/shared world composition remains unfinished. S03/S04 have tested
native candidates, not complete sessions. Full world identity/content admission,
actual headless/two-client and listen-host sessions, ordinary UI, remote avatars,
M05 integration, proof addon and measured/final qualification remain required.
Native POD/persistence refinements made after these receipts require a fresh
matched build and repeat. No M06 implementation commit has been made.

## M06 execution — shared transport and identity (2026-12-04)

S01's native immutable views, world descriptor admission and ENet lanes/domain
ports now have focused proofs:50 identity assertions and127 live transport/domain
assertions pass. The original134 real-process transport assertions pass before
and after the mux. Logical addon ports reuse the existing command/receipt owner
and share one socket; role grants are distinct from connection principals.

The first live-channel proof exposed incorrect next-packet metadata ordering;
its failed receipt is retained and the corrected repeat passes. One legacy
replication run passed all66 assertions but emitted an ENet teardown diagnostic;
the unchanged-source repeat passes. Attribution remains open; no unrelated fix.
All4579 protected entries remain unchanged. Exact receipts are in the file map.

S02 is in progress. Its immediate before-motor batch passes72 original movement,
stance, pose, ladder and replay assertions. World/service integration, shared
motor replay, actual player sessions, presentation and final qualification are
still incomplete. No M06 implementation commit has been made.

## M06 execution — native views and scheduling verified (2026-12-04)

S01's corrected native-view batch passes205 assertions, including a separate
reader process retaining exact block/model geometry and opaque state through
repeated writer saves. The latest envelope/scheduler/native-regression batch
passes296 assertions. All six affected debug/release profiles and automatic API
reference are current; all4579 protected entries are unchanged.

The first new view proof failed two root-publication assertions. That attempt is
retained; the corrected design keeps verified root bytes in COW memory and pins
only sidecar manifests. No failed gate was promoted. The original shoreline
driver again has41 passing assertions and the exact same10 pre-existing failure
labels; no unrelated fixes or new failure labels.

Next: connect the native traffic lanes to ENet and scoped domain ports, then the
shared world/player services and prediction. S01 is still in progress; S02–S07
remain incomplete. One final commit only after required M06 checks pass.
Exact receipts and rejected-attempt disposition: [execution map](GAME_SESSION_FILE_MAP.json).

## M06 execution — baseline recorded; S01 native views (2026-12-04)

S00 records2351 passing assertions across25 controls, plus41 shoreline passes and
the same10 pre-existing failure labels. All1829 managed scripts compile. Source
and all4579 protected entries are unchanged by these runs. No unrelated repair.

The original240-tick motor trace and numerical/noise limits are frozen in the
[map](GAME_SESSION_FILE_MAP.json). G01–G06 design dispositions are recorded;
candidate archive/motor/QoS proofs remain required before dependent promotion.
S01 now implements explicit native immutable-generation views. Existing exclusive
leases remain unchanged; checkpoint OS pins protect readers during publication/GC.
The existing native location-baseline world identity will be exposed, avoiding a
second GUID or manual format decoding. No runtime addon manifest is activated yet.

Baseline receipts are listed in the map. One final implementation commit remains
conditional on all required M06 checks; S02–S07 have not started. No subagents.

## M06 execution — S00 in progress (2026-12-04)

Maintainer authorized S00–S07 execution with no subagents, preserved changes/saves,
unrelated failures recorded without repair, before/after validation and one final
qualified implementation commit. Baseline `df7d57ff`; working tree was clean.

The first fourteen original controls pass **1985 assertions**; all4579 protected
entries are unchanged. Movement/contact/clock/archive baselines and G01–G06 are
being resolved before production edits. S01–S07 have not started; no general
multiplayer or performance qualification is claimed.
Receipt: `reports/shared_building/s00_m06_original/20261203T225826Z/run.json`.
Execution checklist: [M06 map](GAME_SESSION_FILE_MAP.json); [contract](GAME_SESSION_MILESTONE.md).

## M06 planned — shared session, world identity and players (2026-12-03)

**Planning only; implementation is not authorized or started.** M01–M05 remain
committed; M05 is `a704915d`. The [M06 contract](GAME_SESSION_MILESTONE.md) and
[149-row file-by-file map](GAME_SESSION_FILE_MAP.json) record S00–S07,
before/after regression groups, source hashes and conditional prerequisites.

One session owns transport/admission; independent reliable control/bulk and
unreliable input/motion lanes share bounded native scheduling. One explicit native
motor serves offline play, server authority and local prediction; remote avatars
are presentation-only. Sources bind once per component family through automatic
discovery and actual native codecs, without mirrored API/property lists or
network checks scattered through gameplay. A tiny second addon source must prove
the path generalizes beyond players. M05 joins that same session as a domain.

S00 must resolve G01–G06: canonical checkpoint/sidecar identity and pinned readers,
shared scene/headless service and clock ownership, restorable motor/contact state,
whole native/collider/deferred callback QoS, a second source, and principal/role/save
compatibility. Current read-only leases exclude a writer; old semantics stay intact.
Current M05 admission limits do not bound complete callback/frame costs. These
are mapped prerequisites, not already-proven networking or permission for code.

All eight stages are **Not started**; all M06 runtime checks are **Not run**.
Proposed 60 Hz input/physics and 20 Hz motion, prediction, interest and cost budgets
must be reconciled/frozen before implementation; no performance/capacity promise.
The proof is one authority/two clients on a verified prepared world, not world
streaming, all gameplay domains or 100-player qualification. Unsupported mutations
are centrally unavailable in the joined profile; offline behavior remains covered.

Planning launches no runtime/build/export, creates no world and changes no code.
Current 4579 protected entries (including 4265 pinned-island members) remain the
preservation baseline. Earlier 5943 missing entries and all M05/legacy shoreline,
camera, CPU/restart, shutdown/loading/stable61 and visual limitations remain open
in their existing records below; this plan neither fixes nor relabels them.
Return: authorize M06 S00, then qualify every affected original control before and
after each step; one future implementation commit only after required checks pass.

Planning audit passes: 149 mapped paths/hashes, 96 preview journey/stage cases and
149 file selections; original M03–M05 preview checks and 23 failure records retained.
All six runtime/source trees and 4579 protected entries are unchanged. This is
documentation/interaction validation only; no engine/build/gameplay checks ran.
Receipt: `reports/game_session/planning/20261203T222150Z/planning_checks.json`.

## DisplayServer and lifecycle source recheck — 2026-12-03

Rechecked clean `master` at `a704915d`; see the
[DisplayServer audit](DISPLAYSERVER_PERFORMANCE.md) and
[loading-to-gameplay trace](PERFORMANCE_SOURCE_TRACE.md). Existing native window
and input paths already use the relevant engine facilities. No evidence supports
a large workload speedup from adding DisplayServer calls. Presentation latency
still needs exact-build/display measurement; its numerical benefit is unknown.

The trace now distinguishes opt-in vertex pulling from compute and includes M05
checkpoint/reopen, document transfer and paid placement. P01-P11 and D01-D04
retain proposed work, prerequisites and closure evidence. Priorities remain shared
owner admission/readiness costs, loading dependencies/preparation and draw work.
Final-source GPU comparisons, stable 61 FPS, cold Generate-to-control and existing
shutdown/visual requirements stay open in their contracts. This documentation
recheck ran no engine, build or benchmark and changes no runtime defaults.

## M05 complete — shared building authoring and Construction (2026-12-03)

**M05 S00–S07 is complete for the bounded building-collaboration slice.** This
record belongs to the single implementation commit; it is not a whole-game or
production-release claim. The137-row file map records every change, preserved
file, generated UID and the publication driver folded into existing proofs.

The ordinary Authoring/Construction path opens an existing prefab, edits native
blocks/models and history, saves a host variant and places it with one host debit.
Clients keep separate native projections/material views; personal saves and
libraries remain separately owned. Mutable-to-client handoff checkpoints before
reopening with immutable read-only ownership; failed post-shutdown handoff returns
to the world browser. Normal invite controls support readmission at peer capacity.

The final frozen batch passes **417 assertions**: native authoring31, paid/site63,
session/UI133, ownership24, optional-model lifecycle23, actual installed-pack
process/restart71 and cost72. Two rendered full workspaces and a headless authority
use the same verified exported building ZIP. The host is forcibly terminated after
checkpoint publication; both original clients survive and the fresh authority
restores exact native IDs, transforms, outcomes and paid inventory. Lost receipts
recover the original ticket; a new epoch never automatically replays old edits.
`reports/shared_building/s07_frozen_candidate/20261203T211402Z/run.json`.

Additional final controls:59 actual-island/workshop/preview assertions;2231 original
and affected component assertions;633 transport assertions plus the original56
restart assertions with explicit observer-initialization ordering;13 original disk
drop/reload assertions;19 Python guard/compiler units. All1828 managed scripts
compile; automatic reflection/reference identity and all16 debug/release native
signatures are current. Startup index and Godot UID companions are verified.

Five alternating primed10000-edit pairs pass the unchanged local CPU/memory gate:
median CPU ratio **0.9783**, median sampled private delta0;
no extra idle socket/poll/job. Earlier2000-edit/ramp and unprimed10000-edit failures
remain retained. Connected authoring/placement observations are recorded separately,
including complete callback/deferred work; they do not qualify61 FPS, WAN or100
players. No synthetic pre-implementation M05 connected baseline is invented.

Unrelated failures remain visible. The original shoreline control produces the
same10 failure labels with this addon active and disabled on the pinned fixture,
including target/placement/contact/waterline assertions. Original direct-placement
camera fixtures also fail. Their source/thresholds stay unchanged; neither these
nor the unavailable old mutable M02/M03 fixtures are called passed. The previous
ungated restart54/56 result and earlier exporter CPU failure are retained; the
current unchanged exporter passes60 assertions and its original50ms/1s limits.

All current **4579 protected entries**, including the4265 members of the one
authorized `Island_1703_720fdf74`, remain byte-for-byte unchanged. The earlier5943
missing entries remain recorded; this new island did not recover them. No extra
playable world/copy, subagent, quota increase or unrelated gameplay repair is used.

Still separate from M05: broader world/terrain identity and replication, movement,
interest/scheduling, authentication and representative frame/latency budgets.
Long-lived shared sessions also need an explicitly safe outcome-retirement policy
before lifting the32-ticket bound. Return when the next bounded networking domain
is approved; retain exact native equivalence, old-epoch refusal and save ownership.
Detailed evidence/dispositions: [M05 contract](SHARED_BUILDING_MILESTONE.md) and
[file-by-file tracker](SHARED_BUILDING_FILE_MAP.json).

## M04 qualified document networking — 2026-12-03

S00–S07 required scoped checks pass in the focused implementation commit
containing this record. The optional live addon carries existing reflected
native building commands over real localhost ENet, synchronizes two independent
clients and binds retained intents to their captured authority epoch. Actual
process restart, addon disable/remove/reinstall and local editing while absent
preserve native document bytes and unknown metadata. Both small native client
views were inspected. Final589 assertions, all1813 managed scripts, automatic
API freshness and16 native signatures pass; all13 new Godot UIDs are retained.
Protected saves and unrelated changes remain unchanged. Failed M04 attempts
and inherited failures remain visible. Five paired costs qualify warm local
dispatch only; observed callback maximum5.099ms is not a hard2ms latency bound.
Whole-game networking/authentication/interest/prediction, stable61 and cold-load
targets remain future work. See the [M04 contract](NETWORK_DOCUMENT_MILESTONE.md),
[file map](NETWORK_DOCUMENT_FILE_MAP.json) and
`reports/network_document/s07_qualified/20261203T103106Z/run.json`.

## Development storage recovery — 2026-12-03

The user-requested safe recovery pass is complete: about 6.82 GiB reclaimed by
per-target accounting, including 4.69 GiB of reversible cold-file compression.
All 452 saved-world root hashes match, 9,808 compressed files retain their bytes
and write times, and Git history/refs/index and installed tools are unchanged.
The cache maintenance validator now recognizes the runtime's bounded surface
records as well as meshes; 14 focused tests (one skip) and 11 resource tests pass.
One invalid pre-existing cache packet was retained, not repaired. Normal M04
192 KiB report / 8 MiB scratch admission passes without raising limits; shared
report/archive logical headroom remains tight. M04's fresh S04 engine baseline
and remaining gates are still required; no new networking qualification is claimed.
[Footprint, exact recovery receipts, limits and remaining governance work](DEVELOPMENT_STORAGE_RECOVERY.md).

## 0.4.2 beach coverage correction — 2026-12-02

Automatic placement is enabled for new worlds. The read-only Amber Pines fixture
now has 446 props under the unchanged 512 cap; all 432 straight-shore stations
are within 27 m alongshore of a prop, and the largest prop gap falls from 317 m
to 58.41 m. Four midpoint images were inspected and show repeated beach assets.
Native exact archived exclusions remove false empty-beach blockage without
activating distant scenes. 105 native/legacy assertions, exact live/frozen
snapshots and a grounded 11 m crossing pass. Old saves, meshes, texture choices
and collider policy are unchanged. Latest grouped frame p95 is 11.072 ms empty /
9.257 ms props; this does not prove no loss or close the earlier tail regression.
Human acceptance, full new-world/fresh-process restore, other coast recipes,
whole-world performance and standalone archive relocation remain open; resume
at the next world-generation qualification window with matched repeated controls.
[Images, measurements, failed comparisons and return gates](DESERT_COASTAL_GENERATION.md).
Earlier sections below are historical evidence, including disabled-scatter drafts.

## Latest-island production performance remains open — 2026-12-02

The verified-only checkpoint (`4f826c77`) is followed by the user's request to
save every task-owned change. Native renderer experiments (`9aa070c7`) and full
route/profiling/cover controls (`4b6dfca3`) are now source checkpoints, with their
failed and pending gates retained. Readiness envelopes
(`8c5d17e7`) retain 86,016 replayed answers and reject an actual retired collider;
they remain opt-in. Prepared-model refresh after native builds (`0d29b75a`) passes
release packaging and routes. Walking setup-failure/identity fixes are verified.
Renderer experiments remain opt-in/off; **stable 61 FPS is unresolved**.
The broadened GPU route completes actions but fails active near/far appearance
verification, and its p99 is 23.400 ms versus reference 22.333 ms. About 0.8 ms
CPU saved is offset by about 0.9 ms additional GPU work in frozen controls.
That checkpoint paused trials. The [December 12 follow-up](WORLD_RENDERING_CONTRACT.md#active-frame-budget-and-distance) covers a separate compute test. Resume model work by identifying
near-model admission failures, then require end-to-end gains and unchanged-quality
walking/mining/explosion/edit verification. No hardware/engine ceiling is proved.
See the [checkpoint, failed evidence and return gates](../issues/runtime-performance/WALKING_LAB.md#full-task-checkpoint--2026-12-02).

The verified non-debug production runtime still fails the tower walking/mining/
explosion route: 4,232 frames, p99 29.787 ms, maximum 172.980 ms and 882 frames
above 16.667 ms. Actions, unchanged save/package and clean engine exit pass.
Release mode is not the missing performance fix. The heavy aiming view sustains
21.020 ms frames with 11.699 ms drawing; the first interval's 163.914 ms before
process still needs exact call attribution. Scoped query/packaging fixes do not
close the 61 FPS/headroom requirement.

Separate rendering is unusable in the world because of empty-image errors.
A clean texture-only project independently reproduces a render-thread shutdown
ownership error and leaks in that mode, while safe mode passes. This establishes
a narrow engine defect, not an unavoidable performance ceiling. No thread-model
change or visual/detail reduction was adopted. The remaining rendering/simulation
redesign requires measured call costs and a concrete improvement, followed by
the unchanged-quality full route with every frame retained. Return when that
candidate or an engine fix is available; preserve the failed controls and baseline.
See [production evidence and remaining gates](../issues/runtime-performance/WALKING_LAB.md#production-runtime-result-and-rendering-thread-failure--2026-12-02).

## Desert deadwood R4 — 2026-12-02

Native automatic coastal props (0.4.0): bundled modular pack now contributes
a bounded new-island generation pass. 44 props reproduce exact live/frozen
instance bytes; grounded crossing, 49 lifecycle and 97 native/legacy checks pass.
Frozen preparation measured 116.777 ms; no-loss and full Generate-to-play/fresh
process qualification remain open. Existing saves are not repopulated.
[Implementation, images, measurements and remaining gates](DESERT_COASTAL_GENERATION.md).

The maintainer rejected the R3 deadwood mesh. R4 replaces its thin plank/spikes
with a thicker bent limb and short blunt stubs, retaining the existing texture,
shrub, provisionally accepted rock and single core collider. All 45 lifecycle
checks pass; 744 pack triangles retain the 750 ceiling. Final 4,320-frame fixture
worst is 3.306 ms; no-loss remains inconclusive and human approval is pending.
Scatter stays disabled. See [R4 evidence](DESERT_CONTENT_MILESTONE.md#r4-deadwood-mesh-correction).

## Desert R3 detail review — 2026-12-02

Deadwood and rock now have original generated 512-square mipmapped compressed
albedo maps and offline UVs; the shrub is byte-identical to R2b. The maintainer
provisionally accepts the rock and retains the shrub; deadwood/world approval
remains open. All 45 lifecycle checks and two 4,320-frame matrices pass scoped
checks. Texture-cost intervals span zero: zero overhead is not established.
Solid-core colliders, stable identities and disabled automatic scatter remain.
See [R3 evidence and remaining gates](DESERT_CONTENT_MILESTONE.md#r3-deadwood-and-rock-detail).

## Grim Vision and desert planning — 2026-12-02

Desert R2 now has crooked woody forms, smoother irregular stone, matte earth
colors and one inset solid-core collider per asset. Package 0.2.0 retains model
IDs and stays undiscovered: automatic scatter is disabled. The final bake passes
42 checks including native core-hit/air-gap rays; assets total 640 triangles and
64,111 bytes. The repeated 4,320-frame fixture has median GPU 0.759 / 0.927 ms at
96 / 384 instances. Paired no-loss intervals span zero; synchronous first-use
preparation is 78.032 ms and dense collision still defers 192 candidates. Human
visual and real-world/installed/live-activation acceptance remain open. See
[current R2 results](DESERT_CONTENT_MILESTONE.md#r2-rendered-and-performance-checks)
and [collider policy](DESERT_COLLIDER_POLICY.md); the R1 evidence below is historical.

Priority is now **desert content first with minimum runtime changes**. The
[desert-first milestone](DESERT_CONTENT_MILESTONE.md) tracks D0 original prepared
models on the existing native provider outside automatic discovery (33 checks
passed). Visual, cost, installed/save and habitat qualification remain required.
No production desert or performance acceptance is claimed. Shared surface/sky
migration remains later.

The [rendered desert review](../issues/desert-content-review/README.md) records
the unchanged three assets at original scale. Engineering inspection rejects
their schematic silhouettes/materials for production; human acceptance is pending.
The [native fixture protocol](DESERT_RENDER_REVIEW.md) separates paired batch
costs, actual residency/collision limits and full-world acceptance. Scatter and
automatic discovery remain disabled while those gates are open.

The corrected fixture completes 36 windows/4,320 timed frames; pack median GPU
time is 0.746 ms at 96 objects and 0.907 ms at 384. Paired no-loss intervals span
zero, dense collision defers 192 candidates, and first-use synchronous preparation
takes 61.262 ms outside the timed windows. See the milestone for exact receipts,
scope and remaining real-world/installed/live-activation gates. No performance
certification or visual approval is implied by these scoped engineering results.

The [implementation plan](GRIM_VISION_AND_DESERT_PLAN.md) separates optional Grim
Vision world presentation from bundled base-game desert content and records S0–S6,
compatibility, production integration and open requirements. Broader presentation
and habitat work remains planned. Start with pinned baselines and shared definitions;
return for actual native/lifecycle/save, paired performance and human visual
evidence before promotion. The [modding performance standard](MODDING_PERFORMANCE_STANDARD.md)
requires one efficient runtime path for built-in and optional content and no
measured equivalent-content regression. Existing walking failures remain open.
Sky, lighting, fog and reflection consistency are included in the first playable
scope, with one environment owner and atomic surface/environment preset changes.
The plan also requires a foliage/object/water/effect compatibility checklist;
expensive new rendering effects have separate performance acceptance.

## Earlier forest preparation — opt-in experiment verified, 2026-12-02

Desert beach review: nine manual props on the actual read-only Amber Pines
coast; terrain contact/core checks and one grounded player crossing pass.
Paired performance remains inconclusive (prop-on worst 20.619 ms); whole-scene
RAM warning remains visible. No scatter or production integration is enabled.
[Images, evidence and remaining gates](DESERT_BEACH_REVIEW.md).

Coastal visibility 0.4.1: bare-sand props now use physical density normals
instead of vegetation-masked normals. Generated groups visibly contain wood,
rocks and shrub on the ocean beach. 98 native/legacy checks, live/frozen byte
parity and grounded crossing pass. CPU frame-tail regression stays open: p95
13.831 -> 16.538 ms, worst 27.661 ms. Existing saves are not reseeded.
[Images, evidence and performance return gate](DESERT_COASTAL_GENERATION.md).

Desert R6c: removed the marked end spike; 49 checks pass and fresh preview
confirms removal. 186 deadwood / 738 pack triangles; scatter disabled.
[Evidence and remaining gates](DESERT_CONTENT_MILESTONE.md).

A scene-owned private CPU job can decode forest inputs during object/service
setup, then publish GPU resources at the original consumer. All 15 focused buffer,
metadata, failure/cancellation and scene-owner assertions pass strictly at
`reports/checks/20261202T125618556207Z/run.json`; six storage/launch-input checks
pass under the bundled Python. Six same-source/fixture/launcher full loads are
functional: early cold/warm 41.375 / 36.534 s, late 47.140 / 42.317 s, early repeat
43.827 / 40.212 s. The forest stage drops from 650–882 ms to 125–221 ms; CPU work
finishes before its consumer. Pre-intervention resource time varies, so attributable
and repeatable total speedup remains unqualified. The default stays late. The
inherited ObjectDB leak still rejects strict full loading. See
[evidence, scope and rejected checks](WORLD_LOADING.md#earlier-forest-preparation-experiment--2026-12-02).

Before default adoption, require comparable repeated full-load benefit and loading
frame-cadence / publication-budget evidence: GPU creation currently occupies one
124–220 ms owner call. Stage publication or certify an immutable authored-resource
pipeline without weakening freshness, content or readiness. Direct destruction of
a partially initialized full-world fixture exposes preconstructed orphan gameplay
nodes; retain that failed check and verify normal-host cancellation/ownership
separately before a universal startup-cleanup claim. The actual preparation owner
drains strictly. The user approved +8 MiB reports/+8 MiB archive for this experiment;
other caps, canonical worlds, original content and readiness remain unchanged.

## Object render bake — 2026-12-02

The prepared 110-mesh catalog now rebuilds automatically after authored saves and
reimports; normal launch/export refresh it and exports reject stale data. Exact
compiler equivalence passes 14 assertions, source-free catalog loading passes all
110 meshes, and real editor metadata/texture mutation plus restoration checks pass.
Matched furnished saved-world loads reach control at 52.40 s original cold,
43.36 s baked cold (17.3% lower in one sample), and 36.51 s baked warm. Sources,
fixture and render isolation agree. Strict loading runs still fail the inherited
ObjectDB shutdown leak; there is no qualified original warm baseline. A changed
input rejects that continuation and the next retry hits the report-storage budget.
See [evidence and scope](WORLD_LOADING.md#prepared-object-catalog--2026-12-02).
Resume matching baseline-warm evidence when unchanged inputs and admitted output
headroom are available. A full installed-world export, new Generate-to-control,
normal multi-stage UI review and existing world-quality/performance gates remain
open; close them only with their original required evidence. Failed trials stay
visible and no storage limit changed.

## World loading continuity — 2026-12-02

2026-12-03 ownership checkpoint: the session-to-world forest handoff, cancellation
helpers and 19-check regression can be committed independently of GPU work.
The engine check passed; post-run report retention was refused. GPU final-source
checks, earlier scheduling/resource decode and full cold/warm measurements remain
outstanding; close them only with admitted, matched source/isolation receipts.
See `docs/WORLD_LOADING.md` for the precise checkpoint scope and return gate.

One operation clock preserves elapsed time and ETA history across generation,
Last World/resource cover and gameplay loading. Deterministic adapters and actual
handoffs pass strictly; rendered handoff/stall/new-operation review remains open.
The prepared object catalog automatically rebuilds on authored input changes and
checks export freshness; exact 110-mesh and source-free catalog checks pass. One
matching original/baked cold comparison is 52.40 / 43.36 s; baked warm is 36.51 s.
Strict full loading still fails the inherited ObjectDB cleanup leak. Full installed
world export, new-generation timing and world-quality acceptance remain open.

Early presentation I/O regresses its matched trial and stays disabled. Private
forest CPU preparation passes 15 checks and shortens its stage, but total-load
attribution, owner publication cadence and partial-world teardown remain open;
it remains opt-in. The bounded landscape pipeline now overlaps four native
geometry lanes on one immutable snapshot with ordered authority lighting/encoding.
All 70 boundary/output/authoring/cancellation/default-setting checks pass strictly;
the initial far-boundary rejection remains recorded. One unchanged-input comparison
reduces cold coverage 13.95 → 10.55 s and full cold load 42.96 → 39.00 s; warm is
36.72 → 36.02 s. Normal startup enables this bounded CPU pipeline, with a project
setting opt-out. A reverse-order default comparison passes all functional/source/
isolation gates: full cold 41.13 to 37.04 s, warm 36.31 to 35.61 s, cold coverage
11.92 to 10.98 s. The bounded cache still reconstructs evicted roots on warm loads.
Strict full-load exit still fails. An opt-in GPU vertex-reconstruction prototype
matched 192 tested mesh packets exactly in 82 root checks and a 2,032-cell scalar
comparison. Those receipts predate buffer reuse/combined dispatches and revised
failure accounting; final GPU correctness and headless fallback remain unqualified.
Additional resource decoding and forest CPU/scene overlap are also opt-in.
Both new settings stay off by default. The 2026-12-03 source checkpoint passes
70 Python tests (one skipped), current terrain DLL fingerprints and exact reuse
of the 1,813-script compilation proof. Admission is now available under existing
limits; earlier refusals remain recorded and no quota increase was applied.
Required next gates are final GPU/CPU/fallback/ownership checks and matched full
CPU/GPU, serial/overlapped cold/warm measurements through player control. No new
full-load timing or GPU speedup is claimed. Checkpoint evidence is
`reports/loading_checkpoint/20261203T115111Z/run.json`; preservation/retention is
journaled in `reports/gpu_loading_receipt_compaction.json`. See the new GPU section
in [the loading contract](WORLD_LOADING.md#gpu-reconstruction-and-additional-startup-overlap--2026-12-02).

Resume from the [issue/evidence](../issues/world-loading-continuity/README.md) and
[loading contract](WORLD_LOADING.md): check publication/cancellation cadence,
resolve cleanup and qualify normal
generated/installed world entry. Automatic invalidation, exact output and export
freshness remain requirements for caches.

## Current committed state — 2026-11-30

M03 execution checkpoint (2026-12-02): S00–S07 required scoped comparisons are complete. Current 223 component assertions and fresh saved-world audit 239 pass; the original 161-assertion live export/install/paid/removal journey, 82 fresh-process controls, 55 original paid-source checks, 35 shoreline checks and 50 frozen cost assertions remain qualified for their recorded scopes. All 1807 managed scripts compile; automatic API freshness,16 native signatures and 14 commit-gate units pass. The final source/native/preservation receipt and exact-index gate bind this focused implementation commit. Existing source edits and 6,239 protected files are preserved. Failed attempts, inherited failures and broader networking/performance requirements remain explicit. Compilation coverage reuses the native compiler result for 1,806 byte-identical scripts; Godot compiled the only changed script in the passing final rendered run. No new whole-project compiler run is claimed.

## Current milestone — M03 complete (2026-12-03)

The focused implementation commit containing this record delivers create/edit → save variants → export a prefixed building addon → ordinary Addons install → paid placement → disable/remove → save/reopen while absent → reinstall with retained native geometry, IDs and editable drafts. The shared provider/exporter generates the package entry, dependency declarations and content index. API discovery remains derived from real scripts/bindings.

See the [M03 contract](BUILDING_ADDON_MILESTONE.md), [81-row file map](BUILDING_ADDON_FILE_MAP.json) and `reports/building_addon/s07_completion/20261202T235028Z/run.json` for source-bound checks, retained failures and the exact candidate gate. M02-B02 recipe aggregation is repaired within the existing32-material limit. Personal saves and unrelated changes remain intact.

M04 is separate and unpublished:326 assertions prove native document command transport, bounded snapshot/change replication and same-authority reconnect with a dropped receipt and safe retry. Authority restart, installed-addon lifecycle, rendered clients, impairment/paired costs and final qualification remain open. No100-player requirement is used to hold M03 open. Existing water/input/drop/shutdown failures, stable61 and the 30-second cold-load target remain unresolved outside this change.

## Current milestone — M02 complete (2026-12-01)

S00–S07 are complete for the bounded prefab/structural-POI variant workshop,
delivered by the M02 implementation commit containing this record. Open/edit
complete native scenes, save new variants, use normal placement, and restore
drafts/variants/placed native records through fresh processes and addon
absence/reinstall. Required scoped comparisons pass; no original changes or
saves were reset. See [the final acceptance table](BUILDING_WORKSHOP_MILESTONE.md)
and `reports/workshop_variant/s07_completion/20261201T061944Z/run.json`.

Final controls include 84 ordinary workflow assertions, 21 normal-menu assertions,
29 fresh-process assertions, 36 shoreline assertions, 50 measured cost assertions,
1,770 compiled scripts, current automatic API and 16 native signatures. Warm
complete edit/undo/redo CPU p95 is 1.057 ms; first UI opening is separately
163.825 ms. Existing K05/K13/M02-B01 failures remain unchanged;
[M02-B02 paid complex-prefab cost limit](../issues/complex-prefab-paid-costs/README.md)
is recorded without repair. Broader F04 and networking/scale goals remain open.
The checkpoints below are historical and do not reopen S01–S07.

This is the current status. Earlier dated execution notes below are retained
history. Their “pending”, “no commit” and “not yet verified” statements describe
those checkpoints; they do not reopen delivered M01 work or complete the broader
roadmap. The machine-readable current record is
`MIGRATION_REQUIREMENTS.json → committed_state`.

| Commit | Delivered scope | Current result |
| --- | --- | --- |
| `e9df4df3` | M01 addon and live-package foundation | Committed after exact-candidate qualification: 523 paths, 448 stable file IDs, 19 hashed scope records. |
| `17e610e5` | Script readiness and stale test contracts | Committed; managed scripts compile and targeted/editor checks pass. |
| `80aea76c` | Shoreline cache producer, gaps/walls and ground sounds | Committed; caching enabled, explosions/save/reopen and actual soil-impact checks pass. |

M01 includes automatic package/API discovery and reference generation; generic
vehicle ownership; boats/fishing, texture, item/tool, entity and model/biome proof
addons; live prepared-package installation and retained save restoration; a small
scene workshop; serialized command/state loopback; and independent-host proofs.
Packages share `addons/`; `tf_runtime/engine` and `tf_runtime/api` exist. Legacy
folders remain where later domain migration has not been performed. Downloaded
packages use writable `user://addons`, presented in the same package catalog as
source/bundled packages. Native changes require restart; safe live vehicle removal
may defer until the vehicle is idle and unoccupied.

| Remaining work | Start/return trigger | Evidence required to finish |
| --- | --- | --- |
| F01: actual network transport/replication/recovery | Select networking after the proven command/state seams. | Independent real clients, contention, loss/reorder, disconnect/rejoin and recovery. |
| F02: 100-player latency/load/soak | Actual transport and representative replicated simulation exist. | Pinned hardware, traffic, latency/queue age, CPU/memory and sustained hotspot load. |
| F03: Linux dedicated-server release | Server feature and a Linux execution environment exist. | Native Linux build/start/save/restart, publication/leases and client compatibility. |
| F04: complete building/world editor | Expand the committed workshop under its own acceptance. | Usable create/edit/preview/undo/save/export/import with representative authored buildings. |
| Full desert/UI/weapon/entity packs and animal systems | Choose a real pack; add reusable native capabilities where needed. | Actual content/gameplay and compatibility; measured active-population costs for animals. |
| Remaining P01–P30 domain moves and cleanup | Select a concrete domain/workflow with a baseline. | File-map dispositions and regression evidence; no blanket “all files migrated” claim. |

Known failures and unavailable coverage remain open in the table below. M01
comparison success means its scoped changes were qualified; it does not turn a
matching baseline failure into a pass. Full cold recertification was not rerun
under the normal owned-world storage capacity. The 100,000 dormant-record/two-proxy
proof is not an active-animal performance benchmark. User visual acceptance and
broader terrain/settlement quality remain separate requirements.

The M01 commit receipt is
`reports/migration_baseline/20261128T201510862153Z/p28/exact_candidate/commit.json`;
its exact gate/candidate receipts sit alongside it. The later repair's final
preservation and validation record is
`reports/shore_regression_20261130/repair_completion.json`.
The repair verified 4,077 save files and twelve existing working files unchanged;
the older M01 snapshot contains 4,071 files. No save reset or conversion is required.

## Historical M02 working checkpoint — superseded by completion above

**Working checkpoint: S01/S02 native document and session integration.** HEAD is M02 planning
commit `78d51088`; the implementation is not committed. S00 changed no gameplay/native code. S01/S02 now have working native and session
implementation; hosted/cost qualification remains open. S03–S07 remain Planned. The intended result is to
open an existing prefab/structural POI or bounded selection, edit a complete
detached document live, save a new variant, place it normally and reopen it.

Baseline: 23 focused drivers / 2,192 assertions, 87 catalog/presentation/drop-size
assertions and 72 rendered/text/preview/cost assertions pass. All 1,763 managed
scripts compile; automatic API reference, 7 reference checks and 16 native
signatures pass. Existing K05 (43/46) and K13 (13/15) failures reproduce unchanged.
The legacy input control reports 20/25; its input failures and unavailable fixed
excavation target remain explicit. Existing cold workshop edit stalls remain
recorded separately. No unrelated failure was repaired.

All twelve existing working files and the 6,222-file protected snapshot match;
normal storage limits remain unchanged. The [M02 contract](BUILDING_WORKSHOP_MILESTONE.md)
records exact receipts, preserved failed attempts, source/journal gaps, inspected
control captures, frozen limits and remaining workflow/shoreline validation.
The consolidated receipt is `reports/workshop_variant/s00_complete/20261130T202619Z/run.json`.

**In progress: S01/S02 complete-source open and native compound history**, followed by workspace,
publication, placement, fresh-process/lifecycle and cumulative qualification.
The original cottage, furnished cottage and mine entrance are required; cave/road
terrain, actors and live container contents remain separate aspects. One final
M02 commit only after required comparisons pass. No completed editor/networking,
100-player performance or full F04/roadmap claim follows from this baseline.

## Saved shoreline regression — 2026-11-30

**Repair validated; required repair checks passed.** Concurrent water workers
omitted the island ridge/lake configuration and could publish incorrect shared
terrain columns. The producer now copies the complete immutable field, including
its height-cache identity. Caching remains enabled; the normal binary fingerprint
separates old derived packets from the repaired build without changing saves.

Before/after: 15 of 45 native comparisons failed in each build variant; all 45
now pass in both. The actual saved-world concurrency reproduction changes from
18 incorrect meshes to zero (27 comparisons). The final rendered proof passes
33 checks: shoreline/page-seam explosions and water settlement, exact visible
mesh vertices/indices (70 tiles before/after edits, 82 after reopening), unchanged
terrain bytes through save/close/reopen, 512 real cache hits, and an animated
pickaxe soil hit playing the dirt sound. All six final captures were reviewed;
the reported wall and rectangular gaps are absent in the inspected shoreline.
The 255 terrain-field checks, 12 sound checks and editor import pass; the API
reference regenerated automatically and its current identity verifies.

The original save's 4,077 files and twelve pre-existing working changes remain
byte-identical. An early harness changed only the menu's last-played timestamp;
it was restored from the verified pre-run copy and later runs preserve it.
[Evidence, failed harness attempts and remaining unrelated limits](../issues/explosive-combat/README.md#saved-shoreline-corruption-investigation--2026-11-30).
This closes the scoped Windows terrain/sound repair, not broader release,
performance or networking qualification. User visual review remains unclaimed.

## Editor/script readiness correction — 2026-11-30

A user-reported parse failure exposed a gap in the M01 validation scope. M01 was
a scoped addon-foundation result, not whole-project/release stability certification.
The same mismatch already existed in7479144b, but it should have been caught and
recorded before readiness was reported. [The correction and ongoing gate](SCRIPT_READINESS.md)
cover all managed scripts without a manual source/API list. The corrected1762
scripts compile;12 actual terrain argument-forwarding and7 API-reference checks
pass. Normal editor import has no parse or duplicate-UID errors. The remaining
nested-project message explains the already-ignored ZombieLab project. Original
failures and audit-harness attempts remain retained. Full gameplay/cold-path and
future feature qualifications remain separately tracked; no broader pass is implied.

## M01 addon foundation — committed

M01 was committed as `e9df4df3` after qualification of the exact candidate. The
script-readiness correction is `17e610e5`; the terrain/sound repair is `80aea76c`.
The [current tracker](ADDON_MIGRATION_TRACKER.md#current-committed-state--2026-11-30)
lists delivered work, F01–F04 production follow-ups, remaining domain/pack work,
and K01–K14 failures/unqualified coverage with their evidence. Current machine
status is `MIGRATION_REQUIREMENTS.json → committed_state`.

Historical notes retain original failures and their scope. No full cold recheck,
100-player latency certification, Linux server release, finished editor or extreme
active-animal performance is implied. Source/bundled and writable installed
packages share the package catalog; actual legacy folder migrations remain in
the P01–P30 roadmap until separately qualified.

## First-play publication and actual control release — 2026-11-28

[Current evidence](COLD_GENERATION_REUSE.md#native-first-play-publication-and-corrected-control-release-timer--2026-11-28)
records **72.354 s cold Generate-to-control**, including the ordinary entry
presentation, with vegetation enabled. The **30 s requirement remains failed**;
there is no demonstrated overall speedup in this iteration. Earlier measurements
labeled Generate-to-play ended at loading readiness, before controls unblocked.
The corrected test retains both boundaries; historical raw evidence is preserved.

Native model queues avoid scanning unstarted archive regions, upload each finished
page once and use a bounded startup allowance. Native tree/boulder batches reuse
bounds, water roots and road probes. First-play loading is 15.100 s versus the
prior 16.526 s, but generation alone is 46.791 s. Planning, scene/data preparation
and reused landscape packets still need work. Native equivalence and archive
pressure checks pass; all 130 full functional
assertions pass, but the known interaction shutdown leak rejects strict integration.

Remaining closure needs the corrected full clock below 30 s across broader seeds,
clean creation/save/reload, unchanged vegetation/content/readiness and native
ownership/cancellation checks. The intermittent RefCounted exit warning, broad
plain terrain, repetitive towns, human visual approval and whole-frame performance
remain open. Original compiled-plan bytes and the user's saved world are protected.

## Planning and startup overlap — 2026-11-28

[Native street batches and overlapping preparation](COLD_GENERATION_REUSE.md#planning-and-startup-overlap--2026-11-28)
reduce the complete cold Generate-to-play path to **64.241 s**, from 70.772 s,
with vegetation enabled and the placement-plan cache cold. The **30 s gate remains
failed**. All 129 creation/interaction/restore assertions pass with clean process
exits in this run; the prior intermittent zero-reference warning is not reproduced
and remains preserved without a root-cause resolution claim.

The main gain is scene/data initialization (14.744 → 9.172 s), with render work
overlapping planning. First-play loading remains 16.526 s: landscape readiness
improves, exposing a longer object-visual tail. Native planning probes pass 53
assertions, render reuse passes six, and all four complete-plan equivalence checks
pass. Remaining closure requires further native
planning/scene/loading work, unchanged content and readiness, complete cold time
below 30 s and broader seed evidence. Lake/settlement quality, human approval and
whole-frame performance remain open; see the linked evidence for exact scope.

## Startup native batches — 2026-11-28

[COLD_GENERATION_REUSE.md](COLD_GENERATION_REUSE.md#startup-native-batches--2026-11-28)
records bounded parallel coarse-landscape reconstruction, native cached lighting
and model merging, reused LOD arrays, and local water invalidation. The full cold
path is **70.772 s**, down from 84.627 s, with vegetation and readiness preserved.
The 30 s target remains **failed**. Focused terrain/model/water checks pass
216 / 238 / 20 assertions; the rejected normal/LOD trial remains documented.
The full run passes 129 functional assertions, but all three phases retain the
known zero-reference shutdown warning; strict integration remains rejected.

Remaining: scene/render preparation, 12.400 s planning, generation/first-play
work overlap, and a newly exposed 3.530 s object-visual tail. These are still
material costs after this batch work; closure needs exact immutable ownership,
stale/cancellation checks, unchanged content and the complete cold timer below
30 s with clean creation/save/reload and broader seed evidence. Existing lake
quality, human approval and whole-frame performance requirements remain open.

## First-play cache and native reuse — 2026-11-28

[COLD_GENERATION_REUSE.md](COLD_GENERATION_REUSE.md) records the completed
first-play water-map fix, exact native height reuse, immutable retry inputs and
native prefab fingerprints. The full cold path measures **84.627 s**, down from
99.469 s but still failing 30 s. All map layers now reuse their certified data
with zero source/visibility calls. The complete run passes 129 functional
creation/interaction/restoration assertions; all three phases retain the known
zero-reference shutdown warning, so strict integration remains rejected.

Remaining: native batches for coarse landscape reconstruction and render-resource
preparation, remaining route assembly, and generation-time water contacts. These
remain on the critical path after map reuse; they need immutable-input ownership,
cancel/stale rejection and equivalent-output verification before concurrency is
enabled. Closure requires the unchanged cold Generate-to-play boundary below
30 s, clean exits, preserved content/readiness and broader seed validation.
No full-native or performance-completion claim is made. Earlier lake quality and
human-review requirements below remain open.

## Shore habitats and earlier performance baseline — 2026-11-28

Scoped implementation: [SHORE_HABITATS.md](SHORE_HABITATS.md). Native terrain 38 and
LFP1 v3 add broader banks and persisted woodland/meadow transitions. Physical
probes establish that one fill source per catalog section omitted a returning
lake arm; bounded native guide seeds correct that omission. The final laboratory
passes 91 checks, the physical integration passes 87, and ordinary creation,
interaction and fresh restoration pass 128 functional assertions. All six final
lake views were inspected with vegetation enabled. The intermediate bank crease
is corrected; its rejected trial remains retained. Full cold Generate-to-play
is **99.469 s**, failing 30 s. Creation exits cleanly; interaction/restoration
retain the zero-reference shutdown warning. Existing terrain-36 playtest files
remain byte-identical. Broad smooth areas, full landscape/city authorship,
other complete seeds and human approval remain outstanding.

The first-play water-map follow-up is completed by the newer entry above; this
baseline's 10.139 s map-readiness wait remains historical evidence. Its cold
planning, scene initialization and landscape coverage findings still motivate
the remaining native work. No content or readiness work may be removed to
satisfy the timer. The older milestones below preserve their evidence; their
angular-margin diagnosis is superseded by the scoped physical fix above.

## Historical refined island shores and laboratory — 2026-11-28

The [native laboratory](GENERATION_LAB.md) now supplies versioned LFP1 v2 lake
curves, asymmetric coves, shallow shelves, variable banks, dissected ridges and
coastal transitions. New ordinary **Inhabited island · varied shores** worlds use
immutable terrain 37 and frozen original guide data. Saved terrain 36 and the
protected human save remain unchanged. No runtime JSON or per-cell GDScript
processing was introduced. Existing v1 programs reproduce their retained pixels.

Three laboratory compositions pass 87 capture checks; the v1 replay passes in
86 headless checks. The physical integration preserves 15 legacy terrain
fingerprints, fits roads within the unchanged earthwork policy, and bakes all 15
water sections. Canonical stored-precision contacts prevent false overfill on
reload; dry regenerable region compaction preserves wet records and quantities.
The final focused water check passes 22 assertions, including exact quantities
and zero pending/settling regions after reload. Its final rerun
`reports/checks/20261128T143650734434Z` also separates distant equal-level
lakes when checking catalog enclosure; all 22 assertions pass.

`reports/inhabited_island_world/20261128T141848823804Z` passes 116 functional
creation/interaction/fresh-restore assertions with vegetation enabled. Strict
QA still fails the known zero-reference ObjectDB warning in the latter two
processes. Complete cold-plan Generate-to-play is **94.855 s**, failing 30 s.
A preceding resource-loading access violation (`20261128T141446226312Z`) remains
unexplained; successful retry is not a crash fix. Evidence, rejected trials and
cold-fixture restoration metadata are linked from the laboratory record.

All six final lake views were inspected: ground vegetation is present and the
three outlines differ, but smooth banks, broad plain areas and inconsistent
planting remain. Lake 2's near margin has an angular patch in the overview;
first reproduce it with matched resident-terrain/water diagnostics. Human
approval, broader fitted-world seeds, shore/countryside compositions, distinct
connected town/city graphs, continuous drainage and missing infrastructure remain
open. The laboratory's coverage masks are proposals, not production density edits.
Return at the next lake-margin diagnostic/human review, then compose reusable
shore habitats and settlement graphs. Closure needs ground and overview review,
physical contacts/edits/reload, wider seeds, clean exits and the complete cold
path below 30 s without removing content or shifting work after readiness.

## Inhabited island recipe and ordered playtest — 2026-11-28

Historical first milestone: **Inhabited island · first playtest**, with
native terrain 36 and version-9 recipe profile 2 preserving prior saved identities.
The first seed has 36 city buildings, two 16-building towns, four four-building
communities and two lookouts. Native/legacy checks pass; ordinary creation,
interaction and fresh restoration pass 109 functional assertions. Strict QA
still fails on a zero-reference shutdown warning in interaction/restoration.
The exact save `Island_1703_b743c970` is protected for the requested human review.

The inspected certified overview still shows a nearly square coast, very straight
long lakes and separated street clusters. These are explicit design limitations,
not an accepted reproduction of the reference. Ground-level and human review,
broader seeds, continuous waterways and missing infrastructure remain open in
the [island design and staged acceptance contract](INHABITED_ISLAND.md).

The first complete cold-plan Generate-to-play is **80.142 s** in
`reports/inhabited_island_world/20261128T112502004352Z`; the 30-second target fails.
After human layout review, continue cold route planning, generation scene
initialization (19.686 s), first-play landscape coverage (12.873 s) and map
preparation (8.530 s). Preserve content and the complete timer boundary; this
different recipe is not a controlled speedup comparison with Metropolis.
Closure requires the complete cold path below 30 s and clean exits. No older
requirement is superseded.

## Native generation batches and whole-path latency — 2026-11-28

Road/foundation packets, approach surveys, frozen outdoor queries, map raster
and cache publication now use native batches. Initial structure/model storage
uses complete compact records; portable publication has bounded copy/flush
workers. An unchanged shutdown capture no longer repeats the durable save.
The final source Metropolis run `20261128T103705614198Z` passes all 109 functional
checks and preserves all four map pixel hashes, but all three exits retain
the known zero-reference ObjectDB warning. Generate-to-play is 89.903 seconds
with a cached placement plan; the earlier cold run was 119.416 seconds.
**the complete 30-second target and complete native migration are not achieved**.

Remaining work is repeated native route search, duplicate initialization and
first-load preparation, residual script planning/placement, and compact typed
plan records. Resource-handoff integration passes, reducing first-play building
registration from 5.128 s to 21 ms; first-play loading still takes 39.174 s. Continue from
these measured costs rather than adding ineffective caches or weakening world
quality. Closure requires the ordinary cold Generate-to-play path below 30 s,
unchanged generated content, durable publication, fresh restore and repeatable
clean exits. No export or new visual approval is claimed. The current evidence,
rejected trials and exact remaining contract are in
[NATIVE_GENERATION.md](NATIVE_GENERATION.md#roads-foundations-map-and-publication-batches-2026-11-28-in-progress).

## Strict walking-performance qualification — 2026-11-28

Positive model-coverage reuse now passes 53 combined native readiness checks,
including the default path. Actual-world frozen replay reduces median query
cost 14.622 to 6.770 us (53.7%), with identical oracle answers and collision state.
The encompassing route changed runtime inputs, so it is not an FPS qualification.
Corrected final-camera controls localize 2,400 model draws and roughly 3 ms of CPU
rendering in the heavy building view; larger pages do not prove an improvement.
Default-cache walking/mining/explosions and the complete 61 FPS/headroom matrix
remain open. [Evidence and limitations](../issues/runtime-performance/WALKING_LAB.md#verified-positive-model-coverage-reuse---2026-12-02).

Latest clean ordinary tower walking/mining/explosion check (20261202T115344708845Z)
still fails: p99 26.145 ms, maximum 41.522 ms, 715 critical / 4,801 frames. All
actions complete and sources stay consistent. The tested frozen spatial merge
misses most visible work (only one draw removed) and is not adopted. A separate
valid diagnostic reaches 96.369 ms with 58.880 ms physics callbacks across five
catch-up ticks. Return with narrower actor/native collision and renderer-owner
costs, measured fixes, and the unchanged complete 61 FPS/headroom matrix.
[Evidence and rejected controls](../issues/runtime-performance/WALKING_LAB.md).

2026-12-02 material follow-up: the engine's null Texture2D property is an OBJECT
Variant, while the atlas white-layer Dictionary key is NIL. The raw lookup fails;
normalization succeeds and eliminates 134 private fallback groups in the optional
conversion diagnostic (180 to 52 materials; 241 assertions pass, peak near pixel
error 1/255). Production-path integrated walking/mining/explosion and same-scene
binding cost controls are pending; no stable-61 claim follows. Failed probes and
archive-lease interruptions remain in the [walking lab](../issues/runtime-performance/WALKING_LAB.md#shared-material-lookup-defect--2026-12-02).

2026-12-01: [latest saved-island evidence](../issues/runtime-performance/WALKING_LAB.md#latest-saved-world-investigation--2026-12-01)
retains outdoor, populated/trader and normal-desktop walks plus explosions,
bucket transfers and mining. The native publication batch passes 643 assertions;
identical 1,028-owner bookkeeping median improves 1.027 to 0.493 ms. This does not
close whole-frame performance: the valid lightweight repeat has p99 19.936 ms,
maximum 35.831 ms and 86 critical frames out of 3,337. The source save root remains unchanged. The
baseline lake waterline 2 cm assertion fails, and the legacy mine route cannot
run on this island. Return with matched frame-tail attribution, corrected lake
contact, suitable cave/interior fixtures and the full unchanged 61 FPS/headroom
route/presentation matrix before closing the requirement.

The subsequent callback investigation identifies catch-up ticks multiplying
background character preparation. Admission/restoration now receive one slice
per rendered frame while safety checks remain per tick; 30 lifecycle assertions
and clean shutdown pass. Whole-frame proof is still pending. The walking recorder
now supports continuous ordinary mining and projectile-triggered barrel blasts,
with action completion gates and no timed capture/probe work. See the same lab
contract for retained calibration, failed diagnostic runs and remaining work.

The ordinary action route completes after preparing/retaining one dormant handgun
presentation (87 assertions pass); measured first equip falls 67.4 to 12.8 ms,
but its first frame remains 30.4 ms. A subsequent diagnostic still has 258 critical
frames, p99 21.8 ms and maximum 33.3 ms. Post-route controls attribute 3,190 draws
to structures and 3.30 million primitives to terrain in the expensive coastal
view. Return with shadow/pass attribution, an equivalent rendering optimization,
and the unchanged full-frame qualification matrix; no stable-61 claim is made.

The subsequent exact-terrain occlusion control removes 1,638 draws and 1.40 million
primitives while preserving every pixel in the measured image region. A bounded
streaming candidate passes 649 lifecycle/equivalence assertions; its first strict
walking/mining/explosion route is valid but still fails (p99 18.29 ms, maximum
37.52 ms, 126 critical frames). Return with production image/lifecycle verification,
remaining mining/publication spike attribution, and the full unchanged route and
pacing matrix. The requirement remains open.

Open: establish and resolve every critical walking interval against the
[61 FPS / 20% headroom lab contract](../issues/runtime-performance/WALKING_LAB.md).
The compact source-gameplay lab retains all frames, physical traversal, save/build
identity and negative-control gates. A native mesh-switch GPU readback is reproduced and a bounded CPU-cache candidate
is tested locally: lightweight route p99 improves 39.783 to 24.832 ms, but
352/2,168 frames still exceed 16.667 ms. Commit/push of this source checkpoint was
authorized on 2026-11-28; normal-play human acceptance remains open. Return with repeated causal comparisons,
normal-desktop pacing, the full route matrix and human validation. The approved
vegetation appearance remains the baseline.

Large-island buildings are now the priority: the 60-flat diagnostic walk
(`20261201T141328638698Z`) fails at p99 23.519 ms / maximum 40.464 ms. Static-model
collision callbacks multiply per-asset allowances (over 8 ms combined), with
character physics and terrain publication also contributing. The close façade
render control is cheap and cannot explain all building angles. Next evidence
must cover collision reuse/governance, broader views, and strict ordinary actions;
no Godot engine limitation has been established. Terrain lifecycle tests now pass
649 assertions and the pre-landmark full script compilation passes 1,780 scripts.

Latest follow-up uses the newer Crystal Ridge save, with each root revision
recorded separately in the lab. Exact native model geometry reuse passes 244
placement and 34 door assertions; combined static callbacks fall in the retained
worst-frame samples, but strict walking remains failed. The valid Crystal Ridge
apartment baseline/candidate have 226/279 critical frames (maxima 32.63/38.53 ms),
so the terrain retirement change does not establish a route speedup. It moves
body disconnection and nested shape/payload release into the existing soft slice;
654 lifecycle/planner assertions pass. The latest ordinary action route completes
five mining contacts and one projectile-triggered, settled explosion, yet retains
49 critical frames and a 31.22 ms maximum. Low-health and stationary-survey deaths
remain invalid cases, separately preserved. Return with valid building-area
physics/publication attribution, repeated strict capacity/pacing and wider views;
stable 61 FPS and any unavoidable engine limitation remain unproved.

Attribution checkpoint: a complete-selection readiness shortcut passes matched
254-assertion fixtures and reduces 512 dense-model queries from median 30.579 ms
to 0.119 ms. It does **not** reduce actual apartment structure-readiness time
(1.140 s before / 1.200 s after over 28,052 character-provider calls). The strict
candidate still has 136 critical frames and a 42.895 ms maximum. This scoped
benchmark is not the cause or solution of the overall building slowdown. Further
behavioral changes await native block/model/dispatch and process-callback
attribution with matched controls, as requested by the maintainer. Latest save
revisions, invalid trials and remaining full-frame failures stay in the lab.
The newer `b3c94506...` save diagnostic retains 162 critical frames and a
45.748 ms maximum; physics callbacks take 29.487 ms in that frame. Native
readiness visits 138 families / 4.10 million model calls. All 265 placement
assertions and both regular/native-internal callback calibrations pass. Detailed
timing remains opt-in. Matched frozen replay now measures 25.37 µs per full
query versus 39.89 µs instrumented, with unchanged collision state and identical
instrumented answers. Bypassing model checks changes two of 64 envelopes. The
less intrusive route still has 88 critical frames, maximum 28.207 ms. The new
building-front route targets the heavy view that the original departure left
behind; actual frame causes and strict qualification remain open.
Normal 60-cap/VSync frontage runs now average 59.77 FPS (apartments) and
58.22 FPS (tower), but peak at 44.773 / 62.261 ms. These are valid diagnostics,
not capacity evidence. They retain CPU-heavy callbacks/drawing and distinct
low-CPU draw waits; a frozen pacing comparison holds approximately 60 FPS and
does not explain sustained 40–55 FPS alone. Return with narrower CPU/scheduling
traces, matched changes and strict walking/mining/explosion repeats. No engine
ceiling or universal resolution is established.

The renderer-marker follow-up (`20261202T002523144782Z`) remains valid but
failing, maximum 40.092 ms. All retained CPU gaps match by absolute timestamp;
the largest scene-setup gap is 6.256 ms, while the worst frame spends 28.425 ms
before process and includes 5.081 ms of structure readiness. The prior tower
route has a one-second 45.57 FPS segment. Windows rejected the bounded scheduling
recorder before capture; no engine limitation follows from that recorder failure.
Shared coordinate preparation is checked against the existing exact query path;
the lab retains the evidence and return gates.
The longer matched replay now supports adopting shared preparation: 13.8% lower
median query time, 12.5% fewer cycles and 24,576 identical candidate answers.
Commit `13eba551` passes 272 production-path placement assertions; admission
instrumentation also passes the 30-check character lifecycle regression.
It also exposes a separate 179.337 ms walking frame, including 152.239 ms of
population admission during one physics step. The next eight-step catch-up is
an effect of that hitch. Attribute the admission suboperation before redesigning
it; rerun strict walking/mining/explosions after the measured query change.
The first post-adoption tower diagnostic is valid but still fails (27.927 ms
maximum); it does not reproduce or resolve the 179 ms admission hitch. Frozen
tower controls measure model-submission and ground-cover costs without changing
production content. Preserve these limits and complete strict action coverage.

Latest action diagnostics complete five mining contacts and one settled explosion,
but eight critical frames remain (maximum 35.173 ms). Independent cold admission
probes identify 222–237 ms of first-use render preparation: texture arrays and
merged surfaces each contribute over 100 ms. The candidate bakes the unchanged
render representation before gameplay; 246 rendered, 19 anatomy and 12 admission
assertions pass. Cold render preparation falls to 1.652 ms and total first-actor
initialization to 14.186 ms. Whole-world qualification remains open. The 179 ms tower hitch remains separately
unresolved until direct attribution matches. Return immediately after parity to
latest-building walking, mining and explosion qualification; do not infer stable
61 FPS, human acceptance or an engine ceiling from the scoped cold-start repair.
Full evidence, failed bake attempt and storage lifecycle remain in the walking lab.

Post-bake lightweight qualification is complete and still fails. Latest tower
frontage has 100/2,903 frames above 16.3934 ms, maximum 49.458 ms. The valid action
route completes five mining contacts and one settled explosion, with 8/8,921
budget violations and a 103.236 ms maximum during walking. The worst intervals
spend 47.811/99.466 ms drawing. Save/source hashes match. Return with completed
GPU spans and CPU marker bounds to distinguish GPU execution from submission or
waiting, then make matched corrections and repeat strict routes. Stable 61 FPS
with headroom and an engine-limit diagnosis both remain unproved.

Completed-device profiling identifies and controls its own logging artifact:
quiet stdout removes 29 periodic 14–19 ms outside-physics gaps while preserving
errors and all measured frames. The quiet tower diagnostic still reaches
43.021 ms, with 7.3 ms CPU scene-setup gaps plus catch-up physics; retained GPU
spans reach 6.011 ms. This narrows attribution but does not explain the lightweight
49/103 ms drawing stalls or establish an engine ceiling. Continue narrower
CPU/wait controls before changing renderer/physics algorithms, then repeat strict
building and ordinary-action qualification. See the walking lab for all receipts.


Owned-process stack sampling now distinguishes CPU occlusion task waits, render
command recording and GPU frame-fence waits. Decoding was moved after measurement
because the first implementation added substantial CPU overhead. The corrected
latest-save tower still fails: 118/2,958 frames exceed 16.3934 ms, maximum
40.434 ms. The sampled action route completes five mining contacts and one
settled explosion but retains 14 violations, maximum 22.678 ms. The earlier
103 ms stall did not recur and is not considered fixed. New save revisions stay
separate. These are diagnostic samples, not inclusive operation timings or an
engine-limit claim. Matched cost controls and direct attribution of the rare
long drawing stalls remain required; see the walking lab.


Model pages now prepare their CPU transform cache before the full GPU upload,
addressing first-edit readbacks during prop deletion and door/rig hiding. All
88 rendered model-horizon assertions pass, including the previously failing
bounded deletion and the unchanged dense memory gate. Whole-world verification
is pending in the combined tower walking/mining/explosion capture. Finer spatial
pages alone remain rejected as a solution (61.139 ms maximum); sparse mesh
batching remains diagnostic until its matched cost and visual checks complete.
Stable 61 FPS remains unqualified; see the walking lab for the retained failures.


The model-cache counterfactual now measures first edits at 8.1–8.7 ms without
the CPU copy versus 4–5 microseconds with it, with identical resulting buffers.
Sparse automatic-instancing controls show no reliable CPU gain and remain
unadopted. Completed integrated repeats remain invalidated by changing sources;
all failures stay recorded. Runtime identity now follows loaded harness test
dependencies while retaining every production source/resource/binary. Clean
whole-route 61 FPS qualification and sustained building draw costs remain open.

## Metropolis and inhabited-region recipe — 2026-11-27

The additional ordinary starting recipe plans a 36-building city containing all
three grand buildings and every medium type, six eight-building communities,
two large bridges and a small footbridge. The source 1703 plan, native preview,
297 final-terrain/cache checks and focused native/source-release regressions
pass; the complete [contract and evidence](METROPOLIS_REGION.md) retain failures.
Deep generation variants add actual masonry roots; full road shoulders are
reserved; existing city-to-village connections are reused. The three landmarks
have named map destinations. The original catalog assets and existing saves
remain intact.

The user approved temporary QA headroom; normal generation/publication now passes.
The first attempts caught cleared model attachments on footing variants and a
large-room survey overflow. Exact attachment preservation, independent geometry
proof and sparse, bounded room pages correct those failures; their stages and
logs are cold-retained. The final same-world workflow passes creation (6 checks),
interaction/landmark cells (66) and fresh restoration (23), with exact inventory
and merchant stock. Its verified archive retires 68,116,532 owned bytes; earlier
failed shutdown runs remain visible. The intermittent zero-reference exit warning
and full headless catalog cleanup gate still need a lifetime investigation and
repeatable clean exits before export qualification. Repository storage limits
remain unchanged. This is source-checkout
scope. Installed export, full-world visual/site approval and populated-world
performance remain unqualified; preview/contact success does not close them.

## Three grand buildings — 2026-11-27

Additional ordinary Building / Prefab choices now include Foundry Court (60
flats), Saint Brigid (large two-level crypt, nave galleries and twin bell towers)
and Needle Street (ten storeys, 58 flats and eight street shops). Each exceeds
twice Homestead Manor's independently measured supported clear floor area; the
cathedral also exceeds twice its full bounds in every axis. Native placement,
independent-owner restore, single-block removal, landing headroom and physical
up/down checks at each core's first/last flight pass the final 81-check rendered
run, `20261127T103514993703Z`. Normal player-world catalog availability and an
unchanged source-save hash also pass. Rendering exposed an open cathedral gable;
the final inspected views show its closure, lancet windows and designed crypt
chambers. Clear floor areas are 12,222 / 19,488 / 17,707 m² versus the mansion's
1,592 m²; these are supported, headroom-clear cell columns before furnishing
occupancy, rather than a net lettable-area claim. Exact receipts, review images
and remaining work live in [the grand-building issue](../issues/grand-buildings/README.md).

These additions do not replace approved assets or become generation defaults.
User approval of the exact revision remains open. Terrain-fitting sites,
street-to-interior traversal, excavation/contact and sustained crowded-street
performance need a selected populated site and a requested integration pass;
isolated engineering checks cannot close that acceptance requirement.

Current vegetation regression: [nearby moving gray/shadow bands](../issues/vegetation-lod/SHADOW_BANDS.md) were reproduced as invalid far-proxy projection. The human-verified guard passes 107 causal checks with exact corrected nearby pixels and lower GPU time at the failing view. Physical gameplay passes 189 m with 192 independently verified frames. Human standing/walking validation passed on 2026-11-28; tag `playtest/vegetation-fades-2026-11-28`. Prior cutoff/parity passes did not cover this failure. Archive housekeeping is capacity-blocked with original evidence preserved; see the linked investigation.

## Distant vegetation speckles — 2026-11-27

Starred for future learning: [investigation lessons](../issues/vegetation-lod/LESSONS.md)
are listed in [Notable investigations](../issues/notable/README.md). The human
source playtest confirmed the visible flicker correction on 2026-11-27, followed
by an explicit source snapshot request. Small-stone pop-ins farther away while
approaching are now isolated to a regression in our far proxy's individual-instance
depth/lighting transform and hemisphere orientation. The correction
and 32 m outer fade pass exact nearby parity and full-frame brightness checks.
Final gameplay `20261127T221540936288Z` passes 220.169 m, all 2,162 ticks grounded,
full forest/live actors and 192 raw-hash-verified frames with four stone LOD
crossings. The user accepted this result for commit/push on 2026-11-28. Near-to-next-LOD
handoffs and distracting rectangular vegetation patches have an isolated
[causal comparison](../issues/vegetation-lod/NEAR_HANDOFFS.md): 16 m grouped
opaque LOD changes reproduce the patch effect. The short per-plant fade
preserves exact nearby pixels and completes before the old grouped cutoff.
A 312.75 m physical walk passes with 192 independently hash-verified consecutive
frames, five captured boundary crossings and the complete forest. Brightness
changes by 0.03537%; local median GPU increment is about 0.2 ms. Human moving
review, broader views/tiers and the earlier detail-tail target remain required
before universal closure. On 2026-11-28 the user authorized committing/pushing
this snapshot, tagged `snapshot/near-lod-fade-2026-11-28`; detailed visual feedback
remains separate from checkpoint approval. The earlier
detail GPU-tail target and broader coverage remain open.
[Transition causes, controls, failures and acceptance](../issues/vegetation-lod/TRANSITIONS.md).
[Remaining handoffs](../issues/vegetation-lod/REMAINING_HANDOFFS.md) now have
fixed-population controls: near ferns/bushes/twigs make larger batch jumps than
the later grass tiers. The opaque-tier fade preserves nearby pixels
and passes a real-scene comparison at -0.01088% mean brightness. A 280.342 m
normal physical walk passes with 33 changed-LOD crossings, exact nearby pixels
and 192 independently hash-verified frames. The subsequent
[proxy/horizon/shadow candidate](../issues/vegetation-lod/FAR_HANDOFFS.md) passes
separate causal controls and a 280.067 m physical walk: 21 proxy crossings,
12 horizon crossings and 75 observed shadow toggles after all affected roots
have faded. Nearby parity remains exact and mean brightness changes -0.01337%.
Fixed-scene median GPU cost rises +0.328 to +0.6205 ms; GPU tails, broader
views/lighting remain open; human moving validation of the corrected combined source passed on 2026-11-28. Return gates and retained
failures are recorded there. Commit/push is authorized for the human-verified snapshot. Shared native DLLs are excluded; source restoration requires rebuilding the structures addon.

[Current scope and native rebuild requirement](../issues/vegetation-lod/README.md#human-playtest-and-source-snapshot--2026-11-27).
The stage-by-stage measurements and earlier rejection below remain historical.

Far grass and fern coverage filtering is integrated in the source, uncommitted.
The [42-case diagnostic lab](../issues/vegetation-lod/LAB.md) establishes
subpixel silhouette coverage as the dominant tested cause. Fixed LOD still
flickers; changing wind, specular, received shadows or brightness does not solve
that grass field. White-point removal controls also identify small stones and
flowers, so not every bright point is vegetation shading.

The selected far-fern tier uses seven area/covariance-preserving frond quads
instead of 154 tiny triangles. Nearby authored geometry/materials remain;
existing lighting is retained, with no global brightness or AA change. Shared
startup geometry/uniforms add no texture atlas, temporal buffers or per-instance
CPU updates. Native inactive-surface selection retains boundary/shadow pages and
unchanged instance buffers. The earlier brightening remains removed.

Integration run `20261127T170227179839Z` passes exact prototype/source geometry
and shader equality, nearby/reference pixel equality, lossless capture hashes,
source/save/population preservation and unchanged resource limits. Three accepted
uncapped ABBA groups reduce GPU median by 0.195–0.295 ms and p95 by 0.163–0.252 ms
versus the grass-only renderer. Whole-run overlap occurred during preparation;
no other engine work was observed within the cost windows and six-second margins.
The measured field's mean display luminance rises 0.56% versus grass-only.
Earlier complete-candidate run `20261127T164801248443Z` reduces median by
0.61–0.83 ms against the original opaque renderer. These are source-scene/laptop
measurements, not guarantees for all scenes, devices or unobserved interference.

Normal production gameplay `20261127T171249751501Z`, without trial flags, passes
194.253 m of physical walking/turning with 1,024 forest cells, 8,461 trees, live
actors and unchanged save/runtime hashes. All 48 captured frames are consecutive
and lossless pixel-hash verified. Recorded capture cadence is 16 ms median / 32 ms
p95, not a claim of constant 60 fps. Full gameplay context and sampled movement
images were inspected; [matched comparison and normal gameplay footage](../issues/vegetation-lod/README.md#uncommitted-coverage-and-submission-follow-up--2026-11-27)
are preserved for review. Eight harness negative-control tests pass.

Stone/flower follow-up: the matrix now has 67 cases and nine harness checks.
Controls establish undersampled stone coverage and the flower shader's unbounded
edge multiplier as separate contributors. Source integration
`20261127T183409513441Z` passes geometry/shader equality, nearby/reference pixel
identity, lossless motion and unchanged source/save/population. Far stone and
flower strafe residuals fall to .002893/.005133 from .012497/.097045; field mean
brightness changes approximately -0.036%. No new textures/history or per-instance
CPU work is introduced. Existing nearby vegetation and large boulders remain.
Quiet incremental GPU medians are -.013–+.293 ms, tails +.016–+.401 ms. The .3ms
tail target remains open; do not imply the earlier fern cost win qualifies this
additional detail cost. Physical source gameplay `20261127T190137324274Z` now passes: 194.182 m, all
2,162 movement ticks grounded, full forest/live actors and active far pages for
all four species. Its 48 consecutive frames pass decoded RGB verification;
cadence is 15 ms median / 32 ms p95. Source/save bytes are unchanged and no other
engine job was observed during gameplay. Full context and sampled motion frames
were inspected; human approval and the stated cost-tail target remain open.
Source changes remain uncommitted; the packaged executable was not rebuilt.

Current follow-up: the shared vegetation shader's unbounded edge calculation
produced negative colour values on thin triangles outside the authored shading
domain. Bounds on edge/root/canopy calculations now remove all visible negative
markers in 48 matched full-frame views (up to 1,983 before); the baseline repeat
is exact. Elevated frame 24 has zero extra extreme dark/white impulses versus
no cover, down from 328/1. Brightness changes +0.183% ground / +0.020% elevated,
with unchanged geometry, textures, lighting and LOD distances. Lab evidence is
`20261127T193738421329Z`; normal source run `20261127T194802773430Z` passes
194.161 m, 2,162/2,162 grounded ticks, full forest and 192 consecutive raw-hash-
verified 1080p frames. [Full-frame review and limitations](../issues/vegetation-lod/README.md#shared-shader-domain-correction--2026-11-27)
remain separate from human acceptance. The prior detail GPU-tail target is still
open; no paired performance improvement is claimed. All changes are uncommitted.


**Earlier user rejection:** sampled residual and crop results did not establish whole-frame improvement. That rejection prompted the full-viewport attribution and shared shader correction above; the later human playtest confirmed its visible improvement.

The issue remains open for acceptance of the stone transition/fade follow-up and
broader FOV, resolution, lighting/terrain and other-species coverage. The requested
snapshot is `0fbcb895`; the follow-up lab isolates the approach regression and
records the correction and passing normal movement in the linked transition
investigation. Return trigger: controlled near-LOD/batch-patch comparison, then normal movement
and human validation of any new transition candidate.
Closure requires acceptable
motion and terrain tone with nearby parity and paired cost preserved. The
expensive per-triangle fern candidate, invalid/wrong-crop tests, contended GPU
runs, resource failures and legacy lossy previews remain recorded in the lab.
This lab/integration phase used existing source DLLs; no new export or native
build was needed. A source snapshot was later explicitly requested by the user.
Shared native DLLs are excluded; restoring the snapshot requires a native rebuild.

## Human performance capture on the latest save

The existing five-minute human recorder now accepts an explicit existing player
save through `--human --in-place --source SLOT`. It records full frame cadence,
focus/menu/loading context and player positions, plus rotating subsystem spike
windows, using the current checkout without a world copy or export. Normal player
saving applies; capture retention cannot retire that save. See the
[human capture procedure](HUMAN_FPS_PLAYTEST.md).

The first Hidden Meadow capture retained 227.94 seconds of focused gameplay:
p95 23.751 ms, p99 32.672 ms, maximum 126.027 ms, and 124 intervals over 33.33 ms.
Retained detailed spikes implicate CPU work around physics and actor residency;
the earlier worst windows were overwritten. The ordinary exit saved the world,
but the capture completion handshake was not reached and a projectile/retired
actor transform error was logged. This is useful evidence, not a passing gate.
[Results, limits and next investigations](../issues/runtime-performance/README.md#human-hidden-meadow-capture--2026-11-25)

The [physics/residency follow-up](../issues/runtime-performance/physics-residency-2026-11-26.md)
implements staged saved-corpse admission, explicit owned-body suspension and live
native-body query guards (`271e577f`). The matched two-hotspot route reduced frame
p99 from 27.204 to 22.272 ms and intervals over 33.333 ms from 29 to 1; geometry,
support, reactivation and lifecycle regressions pass. Broader draw/physics
variability, simultaneous combat deaths and uncapped headroom remain unqualified.
Return with retained worst windows and recorder-off/uncapped equivalent workloads
before closing overall performance. The repeatable driver checks save hashes,
endpoints and populations; it is not deterministic full-world replay. Persistent
awareness random streams now use saved actor identity and world seed (`8d5f4bd1`),
with a regression across different scene IDs and global random seeds. The
[corpse/publication follow-up](../issues/runtime-performance/corpse-publication-2026-11-26.md)
identifies and fixes mismatched admission coverage (`da6e5837`) and adds resident
and corpse identity checkpoints. A later human save changed source positions;
comparisons across those hashes are rejected. Full world-state determinism is
still unqualified. Arbitrary human input replay needs retained initial state and
settings, tick-indexed actions and full replay state checks. Normal-exit capture
acknowledgement also remains open; position breadcrumbs alone cannot reconstruct
player actions.

The corpse/publication changes remove discarded rest-pose bodies/shapes/joints
(`6d3304f8`), share per-call exclusion packets and prune the existing model index
(`c5b5f63d`), and eliminate exact render-seam duplicates from dense collision inputs
(`4b25ff19`). Geometry, contact, missing-anatomy and query regressions pass. The
same six-leg replay now checks actor/corpse identities and pauses simulation during
focus setup; its final Hidden Meadow gameplay image was inspected. Overall p99
still does not improve: 21.200 to 21.633 ms, with no net whole-frame CPU gain.
The final repeat overlapped another Godot check and is excluded from timing claims;
unfocused and population-mismatched controls remain rejected. The clean final
build also includes newly registered, unplaced house models, limiting attribution.
The linked report preserves adverse maxima and startup failures. Return with a
stable catalog and exclusive Godot test window to attribute remaining process/draw
bursts and engine waits, then repeated matched normal-desktop and recorder-off/
uncapped evidence before closing the existing 60 FPS gate. Work removed and a
passing replay do not establish overall frame-tail resolution or visual acceptance.

The [frame-tail investigation](../issues/runtime-performance/frame-tail-2026-11-26.md)
decouples water's simulation owners from bounded draw pages (`c41183eb`). Exact
fixed-scene comparisons reduce submissions from 4,974 to 3,928 and draw-thread
cycles by 12.5–19.0%, with immediate current-geometry fallback during edits.
Geometry, stale publication, reload and integrated water regressions pass.
That investigation measured normal-desktop route p99 around 21–22 ms; its
ordinary before/after pairs had population drift, and the fully matched isolated
pair showed no p99 gain. The later corpse/publication results above supersede
its admission-drift diagnosis without changing its timing limitations.
Large isolated presentation waits disappear in a no-presentation diagnostic and
are absent from focused fullscreen controls, but their driver call is unproven.
No product pacing or population setting was reduced. The replay now prevents
physical-input interference, asserts movement, and records presentation/focus
provenance. Remaining corpse restoration, terrain surface publication and engine
wait costs require further attribution and actual-work reduction. Return with
deterministic state checks, equivalent normal-desktop runs and an uncapped
headroom check before closing the existing 60 FPS gate; reduced draw count alone
does not close it.

The [collision-work follow-up](../issues/runtime-performance/physics-residency-2026-11-26.md#collision-work-reduction-follow-up)
now removes only proven interior points from dense convex inputs. On two repeats,
paired construction of 163 exact posed clouds uses 20.5–22.8% less CPU including
filtering; observed preparation slices fall from 11.982 to 4.322–5.234 ms.
Collision boundaries and simulation policy are preserved. One repeat matches all
recorded route outcomes; one is rejected for a population mismatch. Frame p99 is
23.374–23.886 ms versus 22.272 ms previously, so broader frame pacing remains
open despite the construction-work reduction. Retained worst-frame attribution
and recorder-off equivalent workloads are still required to close that gate.

## Local water edit qualification

The final dry 64 m candidate published the correct floor on draw three in all three normal packaged runs, 44.79–63.19 ms after input. One earlier build demonstrated the full cut on draw two, including all 36 visible meshes and colliders. The final profile reduced time to the last worker payload from 63.08 ms to 24.72 ms. Seven owners still awaited staging at the second pre-draw callback. The 255 field checks and the regression for the vegetation support rollback passed. Milestone 5 stays open for repeatable two-frame publication and frame pacing. [Final runs and stage timings](WORLD_EDIT_EXPERIMENTS.md#dry-cut-after-the-support-fix) · [Passing earlier dry run](../reports/checks/20261125T182711488299Z/console.log)

A 2 m radius World Editor dig and fill in a submerged Cedar Vale lakebed conserved 27,698,261,603 mL. Both missed draw two. The same package missed all nine changed collider probes on draw two for the dry 64 m cut. The [experiment plan and receipts](WORLD_EDIT_EXPERIMENTS.md) track the separate causes and the proposed combined water brush.

The opt-in world editor supports off-centre excavation, filling and measured water edits. The packaged preview passed both nearby terrain edits in one draw and conserved 0.25 m³ and 1 m³ across addition and removal. The 211 m remote stroke took 62.9 ms on draw five in the latest package. The first-person cold addition fell from 92–524 ms in the baseline to 27.0 ms on draw two and 18.8 ms on draw one after dispatching its missing occupancy at input and acting on worker completion. First-person 128 m fills previously took 463–477 ms. Full-footprint publication, steady frame times, multiplayer editor parity and human visual acceptance remain open. [Packaged strategy results](REAL_TIME_TERRAIN_AND_WATER_EDITING.md#packaged-strategy-editor-results)

In the latest packaged 64 m wet cut, terrain staged at 55.4 ms and detailed water at 183.9 ms. The result appeared at 216.9 ms. Zero of nine final probes matched on draw two and all nine matched after publication. Both cut angles now bind the vegetation and water systems to the viewing camera. The packaged above-water and submerged editor handoffs passed. The same pack recorded 30.2 ms at sea and 46.9 ms at the lake, and both banks met the 2 cm contact tolerance. In the packaged lake crater the surface met all four walls of a paid construction cube within 1 cm and removal restored the previously occupied water. The two-frame, sustained frame-time and human visual gates remain open. [Game measurements and corrected views](REAL_TIME_TERRAIN_AND_WATER_EDITING.md#packaged-strategy-editor-results)

The [Cedar Vale release measurements](REAL_TIME_TERRAIN_AND_WATER_EDITING.md#local-edit-measurements-on-cedar-vale) cover the complete wet cut, both shoreline explosions, their two camera views, detailed water, collision, and frame intervals. The finite cut completes with conserved quantities and zero main-thread receiver retries. Milestone 5 remains open for joint publication within two draws and 33.33 ms across the full footprint, including shoreline contact.

## Distant barrel chains in saved worlds

The [Hidden Coast crater backlog](../issues/explosive-combat/README.md#hidden-coast-crater-backlog) includes 37 saved edits competing with background water settlement. The live store now supports 8,192 regions and generated-water packs support 160 MiB of decoded records. Stationary gameplay and save/reload confirmation remain open.

[Shoreline mining in normal gameplay](../issues/explosive-combat/README.md#shoreline-mining-in-normal-gameplay) tracks a separate source fix for tool strikes that stopped while waiting for water or a crater edit. Gameplay verification remains open.

The previous remote check covered resident barrels 160 m from the player.
The Windows package now includes the fix for unloaded barrels. Saved chains completed about 1.3 km from a stationary player in the installed-pack check. [Saved-page investigation and release checks](../issues/explosive-combat/README.md#saved-barrels-beyond-the-player)

## Full-cut physics and timing decision

The central preview covers at most four owners. The 64 m resident cut now bypasses it and schedules all 36 definitive terrain owners together. The [redesign and calculated budgets](WORLD_SYSTEMS_DESIGN.md#full-cut-decision-from-the-packaged-replay) explain why a centre-only preview could never satisfy the outer probes. The [repeated dry edits](WORLD_EDIT_EXPERIMENTS.md#repeated-dry-edits-on-one-packaged-build) include a passing packaged cut and missed deadlines on the same build.

Commit `3649dfb0` wakes overlapping gameplay rigid bodies when edited colliders publish. The packaged Cedar Vale control left a resting debris-layer body suspended over the ordinary cut. With all 36 final resources available for replay, nine changed rays matched on draw one, but the body stayed asleep over seven physics ticks. The replacement took 0.59 ms. The patched executable test mounted the committed terrain script over the same PCK. The ordinary cut then released the inside body and preserved outside support. Replay with the gameplay-layer wake took 1.24 ms, versus 7.90 ms in a trial querying all layers. On draw two at 25.01 ms, all nine footprint and all eight perimeter probes matched and the physics server reported downward velocity. The scene body first moved on draw three at 40.21 ms. These observations exclude construction from the replay and do not measure physical screen presentation. The layer mask is configurable for mods. The default covers gameplay layers above the reserved static world and structure layers. [Original ordinary cut and replay](../reports/checks/20261121T091513839473Z/engine.log) · [Patched cut and replay](../reports/checks/20261121T091935184342Z/engine.log)

The actual unpredicted full cut reached its complete draw in 176.96 ms with a worst edit interval of 23.98 ms. Zero of nine changed probes matched on draw two. The original packaged control was 155.71 ms. The camera run showed the excavated walls and floor from both sides. The local wake change fixes lost support and earns no latency or throughput credit. These runs shared the host with other processes. Startup and GPU presentation are unqualified. The supplemental resource-pack runner reported four live resources at shutdown. Its smoke and timing results cannot qualify a clean release export. The isolated run receipts identify the original and supplemental pack hashes. [Cut views before and after](../reports/checks/20261121T091715574004Z/run.json) · [Candidate receipt](../reports/checks/20261121T091935184342Z/run.json)

On the patched packaged route the actual sea barrel reached matching detailed water, collider and ground on draw eight at 129.57 ms from terrain admission. The lake barrel took fifteen draws and 248.20 ms. Both camera pairs showed the crater filling from the shore. The largest measured floor-to-collider error at the two blast probes was 0.027 mm. Both immediate shoreline checks passed within 2 cm. The world loaded and both teleports completed on this run. Bucket quantity was conserved. Mining missed the two-frame check. The source save hash was preserved. The shoreline p99 frame intervals outside marked diagnostics were 67.88 ms at sea and 26.61 ms at the lake during this camera run. Repeated uninstrumented timing, rendered rigid-body response on draw two, and an unpredicted matching playable surface by the deadline remain open. [Detailed shoreline timings](../reports/checks/20261121T092117756239Z/normal_gameplay_blast_performance.json) · [Gameplay and contact checks](../reports/checks/20261121T092117756239Z/engine.log) · [Sea angle one](../reports/checks/20261121T092117756239Z/player_shore_after.png) · [Sea angle two](../reports/checks/20261121T092117756239Z/player_shore_after_reverse.png) · [Lake angle one](../reports/checks/20261121T092117756239Z/player_lake_after.png) · [Lake angle two](../reports/checks/20261121T092117756239Z/player_lake_after_reverse.png)

## Changed-triangle publication trial

The [architecture comparison and migration gates](WORLD_SYSTEMS_DESIGN.md#architecture-choices-for-interactive-world-edits) record the remaining decision on resident collision, its dependencies and the evidence for resuming implementation.

**The two-frame gate failed.** The packaged 1080p Cedar Vale comparison ran on the RTX 4050 Laptop using PCK `48043c3f5d6aa81e508262a14b6fbd3c101d4b76af23717c4db6a10152e221bd`. The candidate requires `--triangle-page-terrain`. Normal gameplay uses the existing resident tile path.

| Normal gameplay action | First matching draw on the candidate | Worst frame interval |
|---|---:|---:|
| 64 m cut | 159.94 ms from input to the complete draw | 25.48 ms during the edit |
| Sea barrel | Draw 6 at 96.57 ms from terrain admission | 50.11 ms outside diagnostics (p99 29.59 ms) |
| Lake barrel | Draw 15 at 232.08 ms from terrain admission | 30.25 ms outside diagnostics (p99 25.24 ms) |

The full cut still had **0 of 9** changed footprint probes matching on draw two at 43.08 ms. The first local terrain appeared on draw four at 61.73 ms. The candidate split canonical triangles into 8 m horizontal pages, kept identical pages live, reused scene nodes for all 120 changed pages, and merged coplanar collision faces. The first trial before restoring planar merging and exact seam comparisons took 171.19 ms. The full-cut reference on the prior default was 102.53–123.67 ms. [First trial](../reports/checks/20261121T083001808708Z/engine.log) · [Cut timings and exact triangle comparison](../reports/checks/20261121T083406868800Z/engine.log)

A control using the default terrain path in this same PCK took 127.27 ms for the complete cut, with a 26.07 ms worst edit interval. Its 36 render owners matched independent reconstruction and its 3,750 collision samples were byte-identical to the reference. The 8 m candidate was 32.67 ms slower on this comparison. [Same-package control](../reports/checks/20261121T083846972823Z/engine.log)

For the final cut, **45,367 of 56,610** visible output triangles were new when compared by winding, positions, normals, color and both UV channels. 11,243 survived exactly and 10,959 prior triangles disappeared. The trial still regenerates unchanged triangles inside a changed page. The worker field edit took 8.24 ms. Mesh building consumed 110.63 ms of summed worker time, some of it concurrent. The 3,750 final rays agreed with the prior default on every hit and miss. Maximum range difference was 0.123 mm. All checked current render owners matched fresh reconstruction. Nine stale, inactive owners were hidden and excluded from physics. [Candidate rays](../reports/checks/20261121T083406868800Z/brush_contacts.json) · [Reference rays](../reports/checks/20261121T011613680089Z/brush_contacts.json)

At both shores the first changed collider, visible crater and detailed water appeared on the same draw. Terrain and physics agreed within 0.027 mm at the blast probes. The immediate shore contact pass found no gap over 2 cm at 23 sea samples and 26 lake samples. In the separate camera run, sea took 106.86 ms and lake 209.28 ms. Both angles show the inlet opening, and both submerged views show the excavated bank. Mining also missed its two-frame limit. [Timing run](../reports/checks/20261121T083640833883Z/normal_gameplay_blast_performance.json) · [Camera run and waterline checks](../reports/checks/20261121T083517543904Z/engine.log)

The separate construction check placed and removed a cube through gameplay. Water was excluded from its solid interior, reached all four walls within 1 cm, and recovered after removal. [Contact log](../reports/checks/20261121T083734481487Z/engine.log) · [Above water](../reports/checks/20261121T083734481487Z/object_contact_above.png) · [Submerged](../reports/checks/20261121T083734481487Z/object_contact_underwater.png)

| Scene | First angle before and after | Second angle before and after |
|---|---|---|
| Cut | [Before](../reports/checks/20261121T083406868800Z/cut_before_angle_1.png) · [After](../reports/checks/20261121T083406868800Z/cut_after_angle_1.png) | [Before](../reports/checks/20261121T083406868800Z/cut_before_angle_2.png) · [After](../reports/checks/20261121T083406868800Z/cut_after_angle_2.png) |
| Sea | [Before](../reports/checks/20261121T083517543904Z/player_shore_before.png) · [After](../reports/checks/20261121T083517543904Z/player_shore_after.png) | [Before](../reports/checks/20261121T083517543904Z/player_shore_before_reverse.png) · [After](../reports/checks/20261121T083517543904Z/player_shore_after_reverse.png) |
| Lake | [Before](../reports/checks/20261121T083517543904Z/player_lake_before.png) · [After](../reports/checks/20261121T083517543904Z/player_lake_after.png) | [Before](../reports/checks/20261121T083517543904Z/player_lake_before_reverse.png) · [After](../reports/checks/20261121T083517543904Z/player_lake_after_reverse.png) |

## Joint publication on the packaged shoreline route

On Cedar Vale at 1920 × 1080, detailed water and terrain first matched the changed physics surface on the same draw at both shores. The two-frame deadline still fails. Measurements below use the installed PCK `5e1b972205702db74a367314c4acf2d359bffaae0982d391cef9a91ce6ecb9ed` and matching external DLLs on the RTX 4050 Laptop. The camera run includes image readback, so use the separate timing run for frame intervals.

| Gameplay edit | First complete draw | Frame interval on the timing route |
|---|---:|---:|
| Full 64 m cut | 123.67 ms from input | 20.52 ms worst during edit |
| Sea barrel | Draw 7 at 109.97 ms from terrain admission | 27.18 ms p99, 72.24 ms worst outside marked diagnostics |
| Lake barrel | Draw 10 at 164.94 ms from terrain admission | 19.12 ms p99, 20.18 ms worst outside marked diagnostics |

In a repeat with camera capture disabled, the cut center first drew at 40.54 ms and the full cut at 102.53 ms. The worst interval was 33.88 ms. Zero of nine changed probes matched on draw two at 31.13 ms. [Repeat cut trace](../reports/checks/20261121T011935846249Z/engine.log)

The cut center in the two-angle run first drew at 49.03 ms. At draw two (32.65 ms), none of nine changed footprint rays matched their final heights. All 36 final mesh owners matched independent reconstruction. The 3,750 final collision samples retained SHA-256 `7dc3e40586d22445ea73b03be2089d26eccdcb44bdac14bb45380ed94bfac725`. The brush receipt attributes 8.71 ms to the density edit and 106.07 ms of **summed worker work** to mesh building. Some of that work overlaps. [Cut trace](../reports/checks/20261121T011613680089Z/engine.log) · [Cut collision samples](../reports/checks/20261121T011613680089Z/brush_contacts.json)

The camera run observed sea contact on draw 6 at 96.03 ms and lake contact on draw 10 at 163.71 ms. The first accepted floor and detailed water reached the screen together on both runs. The sampled ground triangles and physics agreed within 0.027 mm. The immediate waterline checks found no gaps beyond 2 cm at 23 sea and 26 lake samples. The constructed cube excluded water inside and had water within 1 cm of all four walls. Both camera pairs show the new inlet. The underwater views show the excavated bank. Lake mining also missed its two-frame assertion. [Timing and command-stage trace](../reports/checks/20261121T011517656506Z/normal_gameplay_blast_performance.json) · [Contact and mining](../reports/checks/20261121T011701032355Z/engine.log) · [Object contact](../reports/checks/20261121T011759512031Z/engine.log)

| Scene | First angle before and after | Second angle before and after |
|---|---|---|
| Cut | [Before](../reports/checks/20261121T011613680089Z/cut_before_angle_1.png) · [After](../reports/checks/20261121T011613680089Z/cut_after_angle_1.png) | [Before](../reports/checks/20261121T011613680089Z/cut_before_angle_2.png) · [After](../reports/checks/20261121T011613680089Z/cut_after_angle_2.png) |
| Sea | [Before](../reports/checks/20261121T011701032355Z/player_shore_before.png) · [After](../reports/checks/20261121T011701032355Z/player_shore_after.png) | [Before](../reports/checks/20261121T011701032355Z/player_shore_before_reverse.png) · [After](../reports/checks/20261121T011701032355Z/player_shore_after_reverse.png) |
| Lake | [Before](../reports/checks/20261121T011701032355Z/player_lake_before.png) · [After](../reports/checks/20261121T011701032355Z/player_lake_after.png) | [Before](../reports/checks/20261121T011701032355Z/player_lake_before_reverse.png) · [After](../reports/checks/20261121T011701032355Z/player_lake_after_reverse.png) |

Terrain workers now notify the main thread when accepted fields and mesh packets become available. Local water workers notify it on completion. Both handoffs share their existing per-frame work allowance with normal polling. A ready terrain group can replace a temporary cut when it covers the preview and the required neighbours. Matching collider counts permit reuse of the registered body. Water completion is recognized even when ocean admission resumes between worker callbacks. An earlier packaged trial exposed that stalled completion. Native meshing now shares the vertex height between material and visibility evaluation and reserves each encoded packet once. [Native byte comparisons](../reports/checks/20261121T010609990667Z_terrain_edit_core_parity.json) · [Headless publication checks](../reports/terrain_publication_probe.json)

The measurements support keeping the two-frame and 60 Hz gates open. The cut still produces 16,892 output collision triangles, including 10,831 found in the old mesh, even with all 36 scene nodes reused. Removing the notification wait alone cannot cover that work. Before further scheduler tuning, measure a resident representation that changes only the affected triangle and collider ranges against the same 36-owner and 3,750-ray references. At the shores, measure preparation of the detailed water boundary from the accepted terrain revision separately from node upload and the final swap.

## Packaged cut and detailed ocean contact

On the pinned 1080p RTX 4050 Laptop Cedar Vale route, the 64 m cut took **121.10 ms** from input to the complete draw, down from 138.21 ms. Its field update took 10.65 ms, down from 26.75 ms. On draw two at 30.69 ms, **0 of 9** changed collision probes matched. The center first matched on draw five. Worst frame interval was 35.70 ms. All 36 installed terrain tiles matched fresh reconstruction across every mesh channel. The 3,750 post-edit collision samples were byte-identical to the prior fixture. [Cut trace](../reports/checks/20261121T002846250447Z/engine.log) · [Collision samples](../reports/checks/20261121T002846250447Z/brush_contacts.json)

The native page initializer resolves geological and cave bounds for a complete page. The terrain worker starts the committed mesh jobs while the private center preview is running. A late preview cannot cover a section already installed. The native comparison checked 16 unchanged serialized artifacts and directly compared generated pages against scalar density and material samples on six generators, including caves, roads and world limits. [Native parity](../reports/checks/20261121T002623641478Z_terrain_edit_core_parity.json)

At sea the terrain and physics previously arrived while the procedural ocean was still covering the target. The ocean switches to detailed rendering only after its four vertical layers and horizontal neighbours have published. An edit at sea level now prepares this local dependency during admission when it fits the existing 512-region bound and prioritizes unpublished resident neighbours during settlement. On the first two timing runs the detailed mesh and crater floor matched on the same draw at sea (126.35 ms and 76.01 ms) and at the lake (207.54 ms and 208.15 ms). The same package before changing ocean scheduling took 296.40 ms for detailed sea contact. Times start at terrain admission. They exclude barrel placement, equipping and firing. The sea p99 engine frame intervals outside marked diagnostics were 26.39 and 21.91 ms, with worst intervals of 72.24 and 47.06 ms. The lake measured 20.71 and 18.94 ms p99 and 21.23 and 21.01 ms worst. Both shores passed the 2 cm contact checks. Physics and rendered ground agreed within 0.027 mm at the two probes. Lake water was conserved. [Sea control](../reports/checks/20261121T003001057504Z/normal_gameplay_blast_performance.json) · [First timing](../reports/checks/20261121T003405181614Z/normal_gameplay_blast_performance.json) · [Repeat timing](../reports/checks/20261121T003745706610Z/normal_gameplay_blast_performance.json)

A third timing run let the first accepted scene draw before starting the synchronous waterline probes. Detailed water, visible terrain and physics matched together at the sea on draw 6 (92.52 ms) and at the lake on draw 13 (207.96 ms). Outside diagnostic frames, sea p99 was 25.98 ms and worst was 50.03 ms. Lake p99 was 20.55 ms and worst was 20.91 ms. Bucket transfers took 29.75 to 49.30 ms, including transfers that interrupted a pending mesh. The native mesh-worker regression passed in the source project. Its base test script is excluded from the release PCK. [Third timing](../reports/checks/20261121T003935275602Z/normal_gameplay_blast_performance.json) · [Buckets](../reports/checks/20261121T003935275602Z/bucket_response.json) · [Mesh regression](../reports/checks/20261121T004231945124Z/engine.log)

| Actual game | Camera one, before and after | Camera two, before and after | Submerged |
|---|---|---|---|
| Cut | [Before](../reports/checks/20261121T002846250447Z/cut_before_angle_1.png) / [after](../reports/checks/20261121T002846250447Z/cut_after_angle_1.png) | [Before](../reports/checks/20261121T002846250447Z/cut_before_angle_2.png) / [after](../reports/checks/20261121T002846250447Z/cut_after_angle_2.png) | Inland |
| Sea | [Before](../reports/checks/20261121T003544997527Z/player_shore_before.png) / [after](../reports/checks/20261121T003544997527Z/player_shore_after.png) | [Before](../reports/checks/20261121T003544997527Z/player_shore_before_reverse.png) / [after](../reports/checks/20261121T003544997527Z/player_shore_after_reverse.png) | [Contact](../reports/checks/20261121T003544997527Z/player_shore_underwater.png) |
| Lake | [Before](../reports/checks/20261121T003544997527Z/player_lake_before.png) / [after](../reports/checks/20261121T003544997527Z/player_lake_after.png) | [Before](../reports/checks/20261121T003544997527Z/player_lake_before_reverse.png) / [after](../reports/checks/20261121T003544997527Z/player_lake_after_reverse.png) | [Contact](../reports/checks/20261121T003544997527Z/player_lake_underwater.png) |

The gameplay cube excluded water from its interior, had water within 1 cm on four sides and recovered after removal. [Object test](../reports/checks/20261121T003836314761Z/engine.log) · [Surface](../reports/checks/20261121T003836314761Z/object_contact_above.png) · [Submerged](../reports/checks/20261121T003836314761Z/object_contact_underwater.png)

The optional section-based terrain path took **188.14 ms** for the cut (worst interval 23.30 ms). The trial explicitly checked the running backend configuration. Splitting the 36 tiles produced 108 replacement sections, including 53 with identical mesh arrays. It reused zero scene nodes on this cut. All 3,750 collision probes preserved hit status, with a maximum range difference of 0.13 mm. The default remains the faster resident path. [Section trial](../reports/checks/20261121T003655693806Z/engine.log)

A second section experiment retained 42 unchanged replacements and took 190.64 ms. It was removed. Re-exporting the default produced exactly the previously measured PCK hash. On the restored package 18 of 384 sections differed from the current field. Every difference belonged to an inactive, dirty previous-revision tile. Its mesh was hidden and its collision layer was zero. All published sections matched. The two timing assertions still failed. [Rejected reuse experiment](../reports/checks/20261121T004438567538Z/engine.log) · [Restored package and live section checks](../reports/checks/20261121T005358936259Z/engine.log)

The two-frame requirement is open. The default still rebuilds mesh and collision resources at tile granularity. A candidate must retain unchanged render and physics sections through publication, bound the work on changed sections and beat the default on the complete cut. Lake contact preparation and publication also exceed the two-frame budget. Recheck both shorelines, localized structure contact, first-use frame intervals and ordinary travel before changing defaults. Windows PCK SHA-256 starts with `ed7292a4eaebd3cb`, release terrain DLL `afe60ae6fc02ba47`, release water DLL `3d01f182910d0931`. Full identities appear in the run receipts.

## Changed terrain triangles and the two-frame edit gate

Resident terrain cells retain the connectivity of ordinary quads. For the next revision the native worker remaps unchanged triangles to current vertex indices and reconstructs dirty cells and ambiguous faces. Rendering, collision and water contact generation use that reconstruction. A level water sheet reuses its two-triangle pattern when the surrounding cells certify an unobstructed sheet. Water against irregular ground still uses the clipped boundary.

The first packaged trial missed 13 to 221 basal vertices on each of 16 outer terrain tiles. Its sampled collision grid still passed. A first write to a terrain page admits an entire lattice band, extending past the brush. Invalidating that band and the cells that depend on it restored byte-identical final render arrays on all 36 tiles. The package also reproduced the previous 3,750 collision probes byte for byte.

Broad invalidation initially discarded usable connectivity across newly admitted pages. The revised cache checks all four cell representatives before reusing a quad. On the full cut, worker snapshots replayed 6,518 triangles and the authority replayed 4,708. [Profiled cut](../reports/checks/20261121T001410257172Z/engine.log)

Native checks covered two overlapping edits at an owner seam, the first write to a page, and water mesh, collision and contact agreement. The standalone baseline now compiles against headers from the comparison commit. All 16 serialized field, receipt and mesh artifacts matched across three executions. [114 field checks](../reports/checks/20261121T001009743183Z/engine.log) · [Flat-sheet and mesh worker checks](../reports/checks/20261120T234320199264Z/engine.log) · [Native parity results](../reports/checks/20261121T001615765444Z_terrain_edit_core_parity.json)

The installed Windows package ran on the RTX 4050 Laptop at 1920 × 1080 with a read-only Cedar Vale input. Resource pack SHA-256 `0efea82e47fc6ffce60f283525a5a0c729b5cc8c674527519b4538ca004b275f`. The release terrain DLL begins `6c28511912d2e641` and the release water DLL begins `62c6c38a4c018b03`. Each receipt records the full native hashes. The two barrel timing runs disabled screenshots. Barrel times start at edit admission. The cut time starts at brush input. These are engine draw intervals.

| Workload | First matching draw | Frame intervals |
|---|---|---|
| Full 64 m cut | 138.21 ms. At draw two (32.51 ms), 0 of 9 collision probes matched. The center matched on draw five at 61.20 ms. | Worst 35.99 ms |
| Sea barrel | Ocean proxy on draw 5 in both runs (76.15 and 102.58 ms). Detailed mesh measured separately on the repeat at 289.87 ms, draw 17. | Excluding marked diagnostic frames, p99 25.36 and 37.85 ms, worst 54.14 and 46.34 ms |
| Lake barrel | 245.11 and 207.46 ms, draws 15 and 13, with detailed water | Excluding marked diagnostic frames, p99 24.35 and 18.39 ms, worst 27.01 and 25.52 ms |

The full cut took 26.75 ms to change the field and 19.08 ms in final publication, including 8.52 ms for vegetation. For comparison, the preceding build completed the cut in 134.15 ms. On the first shoreline timing run the shared terrain snapshot replayed 4,808 triangles at sea and 4,508 at the lake. The lake floor and water agreed on the same draw. At sea the repeat recorded 12 more draws between the updated floor and detailed water. The rendered floor differed from physics by 0.027 mm at the two barrel probes, and all 23 sea and 26 lake immediate waterline samples found contact within 2 cm. The finite lake conserved water. Across the two timing runs, buckets took 44.73 to 76.21 ms to show a transfer, including interruptions. Mining took 145.40 and 131.42 ms from input to local draw. The submerged cube excluded water inside, had contact within 1 cm on four sides, and removal restored the boundary. The first lake solve captured 122 regions. It still waited for the local batch to reach the scene.

[Full cut and 36 mesh comparisons](../reports/checks/20261121T001026944599Z/engine.log) · [First barrel timing](../reports/checks/20261121T001115415628Z/normal_gameplay_blast_performance.json) · [Repeat timing](../reports/checks/20261121T001453697787Z/normal_gameplay_blast_performance.json) · [Cube contact](../reports/checks/20261121T001302337176Z/engine.log)

| Workload | First camera before / after | Second camera before / after | Submerged |
|---|---|---|---|
| 64 m cut | [Before](../reports/checks/20261121T001026944599Z/cut_before_angle_1.png) / [After](../reports/checks/20261121T001026944599Z/cut_after_angle_1.png) | [Before](../reports/checks/20261121T001026944599Z/cut_before_angle_2.png) / [After](../reports/checks/20261121T001026944599Z/cut_after_angle_2.png) | Inland |
| Sea barrel | [Before](../reports/checks/20261121T001207263050Z/player_shore_before.png) / [After](../reports/checks/20261121T001207263050Z/player_shore_after.png) | [Before](../reports/checks/20261121T001207263050Z/player_shore_before_reverse.png) / [After](../reports/checks/20261121T001207263050Z/player_shore_after_reverse.png) | [Contact](../reports/checks/20261121T001207263050Z/player_shore_underwater.png) |
| Lake barrel | [Before](../reports/checks/20261121T001207263050Z/player_lake_before.png) / [After](../reports/checks/20261121T001207263050Z/player_lake_after.png) | [Before](../reports/checks/20261121T001207263050Z/player_lake_before_reverse.png) / [After](../reports/checks/20261121T001207263050Z/player_lake_after_reverse.png) | [Contact](../reports/checks/20261121T001207263050Z/player_lake_underwater.png) |

Cube contact [above](../reports/checks/20261121T001302337176Z/object_contact_above.png) and [below](../reports/checks/20261121T001302337176Z/object_contact_underwater.png) the waterline.

The two-frame gate is open. Tile mesh uploads and collision shapes still publish at owner granularity, and a wet edit waits for the local water mesh batch. Reusing triangle connectivity has not qualified either handoff. Keep this performance milestone open until a resident edit can publish the changed draw and collision ranges and the adjacent water independently of the rest of that batch. The whole cut, both barrel targets, water conservation and submerged contact must pass at the deadline.

## Resident terrain geometry and shoreline contact

The packaged local edit reuses an accepted terrain snapshot across terrain, collision and water contact extraction. Ordinary single-shape owners can keep their registered physics and render nodes through publication. The 64 m cut reused all 36 nodes. The first matching shoreline draw now checks the visible terrain triangles against the physics floor. Publication latency remains a release blocker.

Package SHA-256 `a5884655a9330f4d8ae0aee814aa1b87c7b11e0ad56455e4912169eca2f607d5`, isolated 1080p RTX 4050 Laptop, Cedar Vale fixture. Times below start at terrain edit admission for barrels and brush input for the cut. Frame intervals are engine observations. The barrel timing runs disabled capture.

| Workload | Previous package | First matching draw | Worst frame interval |
|---|---|---|---|
| Full 64 m cut | 193.51 ms | 134.15 ms full publication. At draw two, 0 of 9 probes matched. Center matched on draw five at 46.48 ms. | 31.63 ms, previously 24.39 ms |
| Sea barrel | 91.17 ms | 108.09 and 127.29 ms, draws 7 and 8 | 78.99 and 52.46 ms |
| Lake barrel | 222.00 ms | 274.49 and 223.75 ms, draws 17 and 14 | 77.70 and 80.04 ms |

Both barrels lowered the floor and exposed matching water on the same draw. Visible terrain and physics differed by 0.027 mm at the crater probes. All 23 sea and 26 lake waterline samples found water within 2 cm, and the lake conserved its quantity. The submerged cube excluded water inside and had surface contact within 1 cm on all four sides. The cut's 3,750 end-state collision samples matched the earlier validated result byte for byte. In the repeated run, bucket feedback measured at the visible water change took 41.6 to 50.4 ms, and mining took 130.5 ms from action to local draw. None of these results qualifies stable 60 FPS.

| Workload | First camera before / after | Second camera before / after | Submerged |
|---|---|---|---|
| 64 m cut | [Before](../reports/checks/20261120T232311164057Z/cut_before_angle_1.png) / [After](../reports/checks/20261120T232311164057Z/cut_after_angle_1.png) | [Before](../reports/checks/20261120T232311164057Z/cut_before_angle_2.png) / [After](../reports/checks/20261120T232311164057Z/cut_after_angle_2.png) | Inland |
| Sea barrel | [Before](../reports/checks/20261120T232513426507Z/player_shore_before.png) / [After](../reports/checks/20261120T232513426507Z/player_shore_after.png) | [Before](../reports/checks/20261120T232513426507Z/player_shore_before_reverse.png) / [After](../reports/checks/20261120T232513426507Z/player_shore_after_reverse.png) | [Contact](../reports/checks/20261120T232513426507Z/player_shore_underwater.png) |
| Lake barrel | [Before](../reports/checks/20261120T232513426507Z/player_lake_before.png) / [After](../reports/checks/20261120T232513426507Z/player_lake_after.png) | [Before](../reports/checks/20261120T232513426507Z/player_lake_before_reverse.png) / [After](../reports/checks/20261120T232513426507Z/player_lake_after_reverse.png) | [Contact](../reports/checks/20261120T232513426507Z/player_lake_underwater.png) |

[Cube above](../reports/checks/20261120T232626473480Z/object_contact_above.png) and [submerged](../reports/checks/20261120T232626473480Z/object_contact_underwater.png). [First barrel timing](../reports/checks/20261120T232417386198Z/normal_gameplay_blast_performance.json) and [repeat timing](../reports/checks/20261120T232741542485Z/normal_gameplay_blast_performance.json). [Native field and seam checks](../reports/checks/20261120T231825759712Z/engine.log) and [Packaged terrain recovery](../reports/checks/20261120T232844676291Z/engine.log).

The cut spent 20.65 ms changing the field and 17.13 ms in combined publication. Shoreline water used 48 shared contact patches per barrel, but the local water surface still waits for replacement meshes. Park further tuning of owner reuse. Resume at the changed-cell geometry boundary with independently replaceable surface and collider pieces and an indexed regional water capacity and connectivity record. Closure requires full-footprint agreement on draw two, both barrel contacts and frame intervals inside budget in the packaged route.

## Joint shoreline publication in the packaged game

The sea and lake barrel craters first exposed matching collision and water
on the same draw. All three workloads missed the two-frame deadline.
The terrain and water still prepare separate replacements. The scene now
checks the wet terrain owners, their changed seams and the local water
replacements before switching them in one main-thread call. Unrelated terrain
can publish independently. Water contact sampling can use an immutable local
copy of the accepted terrain field when the affected requests fit one snapshot.

The package SHA-256 was
`0b548c6a0b089eeadabb111339f348960d1ea0c6dcb8db44224c5d8002a5b7ab`.
The isolated executable used Cedar Vale, the RTX 4050 Laptop GPU and 1080p.
The barrel timing run disabled captures. Frame intervals below are engine
measurements. The cut run captured the two viewpoints outside the edit interval.

| Workload | Result | Frame intervals |
|---|---|---|
| Full 64 m cut | At draw two (30.37 ms), 0 of 9 changed collision probes matched. Center first drew at 54.34 ms on draw 5. The full revision drew at 193.51 ms. | Worst 24.39 ms |
| Sea barrel | First matching floor and water on draw 6, 91.17 ms after edit admission. The sea probe used the 40 m ocean surface. | p99 31.33 ms, worst 51.62 ms |
| Lake barrel | First matching floor and finite water mesh on draw 14, 222.00 ms after edit admission. | p99 56.96 ms, worst 72.96 ms |

The previous package first exposed the collider on draw two at both shores.
Joining the publications removed a visible disagreement and delayed the collider.
The first matching result arrived 37.24 ms earlier at sea and 84.46 ms earlier
at the lake in this comparison. Wider settling was still pending. The cut rebuilt
36 terrain owners and spent 21.41 ms in the field edit alone. Nine collision
probes across the cut compare the second draw with the finished surface.
[Cut log](../reports/checks/20261120T225218559041Z/engine.log) ·
[Shore timing](../reports/checks/20261120T225306413648Z/normal_gameplay_blast_performance.json).

All 81 crater probes per shore had coverage at first local publication. All
23 sea and 26 lake bank probes met the 2 cm tolerance. In the separate object
test, all four walls had water within 1 cm, the interior stayed dry, and removal
restored the water boundary. Mining still missed the timing gate.
[Shore contact](../reports/checks/20261120T225306413648Z/engine.log) ·
[Object contact](../reports/checks/20261120T225356964556Z/engine.log).

| View | First camera, before and after | Second camera, before and after |
|---|---|---|
| 64 m cut | [Before](../reports/checks/20261120T225218559041Z/cut_before_angle_1.png) · [after](../reports/checks/20261120T225218559041Z/cut_after_angle_1.png) | [Before](../reports/checks/20261120T225218559041Z/cut_before_angle_2.png) · [after](../reports/checks/20261120T225218559041Z/cut_after_angle_2.png) |
| Sea barrel | [Before](../reports/checks/20261120T225443370384Z/player_shore_before.png) · [after](../reports/checks/20261120T225443370384Z/player_shore_after.png) | [Before](../reports/checks/20261120T225443370384Z/player_shore_before_reverse.png) · [after](../reports/checks/20261120T225443370384Z/player_shore_after_reverse.png) |
| Lake barrel | [Before](../reports/checks/20261120T225443370384Z/player_lake_before.png) · [after](../reports/checks/20261120T225443370384Z/player_lake_after.png) | [Before](../reports/checks/20261120T225443370384Z/player_lake_before_reverse.png) · [after](../reports/checks/20261120T225443370384Z/player_lake_after_reverse.png) |

The before and after pairs show the crater extending each shoreline from both
views. The sea uses its surrounding ocean presentation at the sampled point.
[Sea underwater](../reports/checks/20261120T225443370384Z/player_shore_underwater.png) and
[lake underwater](../reports/checks/20261120T225443370384Z/player_lake_underwater.png).

Keep milestone 5 open. A resident representation that can replace the changed
terrain triangles, their collision and adjacent water contacts within 33.33 ms
is still required. A faster worker queue or holding back an already prepared
collider cannot establish that result. Reuse these unchanged gameplay gates
when evaluating the next representation.

## Resident edit transaction results

The two-frame terrain, collision and water publication gate is open.
A large subtractive box or sphere stages changed pages privately, then installs
the page buffers under the authority lock after resident admission succeeds.
Up to three independent resident snapshots can reconstruct groups of ordinary
fine terrain owners at that revision. Missing pages or a ray leaving the
captured halo send the owner back through the normal builder. The two-angle
test uses the same edit, geometry and physics entry points as the player.

For each aligned 4 m water region the native terrain bridge now returns its
exact triangle boundary, 729 half-metre density samples and 64 construction
cells in one revision-stamped packet. Local invalidation looks up region keys
by coordinate when cheaper than walking the sparse store. Water still solves
quantities and subsequently publishes its render, picking and immersion data.
The private terrain transaction does not make these later steps atomic with
the presentation of terrain collision.

The native comparison against `c6853dd2` matched 16 serialized artifacts.
The 64 m cut changed 219,216 samples. Its replay changed zero, and an
overlapping sphere changed 9,693. The test also rejected an admission after
one new slot had been reserved and injected allocation failures. The field
survived both. A separate check compared every triangle byte, density value
and construction occupancy bit with the old probe protocol, including on the
world boundary. [Native evidence](../reports/checks/20261120T221917366844Z_terrain_edit_core_parity.json).

The isolated packaged game used the read-only Cedar Vale save, 1920 × 1080
and the RTX 4050 Laptop GPU. Package SHA-256 was
`029aa8b6a793d91bb23c3e12ccddf5f58c4ae75ef46d569935adbe7be4ea6732`.
The executable harness also verified the external native-library hashes.

| Workload | Collider and visible result | Frame intervals |
|---|---|---|
| Full 64 m cut | Center on draw 4 at 50.08 ms. Zero of nine changed probes across the footprint matched on draw two. The full terrain revision was drawn at 189.92 ms. | Worst interval during the cut was 25.27 ms. |
| Sea barrel | Lowered floor on draw 2. First matching water on draw 8 at 128.41 ms after edit admission. | p99 26.26 ms, worst 54.12 ms. |
| Lake barrel | Lowered floor on draw 2. First matching water on draw 18 at 306.46 ms after edit admission. | p99 57.07 ms, worst 88.69 ms. |

The shoreline timing run disabled screenshots. Outside tagged diagnostics its
p99 intervals were 26.02 ms at sea and 22.69 ms at the lake. Elapsed time
from the initiating player action through barrel detonation to matching water
was 1,210.15 ms at sea and 687.88 ms at the lake. These are engine intervals.
[Full cut log](../reports/checks/20261120T223304480721Z/engine.log) ·
[Barrel timing and per-frame timeline](../reports/checks/20261120T223351324938Z/timing.archive.json).

Against the preceding package, the field fell from 29.38 ms to 21.62 ms and
the full cut draw from 222.54 ms to 189.92 ms in these runs. The 36 replaced
terrain owners had the same final mesh digest and the 3,750 collision samples
matched byte for byte. The summed mesh worker times rose from 113.08 ms to
136.01 ms with concurrency. This run shows a wall-time gain and does not
establish reduced total CPU work. [Collision samples](../reports/checks/20261120T223304480721Z/brush_contacts.json).

At first water publication all 81 crater probes per shore found water, and
23 sea and 26 lake bank probes found contact within 2 cm. The measured sea
point used the 40 m ocean presentation. The finite lake hit was at 44.011 m.
The separate construction test excluded water inside the object, found contact
within 1 cm on all four walls and restored the boundary on removal.
[Barrel contact log](../reports/checks/20261120T223351324938Z/engine.log) ·
[Object contact log](../reports/checks/20261120T223445390292Z/engine.log).

| Scene | First camera | Reverse camera | Submerged |
|---|---|---|---|
| 64 m cut | [Before](../reports/checks/20261120T223531760792Z/cut_before_angle_1.png) · [after](../reports/checks/20261120T223531760792Z/cut_after_angle_1.png) | [Before](../reports/checks/20261120T223531760792Z/cut_before_angle_2.png) · [after](../reports/checks/20261120T223531760792Z/cut_after_angle_2.png) | Inland cut |
| Sea barrel | [Before](../reports/checks/20261120T223615668518Z/player_shore_before.png) · [after](../reports/checks/20261120T223615668518Z/player_shore_after.png) | [Before](../reports/checks/20261120T223615668518Z/player_shore_before_reverse.png) · [after](../reports/checks/20261120T223615668518Z/player_shore_after_reverse.png) | [After](../reports/checks/20261120T223615668518Z/player_shore_underwater.png) |
| Lake barrel | [Before](../reports/checks/20261120T223615668518Z/player_lake_before.png) · [after](../reports/checks/20261120T223615668518Z/player_lake_after.png) | [Before](../reports/checks/20261120T223615668518Z/player_lake_before_reverse.png) · [after](../reports/checks/20261120T223615668518Z/player_lake_after_reverse.png) | [After](../reports/checks/20261120T223615668518Z/player_lake_underwater.png) |

The 64 m edit still reconstructs and installs replacement physics and render
owners. The lake worker captured 122 regions, changed quantities in 51 and
spent 28.33 ms in the local solver. Collider and water publication remained
16 draws apart. Wider settling was still pending when the local water
appeared. This limits the value of further changes to queue priorities.
The next architectural requirement remains a resident edit representation
shared by rendering and physics, with local water connectivity and capacity
that can be updated at the same revision. Keep the full-footprint and
shoreline checks as the acceptance criteria.

An earlier qualification run on package `6c7e27468445` recorded a 1,323.7 ms
first draw for the small brush. The run stopped exercising the large brush
after that timing failure. The harness now attempts the 64 m edit when the
terrain is ready even if an earlier timing check failed. The stall remains
unexplained. [Retained outlier](../reports/checks/20261120T222025528698Z/engine.log).

Earlier image pairs listed below may be cold. Their original run folders
contain `captures.archive.json` with the hashes and restore information.

## Concurrent resident cut and shoreline publication

**The two-frame gate remains open.** The terrain worker captures the resident
cut footprint and a 32 m halo before the edit. An independent worker rebuilds
the local geometry and collision while the authority processes the field edit.
The foreground copy reads resident pages only, with limits of 256 authored
pages and 8,192 construction cells. An unavailable copy uses the previous
serial path. A lighting ray leaving the captured halo rejects the local
replacement. The existing terrain stays visible through rejection. An accepted
replacement still needs the authoritative revision and the seam check.

The retained Windows package has SHA-256
`6cc48b5bae6e8fb81f90fa288d8770b28631eca8c9159bea2debdd215fb0e881`.
Both tests used the isolated rendered executable and the read-only Cedar
Vale input at 1920 x 1080 on the RTX 4050 Laptop GPU.

| Workload | First matching draw | Other measurements |
|---|---|---|
| 64 m cut | 5 draws, 56.63 ms from input | Local install 50.77 ms, full revision drawn at 222.54 ms, worst frame 23.62 ms |
| Sea barrel | 11 draws, 184.15 ms from terrain admission | Collider on draw 3, eight further draws to matching water |
| Lake barrel | 17 draws, 284.94 ms from terrain admission | Collider on draw 2, fifteen further draws to matching water |

On draw two, zero of nine probes at 24 m spacing matched the final 64 m cut.
On the first local draw, all nine central probes at 1 m spacing matched. The
3,750 final collision samples had the same digest as the preceding package.
The full field transaction took 29.38 ms. The bounded snapshot and dispatch
allowed the local surface and its collider to overlap that transaction.
The native field parity test matched all 14 artifacts, and the snapshot
regression compared the entire cut packet after the live field advanced.
[Cut log](../reports/checks/20261120T213513986170Z/engine.log),
[snapshot regression](../reports/checks/20261120T212455531398Z/engine.log).

A separate camera run retained both sides of the complete rectangular
excavation. The before and after views use the same transforms. They show
the finished footprint and do not measure its publication time.
[First view before](../reports/checks/20261120T214132777843Z/cut_before_angle_1.png),
[after](../reports/checks/20261120T214132777843Z/cut_after_angle_1.png),
[reverse before](../reports/checks/20261120T214132777843Z/cut_before_angle_2.png),
[after](../reports/checks/20261120T214132777843Z/cut_after_angle_2.png).

All 81 crater probes per shore found water at first publication. All 23 sea
and 26 lake bank probes found contact within 2 cm. Both fixed before/after
views and both submerged views were reviewed. The sea surface at the probe
came from the ocean presentation at 40 m. The lake mesh and pick agreed at
44.011 m. Outside tagged diagnostics, p99 frame intervals were 51.98 ms at
sea and 20.06 ms inland in the capture run. These are engine draw intervals.
[Sea and lake timings](../reports/checks/20261120T213617488418Z/normal_gameplay_blast_performance.json),
[sea first angle](../reports/checks/20261120T213617488418Z/player_shore_after.png),
[sea reverse](../reports/checks/20261120T213617488418Z/player_shore_after_reverse.png),
[lake first angle](../reports/checks/20261120T213617488418Z/player_lake_after.png),
[lake reverse](../reports/checks/20261120T213617488418Z/player_lake_after_reverse.png).

A separate run disabled screenshot readback and the owner audit. Sea drew
the changed floor in two draws and matching water in eight (131.45 ms).
Lake drew the changed floor in three draws and matching water in sixteen
(261.76 ms). Raw blast-window p99 / maximum intervals were 33.20 / 55.02 ms
at sea and 71.55 / 83.51 ms inland. Excluding tagged test diagnostics, p99
was 28.20 and 26.29 ms respectively. Finite lake quantity was conserved
exactly. The mining timing check also failed.
[Timing repeat](../reports/checks/20261120T213752984011Z/normal_gameplay_blast_performance.json).

The separate construction fixture placed a full cube through the lake surface
at 48.251 m. All four probes 1 cm outside the walls hit the free surface, the
cube interior was dry, and removing the cube restored the water boundary.
[Above water](../reports/checks/20261120T213903031033Z/object_contact_above.png),
[submerged](../reports/checks/20261120T213903031033Z/object_contact_underwater.png).

Cedar Vale experiment `20261120T212835030237Z` tested earlier water sampling,
worker completion callbacks and the existing publication budget. Both barrel
colliders arrived on draw two. Matching water appeared on draw 10 at sea
(170.08 ms) and draw 16 inland (278.71 ms). The water solve itself took 2.02
and 16.18 ms respectively. All 23 sea and 26 inland first-publication bank
probes passed. The four bucket operations took 35-57 ms. The water scheduling
experiment was removed after it failed to improve shoreline latency.

A subsequent implementation must give a resident edit its own authoritative
terrain, collider and water publication. The cut still needs the full field
receipt. Shoreline immersion, picking and rendered geometry still publish as
a connected group. Preserve the existing conservation and contact tests and
measure the first draw and complete footprint independently.

## Resident edit publication in packaged Cedar Vale

Windows packaged game at 1920×1080 on the RTX 4050 Laptop GPU. Pack SHA-256
`3855859b64f1c4e8a324509cf7a3871791eb9786a7713a0e66d12eeaaf71bf3b`.
Isolated game process, both runs loaded the same read-only Cedar Vale save.

| Workload | Previous first target draw | Current first target draw | Current frame time |
|---|---|---|---|
| 4 m brush | 1 frame, 23.25 ms | 1 frame, 17.84 ms | 22.83 ms worst |
| 64 m cut | 15 frames, 241.32 ms | 7 frames, 93.52 ms | 25.25 ms worst |
| Sea barrel | 10 frames, 193.45 ms | 9 frames, 143.47 ms | 56.53 ms p99 |
| Lake barrel | 19 frames, 315.47 ms | 15 frames, 244.28 ms | 55.33 ms p99 |

Brush measurements start at input. Barrel measurements start at terrain
admission and require both a lowered physics floor and visible water matching
the surface query. Timing excludes the firing animation and time to detonation.
These are engine draws. The two-frame and fixed-refresh presentation gates remain open.

**Terrain.** Packaged run `20261120T210154150792Z` first showed the bounded
portion of the 64 m excavation while the wider surface was still building.
The resident mesh uses the ordinary density reconstruction, keeps the outer
rim attached to the original field, and supplies its own matching collider.
The game prepares the resources while the canonical edit executes and applies
them after confirmation. All nine floor probes matched at first draw and after
handoff. All 3,750 final rays and the final render-geometry digest matched the
previous build. Full publication took 243.15 ms. The native contact preparation
took 26.93 ms and canonical field mutation took 26.21 ms. Those operations still
run serially on the terrain worker. The native parity run
`20261120T205754663312Z_terrain_edit_core_parity.json` matched all 14 binary
outputs against the previous core, including the allocation-failure checks.

**Water.** Packaged run `20261120T210235529648Z` checked the normal gameplay
barrels. Water can prepare against the accepted density revision before the
terrain mesh is ready. Publication waits for matching terrain geometry in the
affected visible owners. The sea floor changed from 39.92 m to 36.80 m at a
40.00 m surface. The lake floor changed from 44.19 m to 41.00 m at a 44.01 m
surface. All 81 crater probes per shore and all 23 sea and 26 lake waterline
probes passed at first publication. Lake quantity was conserved exactly.
Both fixed camera angles show the filled crater at both shores. Submerged
captures and the per-frame JSON are in the same run directory. Outside tagged
harness diagnostics, blast-window p99 was 56.53 ms at sea and 25.43 ms at
the lake. The mining timing gate also failed.

A second packaged run (`20261120T210546966718Z`) tracked the lowered collider
before checking water each draw. The sea collider arrived in 2 frames
(32.57 ms), and matching water followed 7 frames later. The lake collider
also arrived in 2 frames (31.72 ms), with water 14 frames later. Thus the
barrel terrain already meets the local deadline on that run, while water
publication still leaves a visible interval to close. The 64 m visual repeat
(`20261120T210340533041Z`) captured the first bounded opening under the
active brush in `authoring_cut_first_draw.png`. Nine local collision rays
still matched final geometry. Screenshot readback was excluded from the
performance run in the table.

**Open dependency.** The bounded cut still waits for the full native field
transaction to acknowledge the edit. The first shoreline draw still waits for
the connected group of prepared water surfaces. A replacement needs a local
authority transaction with independently publishable water volume, terrain
geometry and collision at the same revision. Preserve conservation, rollback,
rim checks, both camera pairs and the cold edit timings when qualifying it.

## Packaged edit at the target (2026-11-20)

Cedar Vale, isolated 1080p Windows game, RTX 4050 Laptop, pack SHA-256
`915301ac991df83acb03d1b0aba96347ddce8a7935622da014f9d46981ef22a8`.
Terrain installs eligible fine tiles and their colliders as soon as changed
edges agree. The water worker makes completed indexed surfaces available
during a group build. The observer checks the edit location at draw time.

| Workload | First matching draw | Frame interval in edit window |
|---|---|---|
| 4 m brush | 1 frame, 23.25 ms from input | worst 27.94 ms |
| 64 m cut | 15 frames, 241.32 ms from input | worst 26.71 ms |
| Sea barrel | 10 frames, 193.45 ms from terrain admission | p99 121.91 ms |
| Lake barrel | 19 frames, 315.47 ms from terrain admission | p99 57.22 ms |

Terrain run `20261120T201439489420Z` published five tiles before the full
64 m batch. The center remained coupled to its neighbours. Field mutation took
32.91 ms, and 36 meshes took 127.58 ms. The target collider matched the final
floor at its first changed draw. All 3,750 final ray results matched the prior run.
The previous packaged cut took 244.27 ms. This single comparison establishes
no material gain at the target.

Blast run `20261120T201617032826Z` passed all 81 crater samples per shore
and all 23 sea and 26 lake contact probes at first publication. The committed
lake retained its water quantity. Matched camera pairs show the crater holding
water at each shore. Neither shoreline met the two-frame deadline. Lake mining
also missed, and the first lake water publication missed 250 ms. The player
save hash was unchanged. Open work is to obtain render geometry, collision and
water for the edited contact patch directly from the resident revision within
two frames, including when that patch cuts a tile edge. Measure field mutation
separately because it already consumes nearly the full 33.33 ms allowance.
Retain the same probes and cameras when qualifying a replacement.

## Two-frame local edit qualification (2026-11-20)

Source game, Cedar Vale, isolated Windows rendering, 1920×1080, RTX 4050
Laptop. Terrain can install prepared render meshes and colliders together
while the worker finishes vegetation support. Water can sample the matching
committed density before those colliders are ready. It holds prepared
occupancy until the geometry handoff.

In `20261120T193422315040Z` the 4 m brush reached its first engine draw in
17.57 ms (two frames). The 64 m cut took 192.53 ms (13 frames), with a worst
edit interval of 23.24 ms. All 3,750 post-edit physics ray results matched
`20261120T191239652271Z` byte for byte. Field mutation took 28.75 ms and
36 terrain meshes took 110.28 ms to build. The current geometry handoff still
waits for all affected tiles.

In `20261120T193306939954Z`, terrain publication to first water draw took
120.09 ms at sea and 272.59 ms at the lake. The blast-window frame p99s
were 51.00 and 53.74 ms respectively. The local mining draw took 149.64 ms.
Crater coverage, terrain contact and lake quantity checks passed. See the
[shoreline issue](../issues/explosive-combat/water-plan.md). The source-game
runs exercise the normal input and simulation paths. Packaging, two-frame
large edits and stable 60 FPS remain open.

## Dedicated checkpoint opened by gameplay (2026-11-20)

In Windows packaged run `20261120T191826368964Z` (pack `0c0af7490060`),
a fresh game process opened the dedicated host's saved cross-boundary cut and
deposition. Its terrain density query returned saved revision 2. Inventory,
finite water (36,032,293,119 ml) and the surface cell matched the independent
local edit. All three density and depth probes and the surface height and
normal agreed within 0.0001. The earlier check reported a session mesh
publication counter, which starts at zero on load.

The host's deposition took 386.1 ms, including 300.7 ms in the water solve
and 80.5 ms sampling eight occupancy patches. The displacement search visited
169,671 cells. This inline inland checkpoint verifies state across processes.
Interactive latency, per-region revisions and paged worlds remain open.

## Terrain edit latency decision (2026-11-20)

In isolated packaged Cedar Vale run `20261120T191239652271Z`, input to the
first engine post-draw after the matching edit commit took 28.479 ms for the
4 m brush and 244.267 ms for the 64 m cut. The large edit committed at
230.692 ms. All 36 replacement meshes changed and were inside the frustum.
Worker mesh builds took 123.189 ms, including 72.818 ms shading. The main
thread staged tiles while the worker built later ones. The median completed
tile waited 8.144 ms for collection and another 2.697 ms for staging.
The rendering digest matched the prior run. Physical presentation was unmeasured.

Keep shoreline tuning parked. Revisit the large edit with an architectural
experiment that reduces work required for the first correct local surface.
Compare action to draw, geometry, contact and frame intervals on the same cut.
The measurements above establish a baseline and do not close the latency gate.

## Active client baseline — trader traversal

Two more packaged runs compared VSync on and off on the same 1080p trader
walk with the engine cap at 60 and the display reporting 60 Hz. In
`20261120T180006866090Z` frame interval p99 was 28.40 ms on and 26.56 ms off.
In `20261120T180215880364Z` the reverse order gave 32.19 ms off and 26.97 ms
on. The second lap was faster in each run. Neither mode consistently improved
pacing. Viewport GPU p99 ranged from 8.35 to 9.91 ms. These are engine
intervals. The external presentation probe returned no samples. The 60 FPS
gate remains open and game defaults are unchanged.

In isolated packaged run `20261120T175635542570Z`, the player walked two
30-second out-and-back laps through Cedar Vale's trader district at 1080p
with the 60 FPS cap. Both laps crossed the shop residency boundary and
restored the animated, clothed shopkeeper. Frame interval p99 was 28.50 and
26.81 ms (1,717 and 1,764 frames); maxima were 45.57 and 46.42 ms.
The eight slowest sampled intervals per lap reported viewport GPU work of
5.96–8.49 ms across both laps. At the worst intervals, CPU-side pre-draw to
post-draw elapsed time was 23.90 and 21.58 ms. This includes waits; further
render-thread and presentation attribution is needed. The harness's pass
certifies traversal and residency behaviour. Fixed-refresh qualification is open.

The current [shoreline decision and measurements](../issues/explosive-combat/water-plan.md)
track the dependency set between a committed edit and its first visible water
surface. The owner audit found 34 changed render meshes outside the terrain
edit at first lake publication and 18 identical replacements outside it.
Pack `53d50e165613` eliminated 18 identical lake mesh replacements and still
took 288 and 302 ms to draw the changed lake. The Windows
gameplay route remains the acceptance test for that handoff.

The first closed-basin commit now levels an enclosed cut across a region
boundary even with unsampled air overhead. The 76-check scope regression
includes save/reload and open-bank controls. In the actual Cedar Vale cut,
closure became known during wider settlement, after the 302 ms first draw.
The capacity-index milestone remains open.

Shoreline latency work is parked until the regional basin design is taken up.
Dedicated/local edit and save/reload parity passed on this release DLL in
`20261120T175417618007Z`. World exploration frame pacing is the active route.

A direct interior-face extraction experiment preserved the pinned lake geometry
but took 300 and 304 ms on the packaged route. It was reverted. The retained
build is byte-matched to `20261120T172636344616Z` including external DLLs.

## November 20 dedicated loadout and bucket targeting

In packaged Windows run `20261120T181718751314Z` (pack `050186757f46`),
the gameplay HUD moved a full 1,000,000 ml bucket from belt slot 8 to
backpack slot 31. The dedicated operator's move matched all 32 slots.
An outdated inventory digest, an excessive count and a conflicting retry
were rejected. The saved move could be replayed after restart with the same
acknowledgement, inventory digest and lake sample. This covers one trusted
operator's carried inventory. Multi-peer ownership and replication remain open.

Windows pack `3f6598610b0a`, run `20261120T163411140862Z`, loaded a
finite inland lake in the gameplay scene and transferred 1,000,000 ml from
the lake into the bucket in slot 8. The standalone authority loaded the
resulting terrain, water and loadout checkpoint, saved, terminated and
reopened it. The lake retained 36,031,293,119 ml and the bucket held
1,000,000 ml. On the separate deposited-terrain case both processes found
the surface at y=36.46157 m and agreed on cell (512,72,448) and normal.
An overlong or zero-length ray was rejected. A well-formed dry ray missed.
No desktop input or player-owned save was used.

The same pack's isolated Cedar Vale run `20261120T163618216552Z`
passed both shoreline contact checks and repeated bucket collection and
placement. Terrain publication to water draw took 140 ms at sea, 289 ms
at the lake and 141 ms during mining. The lake missed the 250 ms gate.

The operator now executes scoop and pour through gameplay's native bucket
transfer. In packaged run `20261120T164724440728Z` a cold placement needed
11 pending replies and transferred 1,000,000 ml exactly once. A resident
pour hit cell (512,72,448) at y=36.466 m in both gameplay and the host.
Both transfers replayed after a later brush and a restart. A changed loadout
digest or conflicting request was rejected. Receipts are checkpointed with
inventory and water. The slot belongs to a single trusted local operator.
Remote identity, multi-peer arbitration, tick scheduling and replication
remain open.

The Windows authority now builds only picking geometry for unrendered water
queries. In run `20261120T165541477283Z`, 128 off-centre rays through two
sloping fixtures matched the published positions, normals and owner cells
across region and cell-layer boundaries. The reference operator performed
32 alternating scoop/pour pairs in each installed run. Medians were
4.63/4.74 ms in `20261120T164930551130Z` and 3.99/3.99 ms in
`20261120T170001430050Z` with release DLL `c35d972efdd2`. The latter
maxima were 4.66/4.48 ms, including pipe transit. First-use transfers,
retries, terrain revision and post-restart water/inventory comparisons are
in the reports. This is a resident, single-operator workload.

The isolated packaged gameplay run `20261120T170148951946Z` retained both
shoreline angles, underwater views and lake mining. First water draw after
terrain publication took 148 ms at sea, 335 ms at the lake and 164 ms for
mining. Bucket interruption and shoreline contact passed. The 250 ms lake
publication check failed. Blast-window frame p99 was about 54 ms at either
shore; the rendered qualification gate remains open.

## November 20 local water mesh dispatch

The installed Windows pack `3ba3ff687835` dispatched mesh preparation on the
commit frame for the Cedar Vale sea blast, lake blast and mining action.
The previous no-capture run `20261120T160600951466Z` measured 162, 336
and 187 ms from terrain publication to first water draw. The matched
run `20261120T161833866646Z` measured 143, 287 and 158 ms. First shot
to blast terrain admission took 1,074 ms at sea and 376 ms inland; admission
to visible terrain took 25 and 26 ms. The firearm case includes successive
shots before the barrel detonates. The 60 Hz and two-frame gates remain open.

Run `20261120T161930815264Z` repeated both camera angles, immersion,
bucket interruption and shoreline probes. The lake missed the 250 ms local
publication check at 283 ms. The first package attempt failed to compile
the lake script during gameplay loading. The corrected pack passed both
the world-script compilation check and gameplay loading. The exporter now
checks preload errors before publishing. See the [plan](PROJECT_PLAN.md)
for the connected-bank size comparison and its remaining level discrepancy.

## November 20 wet terrain deposition

The local game scene failed when adding a two-metre solid sphere inside a
water-filled excavation spanning a region boundary. Separate receiver
searches for displaced cells exhausted four million cell visits in source
run `20261120T154254413664Z`. Connected donors now share a search. The
47-check equilibrium scope run `20261120T155226906743Z` includes a sealed
donor that must keep its own water. Source run `20261120T154518556772Z`
matched the additive brush between gameplay and a dedicated process through
restart. This addresses wet deposition. The Cedar Vale barrel latency and
presentation gates remain open.

Installed pack `be9b96fd2076` passed the dedicated comparison
(`20261120T160059285624Z`). Both edited probes were solid and dry, with
36,032,293,119 ml retained. The host used one receiver search, 169,671 cell
visits and 342.3 ms total. In the isolated Cedar Vale gameplay run
`20261120T160157595319Z` the sea and lake barrel craters both contained
water in the two-angle captures. Terrain-to-water publication took 136.3 ms
at sea and 312.6 ms at the lake. Action-to-draw took 1187.2 ms and 655.6 ms
respectively. Frame p99 in those windows was 47.3 ms and 57.7 ms. Mining
took 178.9 ms from terrain to water. The lake exceeded the 250 ms regression
check. The ocean equilibrium unit check passed from source
(`20261120T160307273542Z`); its external script could not load its test-only
base class in pack mode (`20261120T160140390790Z`).

## November 20 first local commit for enclosed basins

Lake authoring and equilibrium now test the same shared face for a wet
opening. An enclosed connected component inside a local terrain snapshot
publishes the level implied by its available capacity and conserved quantity.
The regression with nine cells spanning two regions and 90,000 ml failed
before the change and passed on the first commit afterwards (scope runs
`20261120T145627252953Z` and `20261120T145737965449Z`, 39 checks on the
latter). This certificate applies only when the discovered neighbourhood is
sampled. Large lakes still need persistent regional capacity and connectivity
so their edited shores can use a basin level without scanning distant water.

Cedar Vale packaged run `20261120T145825355695Z` used release water DLL
`744eea78e341a2656442d2381dc09f46a4d5ca6f975b4fb83bf1ecbbee93c139`.
Both shores passed initial and settled 2 cm contact checks. Each blast was
captured from two angles and underneath. Terrain-to-water publication took
163 ms at sea, 469 ms at the lake and 242 ms for mining. The lake exceeded
the 250 ms regression threshold. The two-frame and 60 Hz gates remain open.
See the [gameplay issue](../issues/explosive-combat/water-plan.md).

## November 20 shoreline mesh worker and publication

The native mesh builder rejects out-of-cell subdivision candidates before
quantization. It bounds the representative-point search by the possible
x range and reuses each projected edge candidate across the cell's faces.
Large jobs use up to four Godot pool lanes with 12 MiB of scratch charged
per lane inside the existing 128 MiB reservation. On the pinned crater the
median of four builds fell from 113.8 ms to 86.1 ms. Four lanes alone still
left a second job between the first lake commit and draw.

Urgent jobs can now take up to 128 owners if the halo and output fit.
Only newly encountered regions are copied into the immutable snapshot.
Background jobs retain their 64-owner cap. The 70-owner serial/parallel
comparison, cancellation and release checks passed (`20261120T143908241770Z`).
Surface continuity passed (`20261120T143908238653Z`), all 66 live ray
samples matched (`20261120T143908259612Z`), and the rendered-array digest
matched on four replays (`20261120T143908307836Z`).

Installed capture-free run `20261120T143633262102Z` shows one worker job
between the local lake commit and publication. Terrain-to-water latency
was 158 ms at sea, 340 ms at the lake and 185 ms for mining. Action to draw
took 1276, 759 and 221 ms. Frame interval p99 was 26.3, 23.1 and 18.7 ms.
In the visual run the four bucket transfers took 47–84 ms. Lake edits
still miss the 250 ms regression and the two-frame target. The worker
was active from the 517 ms sample until completion observed at 678 ms.
The prior valid surface remained visible until replacement. Retain the
two-angle contact checks and the [water issue](../issues/explosive-combat/water-plan.md)
when changing how the local boundary is reconstructed.

## November 20 mesh dependencies after local edits

Windows debug/release water libraries now invalidate mesh owners using the
union of the actual changed-cell halos. The sparse diagonal case queues seven
owners and the existing boundary continuity suite passes. The installed
authority reproduced the prior complete edited archive byte for byte in
`20261120T142331700710Z`.

Cedar Vale capture `20261120T142005564440Z` reduced the lake blast's initial
urgent owners from 140 to 132. All 66 live surface probes replayed with zero
error (`20261120T142347391877Z`). The 43-owner rebuilt geometry retained
its previous digest (`20261120T142347386838Z`). Captures, coverage and
bucket interruption results are in the [water plan](../issues/explosive-combat/water-plan.md).

Capture-free run `20261120T142220024763Z` measured terrain-to-water times
of 154 ms at sea, 385 ms at the lake and 203 ms for mining. Corresponding
action-to-draw times were 1283, 789 and 240 ms. Frame intervals at p99
were 35.9, 25.6 and 24.7 ms. The lake timeline saw committed quantities
at 526 ms and two successive mesh workers active by 546 and 673 ms, with
the surface ready to publish by 776 ms. Return to these worker jobs and
their handoff. Verify the same geometry digest and gameplay probes before
accepting a faster path. The two-frame and stable-60 requirements remain open.

## November 20 cross-boundary excavation cost

The Windows authority now reports brush, patch sampling, snapshot, native
solve and commit times through `edit-profile`. Native equilibrium indexes
cut-cell volumes by elevation during the water-level search. Each candidate
level reuses the saturated volume below it. Close numerical ties use the
original summation order to preserve integer water allocation.

Matched source-host runs `20261120T140214254634Z` and
`20261120T140450718119Z` saved byte-identical edited archives
(`6fc049f0b977a1d9c62f77abaa0bb3dc87be737506d51bf281a1d74fd63d39b5`).
The level search and integer allocation together took 149.7 and 74.7 ms
respectively. Full edits took 432.6 and 409.6 ms. Discovery took 214.3 ms
in the latter run. These are single-operation samples. The synchronous
authority edit still exceeds the 26.7 ms tick budget. Return to discovery
and scheduling with matched saves and measured local publication latency.

Packaged capture-free repeat `20261120T141232051671Z` reached both shores.
Terrain publication to local water draw took 153 ms at sea, 454 ms at the
lake and 251 ms after mining. End-to-end action to draw took 1275, 871
and 290 ms respectively. Frame intervals at p99 were 37.6, 37.8 and
28.2 ms on those intervals. Lake and mining exceeded the existing 250 ms
check. The companion visual run and the replay of its committed lake
surface are recorded in the project plan.

## November 20 dedicated spatial queries

The dedicated point query now reads the authoritative water counter directly.
The previous call allocated a diagnostic dictionary and traversed all resident
regions to return this single value. The versioned batch accepts one to eight
points and returns height, density and water depth for each, with the shared
revision and total quantity. The operator driver compares eight-point batches
to eight individual reads in alternating order, validates repeated points and
rejects invalid sizes and positions. Reads leave the mutation sequence intact.

Scale fixture `20261120T135445733191Z` compared the scalar quantity with
the full audit after a local brush edit. At 1, 16, 64 and 256 resident regions,
1,024 reads took 134, 131, 134 and 130 µs respectively. The source-host pipe
run `20261120T135353195089Z` measured 154 µs median for eight points batched
and 248 µs for eight single requests. Both measurements include the pipe and
client decoding. Network throughput and simultaneous peer capacity remain open.

Installed host run `20261120T135811764900Z` passed the same comparisons,
the legacy gameplay probes, save/reload, contention and receipt-retry cases.
For 32 measured sets per mode, eight single reads took 251.45 µs median
(389.4 µs maximum), and a batch took 157.75 µs median (198.6 µs maximum).
The excavation took 439.051 ms. Game pack SHA-256 was
`83b323f128d578f6cfa5da2b45ef63c780b34b6765c384dd83f878f90b741928`.

## November 20 dedicated excavation retries

The Windows host accepts a versioned excavation from its trusted operator.
One ordered stream per slot retains a 36-byte receipt for the last committed
request. The same ID and arguments replay the original acknowledgement.
A conflicting brush, stale expected revision, skipped ID, superseded ID or
unknown command version cannot mutate the world. The receipt and the terrain
and water snapshots share one save transaction. The operator can reconnect
after restart and read the saved sequence number. Older inland saves open
without a receipt. See the [operator protocol](DEDICATED_AUTHORITY.md).

Source-host run `20261120T134434366351Z` exercised the real pipe and
headless gameplay comparison. A failed archive replacement followed by an
unsaved process exit restored the previous request ID, quantities and
terrain. Authenticated gameplay sessions, per-peer streams, remote
admission latency and 30 Hz scheduling still require implementation and
qualification.

Installed run `20261120T134928161757Z` passed the same suite, including
replaying request 1 after a legacy edit advanced terrain to revision 2.
The acknowledgement still reported revision 1. Gameplay and the restarted
host agreed on both sides of the boundary and on the outside probe.
Total finite water was 36,032,293,119 mL. The first operator excavation
round trip was 421.706 ms, with a sampled process peak working set of
265,183,232 bytes. Game pack SHA-256 was
`2d6e266bd9fe9b187cd8e685b761373f12fc47f4e612125849cf1f21839d39a2`.

## November 20 first-draw and local surface qualification

The installed water worker caches column and shared-corner height samples
within an immutable mesh owner. Its two worker lanes take the next available
owner when ready. The 43-owner pinned replay preserved the rendered-array
digest on four runs (`20261120T133647618251Z`). A separate experiment
deferred donor geometry and introduced a visible ridge. The
[water issue](../issues/explosive-combat/water-plan.md) records the rejected
handoff and its two-angle evidence.

Cedar Vale run `20261120T133724057342Z` captures both shores from two
angles. First-publication crater depths (81 per shore) and bank contact
(23 sea, 26 lake) passed, as did the lake after a bucket interrupted
background meshing. The native replay `20261120T133829927033Z` compared
66 live ray samples to freshly reconstructed committed water at the same
coordinates. Hit membership and heights matched exactly. The wider lake
region-edge check found a maximum 0.004 mm height difference across
28 pairs of wet probes separated horizontally by 0.5 mm.

The installed construction cube fixture `20261120T133948089900Z` passed
four wall contacts, solid exclusion and restoration after removal.
Worker cancellation and mixed buffer requests passed in
`20261120T134058858697Z`. The Windows authority and gameplay parity
driver `20261120T134052295671Z` passed its cross-boundary excavation,
archive ownership, interrupted save, restart and recovery checks.

The installed timing pass `20261120T133849014781Z` used Cedar Vale,
RTX 4050 Laptop, 1080p, with screenshots and bucket interruptions off.
Times are milliseconds. First action is the first fire call against
the barrel or the pickaxe strike. The draw timestamp is the first Godot
post-draw signal after local publication. It includes weapon and terrain
latency and does not measure monitor scanout.

| Operation | Terrain publication to water | First action to drawn water | Frame interval p99 | Worst frame |
| --- | ---: | ---: | ---: | ---: |
| Sea barrel | 156.157 | 1287.842 | 28.591 | 53.058 |
| Lake barrel | 314.787 | 683.190 | 24.443 | 27.509 |
| Lake mining | 152.949 | 178.638 | 19.299 | 24.588 |

Lake publication took 298.610 ms with visuals enabled. Both runs failed
the 250 ms lake check. The two-frame publication and 60 Hz gates remain
open. Future scheduling changes must preserve the committed surface across
the visible lake. Avoid recomputing unchanged cell boundaries on the mesh
worker's critical path, and compare first-draw samples to the same revision.

## November 20 indexed water publication

Installed submerged cube run `20261120T131750662534Z` passed all four
wall contact probes following a four-wall failure. See the
[object contact report](../issues/explosive-combat/water-plan.md).
The captured lake crater kept its indexed digest after the contact fix
(headless run `20261120T131809626819Z`).

In the same installed build, run `20261120T131924658010Z` recorded both
camera angles before and after each blast. The lake reverse view now sees
the bank before excavation, clear of foreground foliage. Local publication
took 146 ms at sea, 330 ms at the lake and 205 ms for mining. The four
bucket actions took 40–71 ms and conserved the combined world and inventory
quantity. The settled lake still passed its 81 depth and 24 bank probes
after the bucket interrupted meshing. Water extension SHA-256 (loaded debug)
was `8e3a6d747b9727b65b8f00452fc1e6bc30f4b08a45eb3cb7816e6519674d9495`.

Repeat `20261120T132038800606Z` disabled screenshots and omitted bucket
interruptions during blast timing. Sea, lake and mining publication took
198, 365 and 200 ms. Corresponding process-frame interval p99 was 35.437,
23.990 and 19.692 ms, with worst frames of 52.593, 26.141 and 21.278 ms.
These are instrumented game frames. Fixed-refresh presentation qualification
is still outstanding.

The game requests indexed render and query geometry. Diagnostic callers can
still request expanded triangle attributes. For the same 43 crater owners,
the new game path omitted 892,224 bytes of expanded arrays and preserved the
indexed geometry digest in every replay. Four-run median native batch times
were 135.466 ms expanded and 103.306 ms indexed (runs
`20261120T130415722483Z` and `20261120T130432751758Z`). A repeat indexed
median of 162.231 ms shows the timing variance; the byte reduction is repeatable.

Installed Cedar Vale runs `20261120T130949888605Z` and
`20261120T131057238533Z` reached gameplay at spawn and after lake travel.
At first water publication each crater passed 81 depth probes. All 23 sea
and 26 lake shoreline probes passed. Sea response was 149 and 147 ms,
lake 367 and 312 ms, and mining 183 and 180 ms. All exceed two frames.
In the first run the finite lake solve took 18 ms, touched 51 regions and
led to 140 urgent mesh owners. Two worker groups preceded local publication.
The existing synchronized group of adjacent owners remains a latency
bottleneck. Measure terrain-to-water handoff and mesh publication separately
when qualifying a smaller revision-consistent publication unit.

## November 20 sea and lake blast check

Installed runs `20261120T125442238100Z` and `20261120T125622010762Z`
passed 81 depth probes per shore, 23 sea bank contacts and 26 lake bank
contacts. The latter captured both views at first publication and recorded
Cedar Vale SHA-256 `988048ed6ae59676c66d8692e51cf5eb7636a94a686f4787bf42fa1fe269ba44`.
Lake publication still missed its deadline at 435.169 and 348.592 ms.
Two mesh worker groups remained on the gameplay critical path.

The boundary worker now resolves cell profiles when reconstruction or
clipping reads them. A ready dry region with no possible lower-face crossing
and no prior surface to retire can publish occupancy without a worker.
Replaying the same captured crater four times with the previous library
(`496dfb55`, run `20261120T125816549038Z`) and the current library
(`20261120T125724266704Z`) produced identical rendered arrays across 43
owners. Median native batch processing fell from 136.698 ms to 112.711 ms
and dispatched groups fell from two to one in this replay. The replay omits
terrain sampling, the equilibrium solve, GPU uploads and presentation.
Supply `--water-mesh-replay=<absolute local_response.water_regions path>`
to the headless water_mesh_worker check. To pin a gameplay repeat, pass
`--water-source-sha256=<save hash>` to water_player_world.

The current mesh builder assembles vertex attributes and indices in native
vectors through clipping and winding repair, then copies each completed stream
once into its Godot packed array. Inland neighbourhood edits skip absent
owners that have no mesh to retire. The fixed lake blast queued 140 urgent
owners, compared with 150 previously. Installed no-capture run
`20261120T124634361942Z` measured 151.372 ms for sea, 366.515 ms for lake,
182.458 ms for mining and 46.375–48.620 ms for buckets. Paired-camera run
`20261120T124732785411Z` measured 382.667 ms at the lake. The two runs
passed the existing immediate depth and bank checks and failed the lake
deadline. The former straight cutoff was absent in both camera views.
Mesh worker, watertight topology and publication scaling checks passed;
the inland corner regression is in `20261120T124845567592Z`.

The installed receiver update passed all 81 depth probes at each shore and
all 23 sea and 26 lake bank probes at first publication in two runs. The
two immediate lake views in `20261120T123819287867Z` show a continuous
crater waterline. Run `20261120T123947895282Z` repeated the edits without
image capture. Sea, lake and mining publication took 172.180, 436.789 and
200.645 ms from terrain publication. Four bucket updates took 47.044–53.057
ms. Both runs failed the lake deadline. See
[the water plan](../issues/explosive-combat/water-plan.md) for the installed
library fingerprint and mesh-publication workload. Earlier failures below
describe the reproduction that led to this update.

Source-game run `20261120T122153098464Z` recorded the native cell geometry
at each failed first-publication depth probe. Of 52 failures, 26 belonged
to two absent regions, (171,10,192) and (172,10,192). The other 26 belonged
to two resident regions with positive capacity in the probe cells and
insufficient water depth. The missing-region line is at world Z = 772 m.
Both receiver admission and finite water allocation affect this crater.
The sea passed all 23 first-publication bank probes. Lake publication took
269.258 ms in this run with another game process active.

Mesh publication now installs only the changed region entries and updates
the published over-capacity total by delta. It previously duplicated the
entire resident mesh and face dictionaries for each batch and later walked
their keys to retire the copies. Scale check `20261120T122305695396Z`
exercised through 256 owners, loading and play, and full removal of one pool
while retaining the same distant mesh instance. This bounds the scope of
dictionary maintenance; the end-to-end latency gate remains open.

In Cedar Vale the first sea publication had a resident top triangle at 40 m
while the surrounding ocean still displayed its proxy at exactly 40 m. The
column-wide pick filter rejected this triangle. During that handoff the
surface ray and nearest-surface query now accept published, upward-facing
free triangles coincident with the proxy. The triangle supplies its original
water-cell owner. Dry locations and submerged triangles remain untargetable.
Source reproduction `20261120T120957210252Z` and material test
`20261120T121330648333Z` cover the transition and negative controls.

Installed rendered run `20261120T121401316352Z` checked both gameplay
barrels on the same read-only save. Sea contact passed at all 23 bank probes
both at local publication and after settling. Sea publication took 176.252 ms.
The paired immediate lake captures still show the abrupt cutoff. Immediate
lake depth and bank contact failed, with publication at 255.855 ms. After
settling all 81 lake depth probes and 24 contact probes passed. Mining took
206.979 ms and the four bucket updates took 71.775–95.799 ms. This run
remains failed on three lake assertions and does not qualify frame pacing.

## In-game terrain authoring

Packaged Cedar Vale run `20261120T153524569786Z` on PCK SHA-256
`75708747abaca909a4ae979364484ab5e5389282eab75f5f730972845ecced0b`
published the 2 m brush in 20.476 ms and the 64 m box in 339.041 ms
(21 frames). The box touched 36 tiles, with 28.611 ms of field work and
140.895 ms of mesh construction. Both were single observations. At the
sea and lake, run `20261120T153627275684Z` passed immediate and settled
2 cm bank contact, including the bucket interruption, with two angles at
each blast. Local water publication took 147, 313 and 175 ms for sea,
lake and mining respectively; lake timing failed. Packaged local/dedicated
archive and restart comparison `20261120T153746793059Z` passed.

Native brush admission now accounts for pages that receive staged writes.
An untouched page inside the sampling halo consumes no authored capacity.
The unpaged regression populates all 16,384 pages, admits an existing-page
edit and an empty excavation, then rejects additions requiring new storage.
An edit crossing the boundary preserves earlier samples and the revision on
rejection. The page limit and rollback contract are unchanged. Native report
`20261120T153245994840Z_terrain_edit_core_parity.json` failed the capacity
case on both baseline runs and passed on the candidate. All 14 existing
field, receipt and mesh outputs matched across the three runs. The separate
historical hash check pinned to `8b756bb8` differs on seven of eight files
on both current and pre-change cores; that compatibility discrepancy remains
open. The coastal water admission limit is independent.

For a partial tile replacing fewer than half its bricks, publication keeps
the live terrain container and swaps the changed children. Untouched
colliders stay in the physics tree. Source run `20261120T152029118789Z`
checked their lifetime, the replacement collision layers, stamp, triangles
and cache bytes. The 64 m box in rendered run `20261120T152101895164Z`
still took 21 frames (337.783 ms, including 146.035 ms of mesh construction).
This change qualified sparse collider continuity only.

A brush batch now invalidates the union of its member footprints at each
terrain detail level. Overlapping members advance a tile stamp once. The same
member footprints, with water's sampling halo, are used for water admission,
terrain resampling and settling. Only additive brushes in a brush batch request
water displacement. Gameplay-worker run `20261120T150845838194Z` exercised
two overlapping brushes near (320,320) and a third near (704,704). Eight
16 m tiles advanced, and the middle tile and column retained their state.
Mixed road/material packets retain conservative aggregate bounds.

The rendered source-game run `20261120T150617727858Z` tested the terrain
change with the normal developer belt. The 2 m radius sphere published in
27.537 ms (2 frames). The 32 m half-extent box took 409.260 ms (22 frames).
Separating disjoint brush footprints cannot reduce the work inside one large
continuous cut. The single-brush publication and large coastal admission
gates below remain open.

Packaged repeat `20261120T151559964958Z` used PCK SHA-256
`fd129c752b94e392a744e9d799a935e7d0a00aa749a1248d9acb0271e51c8f92`.
The small brush published in 25.928 ms. The large brush took 341.043 ms;
the native field took 29.635 ms and mesh construction reported 143.322 ms
over 36 geometry tiles. The worker queue took 0.127 ms. These counters
describe different stages and do not account for all time to visibility.
For a continuous cut, measure which of those 36 meshes the near camera
needs first and retain revision-consistent collision and water at handoff.
The same package passed two-angle contact checks, basin conservation and
bucket interruption on Cedar Vale in `20261120T151454928512Z`; sea, lake
and mining took 149, 284 and 192 ms to publish local water. The lake timing
assertion failed.

The development belt's sphere, snapped box and single-cell tools now preview
the selected volume in both player views.

For the 64 m Cedar Vale box, packaged runs `20261120T183016035232Z` and
`20261120T183140579994Z` compared installed mesh owners across publication.
All 36 replacements intersected the camera frustum in the old or new surface.
The other 101 owners in the stamped tiles retained their nodes. In the second
run every replacement changed vertices or indices. Frustum intersection is
conservative and does not test occlusion. Publication took 342 and 358 ms.
The second run measured 33.3 ms of field editing, 153.2 ms of mesh builds
and 23.3 ms of vegetation support work on the worker. Another 131.6 ms
elapsed from worker completion to the publication measurement. Commit took
9.5 ms, including 7.9 ms applying vegetation support. These stages overlap.
Skipping off-camera or duplicate replacements offers no demonstrated saving
on this route. Profile collision cooking, upload and staging across frames
before changing the publication barrier. Replay with `--authoring-dependencies`
on the inland authoring brush check below.

In packaged run `20261120T183322985239Z`, the 64 m box published in
355 ms. Across the edit, attaching collision nodes took 35.0 ms, resolving
shape resources took 1.9 ms of cook time, and mesh creation/upload submission
took 5.2 ms. These main-thread durations accumulate across frames and include
nested stages. A source-game trial assembled each compound with its body
disabled and registered it before publication (`20261120T183436492669Z`).
Attachment fell to 2.2 ms, but registering the bodies took 34.2 ms, bringing
total collision-piece work to 39.3 ms versus 38.1 ms in the packaged run.
The trial was removed. The next collision design must reduce the physics
geometry that changes or the cost of registering that geometry while
preserving the exact edited surface and collision handoff.

Two packaged replays (`20261120T183654706820Z`, `20261120T183814686640Z`)
counted the installed collision faces of the replaced mesh owners, preserving
vertex coordinates, winding and triangle multiplicity. The small sphere
retained 1,126 of 1,288 output triangles. The 64 m box retained 11,509 of
56,610. Grouping faces by 4 m centroid cells within each owner would leave
10,430 output triangles in wholly unchanged cells. Six of 73 output shape
resources were already shared with the preceding surface. Persistent spatial
ownership alone therefore covers only a minority of this large cut.
Of the 45,101 new triangle occurrences, 41,598 lay exactly on an axis-aligned
plane. Test exact coplanar simplification of the collision surface against
this workload, preserving holes, seams, winding and Jolt contact. Measure
worker preparation, physics registration and action-to-publication together.
The sphere added no axis-aligned faces. Replay both with
`--authoring-brush --authoring-dependencies --authoring-collision-reuse`.

Pack `0c0af7490060` merges adjacent complete collision rectangles with exact
plane, row, winding and edge agreement during foreground terrain builds.
The renderer still receives the original mesh arrays. The 64 m cut now
installs 16,892 triangles in 36 shapes (previously 56,610 in 73). The
2 m sphere retained 1,288 triangles. The source baseline published the
large cut in 358.5 ms (`20261120T184337096961Z`). Packaged runs
`20261120T184936533992Z` and `20261120T185125394212Z` took 243.6 and
224.9 ms, versus 355.2 ms in the previous pack. The latter took 14 frames
with a 24.9 ms worst interval. Collision node attachment took 9.1 ms
versus 35.0 ms. Mesh construction accounts for another 143.3 ms.
The two-frame publication and 60 FPS gates remain open.

The six-direction Jolt ray comparison against the original surface matched
all 3,750 hit/miss outcomes (2,440 hits), with a maximum position difference
of 0.184 mm and maximum normal-vector difference of 0.000050. Reproduce with
`--authoring-contact-reference=<absolute path to baseline brush_contacts.json>`.
A run using a project-relative reference failed to locate the external report.
Debug regression `20261120T184500427017Z` also checked reversed winding, a
height discontinuity, an open triangle and a gap between rectangles. These
contact probes cover the sampled rays and do not qualify dynamic traversal.

With native stage timing enabled, the 64 m cut on the previous release DLL
spent 97–110 ms shading the 36 replacement tiles and 27–32 ms extracting
surfaces. Release DLL `725d67c98548` reuses exact material samples within
each mesh, reads each resident density page once per vertical roof scan, and
skips sky rays whose starting sphere lies wholly below the world floor and
inside the map. In `20261120T190421166632Z` shading took 70.3 ms and
extraction took 29.8 ms. The 36 replacement mesh arrays, including shading
channels, retained SHA-256 `6573b79fa20a0b2e50648ebf446942425ac44ba03eed70effc9ecdcc0ce57fee`.
All 3,750 reference collision rays passed and all 14 native parity artifacts
matched the previous core in `20261120T190343992827Z_terrain_edit_core_parity.json`.
The resource pack is unchanged. Only the two external terrain DLLs were updated.

Full edit latency remains open. The packaged profiled run took 254 ms,
the contact-audited repeat took 288 ms, and the plain authoring route took
254 ms (`20261120T190512246546Z`, `20261120T190637277276Z`). The earlier
225–244 ms result remains the faster observed end-to-end workload. In the
plain run 53 ms elapsed between worker completion and publication.
The shader work reduction did not establish a player-visible latency gain.
Use `--authoring-native-profile` with the existing brush check to separate
the four native mesh stages. The larger goal still requires a scalable
handoff between edit computation and frame-budgeted client publication.

The preview is centred at the position used by the terrain command. Picking follows the
active viewport camera in first and third person. Preview meshes are reused
across frames. The primary player views and normal inventory actions remain
the default way to play.

In packaged Cedar Vale run `20261120T182051468002Z`, releasing a held
sphere brush while another excavation was pending left the queued click
extended along the cancelled drag. Moving the cursor through empty sky
also retained the preceding sweep endpoint. The buffer now coalesces
samples with matching release behaviour, and losing the terrain hit ends
the swept segment. In `20261120T182751321343Z` (pack `5bce280777e4`),
both checks passed. Two revisions published while the button remained down.
The collision ray at the original aim point reached terrain 2.87 m deeper
before release. The two publications were observed within 38.89 ms of the
final press, including work already queued at that press. This measures a
single resident 2 m brush sequence. Large-brush latency and sustained 60 FPS
remain open. Add `--authoring-drag` to the inland brush check below to replay it.

On read-only Cedar Vale, source-game run `20261120T113443205539Z` used the
development belt and ordinary mouse events to excavate inland. The 2 m radius
sphere admitted in 0.771 ms and published in 27.139 ms (two game frames).
The snapped box with 32 m half-extent admitted in 1.456 ms and published in
335.214 ms (21 frames, worst game interval 22.036 ms). Preview geometry and
camera alignment passed for all three tools. At the saved coastal spawn the
32 m brush entered the stroke buffer and failed admission without a user-facing
reason in `20261120T113545983761Z`. Large-scale editing is unqualified. The
coastal water preparation enumerates a maximum of 512 region keys per edit;
this brush spans more. Resolve the admission and publication path while
preserving conserved water, revision atomicity, collision and visible surfaces.

Run `water_player_world --isolated-render --timeout 235 --require "WATER_PLAYER_WORLD failures=0" -- --water-source-slot=Cedar_Vale --water-load-only --authoring-brush`
with `tools/run_godot_check.py`. Add `--authoring-at-spawn` to reproduce the
coastal failure. Verify the overview authoring path, zoom transitions, undo,
save/reopen and full rendered frame budgets before closing the authoring gate.

Packaged run `20261120T114749733149Z` renders the 2 m sphere at ground level
and the 32 m box from 65 m above the same inland area using the third-person
camera. `authoring_brush_0.png` and `authoring_brush_1.png` show the selected
footprints. The clicks took 0.992 and 1.842 ms through admission; the changed
terrain revisions appeared after 52.299 and 341.028 ms respectively. The
worst observed game intervals were 34.677 and 35.285 ms. These are two
samples from a rendered check with image readbacks. The optional
`--authoring-captures` switch keeps the image cost out of ordinary timing runs.
When the camera is inside a large brush its outer boundary can be off-screen.
A projected-grid trial streaked across the terrain and was rejected.

Coastal preparation now distinguishes missing occupancy that is being built
from unavailable saved regions, exhausted resident capacity and an oversized
transaction. The authoring controller retains the captured brush and its
terrain revision during preparation. Completed occupancy batches wake the
request; it also renews its two-second native region lease. The original
player-overlap and admission checks run again at submission. Travel, tool
changes and intervening terrain revisions invalidate the pending intent.

Packaged read-only run `20261120T120308111518Z` aimed a 2 m brush from
offshore into coastal terrain outside the player's ready water area. A single
press was released before preparation finished. Exactly one terrain revision
published. The input handler took 1.290 ms, terrain admission occurred at
222.509 ms and publication at 257.049 ms (15 frames). The worst observed
game interval was 38.676 ms. This verifies reliable delivery while leaving
the responsiveness and frame-time gates open. Use `--authoring-preparation`
on the authoring route above. The large coastal brush remains a separate
failed qualification case.

Installed runs `20261120T120354226334Z` and `20261120T120444524289Z`
verified that switching tools while preparing causes zero mutations and a
competing command commits only its own change. Add `--authoring-cancel` or
`--authoring-interrupt` to the preparation case to repeat them.
`20261120T120537695881Z` still rejects the 64 m wide coastal box. The
developer HUD now reports the coastal region limit at the point of rejection.

## Dedicated hosting and client headroom

Packaged Cedar Vale route `20261120T104316302094Z` recorded 9,645 frames.
Forest, trader and underground p99 intervals were 20.077, 25.052 and
18.458 ms respectively. The maximum trader interval was 40.517 ms.
The process reached 2,278,596,608 bytes working set. This run disabled the
cap during blast timing. The repeat `20261120T104953892882Z` preserved the
launch cap and found 52 of 81 lake crater probes dry on first publication,
then all 81 wet after settling. See the [water tracker](../issues/explosive-combat/water-plan.md)
and [route command](PROJECT_PLAN.md). Stable 60 Hz and immediate local edits
remain open.

The native first-response path now selects an edit's recorded region keys
directly and refreshes pending transfer work for changed regions. The
4,096-pool and connected-lake regression passed 24 checks in
`20261120T110833763121Z`. On the packaged Cedar Vale route
`20261120T110909584324Z`, sea/lake/mining publication took
193.35/282.347/182.658 ms. The sea surface ray, lake first-publication depth,
lake bank contact and lake 250 ms deadline failed. The four bucket actions
took 38.516–61.784 ms. Forest/trader frame intervals reached 21.431/28.445 ms
at p99. This change removes scans of unrelated resident regions from bounded
local jobs; these timings do not establish an end-to-end speedup.

Repeat `20261120T111344946552Z` recorded 9,379 frames at 1080p on the
i5-12450H / RTX 4050 Laptop. The game reported NVIDIA driver 32.0.16.1742,
60 Hz, cap 60, Forward+, 1.0 render scale, VSync and shadows enabled.
Forest/trader/underground p99 game intervals were 20.113/28.953/21.203 ms
with viewport GPU p99 7.394/8.251/6.768 ms. Worst trader frame was 47.082 ms.
The same four water assertions failed. Dedicated fixture receipt
`20261120T111303245828Z/dedicated_world.json` records a passing restart and
parity check, 532.42 ms edit round trip and 263,249,920 bytes peak working set
through that edit. These are single-run Windows measurements.

The [world systems design](WORLD_SYSTEMS_DESIGN.md#current-priority-one-world-for-dedicated-hosting-and-continuous-zoom) records the authority, plugin, zoom and scale milestones. The first native place query and publication event serve the trader today. The first standalone inland edit gate is exercised below. Paged saves, structures, authorization and asynchronous admission remain open. Dedicated hosting, zoom continuity and hundreds of concurrent players remain unqualified.

The [dedicated host and regression command](DEDICATED_AUTHORITY.md) now run a
cross-boundary excavation against native terrain and water in an independent
Windows process. The installed game scene and saved/restarted host agreed at
all three probes. Both excavated cells had density 2 and depth 5.458628 m.
Total finite water stayed at 36,032,293,119 mL. The test also verified an
exclusive writer, rejected stale revision, unchanged canonical save after
unsaved process termination, previous-version backup and corrupt-input refusal.
The installed operator round trip was 404.56 ms and the sampled peak working
set was 265,318,400 bytes. Neither a 30 Hz service nor the full Linux host
budget is qualified. The headless scene comparison does not measure display
presentation. Current support covers inline inland terrain/water archives.

The subsequent Windows publication-failure check passed after a forced sharing
violation at final replacement. The unchanged canonical archive reopened, and
local, dedicated and reloaded terrain revisions agreed. That run measured
414.23 ms for the operator edit and 263,028,736 bytes peak working set.
The Linux host is unavailable; its total-system capacity gate remains open.

Packaged headless verification `20261120T100915069525Z` covers index invalidation, rejected input, event ordering relative to publication and exact snapshot roundtrip. With 1,024 road records the 64 full-plan reads took 45,308 microseconds total versus 12 microseconds for the indexed query. This benchmark measures local metadata reads only.

The installed Cedar Vale trader route (`20261120T100935793737Z`) passed exit, re-entry, visible outfit, animation and unchanged-save checks. Per-lap p99 was 27.84 / 22.12 ms and maximum was 36.74 / 32.39 ms. The client still misses its 16.67 ms budget.

## November 20 frame pacing

An extended Cedar Vale walk now measures ordinary terrain and the trader district.
Rebuilding the shopkeeper on residency changes caused repeated 200 ms hitches.
The shop now prepares one dressed visual during loading and reuses it on return.
The native boulder selection optimization reduces row checks, while the 60 FPS
exploration target remains open. See the route measurements below.

The [grounded route and handgun investigation](../issues/runtime-performance/README.md)
tracks first-equip latency, counts of slow frames on cold and repeated walks,
and the contribution of test-only quantity verification to lake explosion traces.
General movement pacing remains open. Reproduce slow frames on the same route
after the handgun fix, attribute the time inside those intervals, and require
repeatable reductions in slow-frame counts and consecutive slow frames without
regressing bucket, mining or shoreline response. A kernel scheduling trace
requires a host with `CPU.Light` profiling permitted.

## Steam launch path correction — 2026-11-13

Both original Steam desktop shortcuts are restored byte-for-byte after the user
rejected direct launcher targets. Preserve Steam routing. Prior direct-launcher
verification below is historical and does not certify the Steam route. The reproduced water loading
failures now pass source and package gameplay checks; strict frame-tail targets
remain open in the water plan. See the last-world-startup issue for restoration
receipts and exact Steam IDs. No Steam library entry or player save was changed.

## Last World launcher / new-world generation repair - 2026-11-13

[Plan, failures and verification](../issues/last-world-startup/README.md#native-launcher-and-generation-repair-plan-2026-11-13):
the separate Godot/GDScript launcher refreshes imports without an editor window.
Both desktop links target it, with Continue propagated and original links retained.
Native mesh-job lifetime, coastal rounding, disconnected-body discovery and bounded
batch/cache handling are repaired. Generation now waits for stable water before
baselines, final save and map certification. The normal Frontier expedition UI
(seed 1703) creates 52 buildings / 8,183 edits and reaches playable state in 96.85 s;
fresh Continue reaches playable state in 28.21 s with no check diagnostics.
Checks are headless and programmatic, without desktop input or focus changes.
This closes the reproduced creation/loading failure, not visual acceptance or a
new rendered FPS qualification. Single connected bodies above the transaction
limit remain bounded failures; other seeds and platforms require their own checks.
Installed pack export/startup and all nine required building contracts pass.
Native changes still require compilation. Steam library entries are unchanged;
the verified desktop links launch the source checkout through the new bootstrap.

## Continuous volumetric water replacement — 2026-11-13

**November 14 immediate-editing correction: installed and gameplay verified.**
Bounded conservative local response and urgent publication no longer wait for
whole-lake relaxation. New edits interrupt unpublished wider work safely.
`033256552641Z` passes normal sea/lake barrel, pickaxe and bucket interactions:
167.948 / 199.065 / 208.160 ms after terrain publication; buckets 43.523–96.114 ms
from action to publication, including active background meshing. Both angles of
both first-response shores were inspected. Cross-layer reconstruction removes
the rejected rectangular steps; shared depth queries match the surface.
`034146103768Z` passes full terrain/contact/persistence/migration and a strict
zero-open-edge audit. `034318578996Z` loads Hidden_Creek's twelve lakes without
raising memory limits or changing the original save. Latest no-capture source
water-main p95 is 0.841–0.846 ms; whole-game hitch tails remain explicit.
The [current plan](../issues/explosive-combat/water-plan.md#immediate-editing-architecture-correction--november-14)
retains failed/rejected evidence and measured tail limits. Final packaged run
`035031045201Z` passes sea / lake / mining response at 163 / 228 / 192 ms and
buckets at 40–68 ms. Export contracts and all native hash pairs pass. Water-main
p95 is 0.850 ms, but the strict 1 ms tail target remains open: an equilibrium
commit reaches 4.074 ms (whole frame 15.222 ms). Whole-game lake p99 is 50.984 ms;
sea maximum includes a 125.479 ms handgun equip. Return to final-commit slicing
and non-water hitch profiling for strict tail qualification; require repeated
no-capture combat traces within the original targets. No locked-60-FPS claim.

**Earlier November 14 checkpoint (superseded above).** Exact occupied-volume
boundary extraction replaces the rejected sampled shoreline. Cedar_Vale passes
normal sea/lake barrel placement and handgun explosions, two-angle captures,
2 cm terrain-edge probes and exact finite quantity (`225102309377Z`).
Hidden_Creek loads (`224511202975Z`); cube contacts pass within 1 cm, with inspected
above/underwater views (`225311260236Z`). Original saves remain unchanged.
The broader mining/deposition sequence now passes exact quantity, full terrain
resampling, and the strict closed-boundary audit (`235510052357Z`, repeated in
`20261114T000822936933Z`). The newer actual-game sea/lake run (`000646659838Z`)
also passes all functional checks. Measured publication/frame costs remain
active work, not deferred or accepted limitations. See the
[water plan](../issues/explosive-combat/water-plan.md) for failures and next gates.

[Current repair and evidence](../issues/explosive-combat/water-repair-2026-11-13.md):
functional repair installed and verified. Bounded pre-edit ocean admission restores
shoreline response; local snapshots remove the reproduced teleport memory failure.
Exact terrain occupancy and fitted construction contacts close the tested dry gap.
Memory limits were not raised. Finite inland quantities and ocean vacancy records
survive edits and old/new snapshot roundtrips. Final installed actual-game barrels,
mining, deposition, closed boundaries, migration and persistence checks pass.
Read-only Amber_Pines passes the coast-to-lake sequence and moving combat, leaving
its original save unchanged. Source/native parity and launcher preparation pass;
no editor window, desktop switching or input injection is required.

Performance remains unfinished: final controlled primary response is 275.010 ms;
saved-world combat frame p99/max is 18.691/21.393 ms and water main peaks at 2.141 ms.
Whole-sequence mesh publication reaches 13.226 ms, dominated by scene-node work;
a connected asynchronous worker transaction takes 3.622 seconds. The original
250 ms / 1 ms / 16.7 ms targets remain explicit and are not universally satisfied.
The measured tails trigger follow-up on publication batching and connected-body
latency; closure requires attributed moving-camera coast/lake traces and repeated
GPU on/off comparisons meeting the targets. Functional rollout is complete, but
performance qualification and user visual approval are not. Sub-cell films and
bounded-body capacity remain representation limits. Failed evidence is retained.

## Shuffle planning correction — 2026-11-13

Plan v52 is installed and verified for the reported Shuffle failures.
[Evidence and scope](../issues/world-generator/README.md#shuffle-failures--2026-11-13).
A 32-seed sweep passed terrain 31 (natural ground), but the packaged ordinary UI
exposed the fixture's wrong hard-coded terrain mode. Tests now derive the mode
from the UI launch helper. Default-mode mine placement now filters for legal
forward-driveable round-trip stops before fitting. Direction-aware road shortcut
search now checks crossings during routing. Seed 1729662740 passes default-mode
preview/cache/spawn and ordinary asynchronous UI checks; captures inspected.
All 32 distinct default seeds and graphical generation/save/reopen for 1729662740
pass (52 buildings, 12 lakes, ten persistence assertions). The updated package
passes export, UI/road/terrain and ten known-seed gates. Both reported seeds also
pass with the installed release DLLs. Installed data generation and a separate
process reopening pass ten assertions each with unchanged canonical hashes;
the actual standalone executable passes startup. Photography/map-raster capture and
ground-level quality are outside the data-generation fixture's evidence.
The terrain-31 headless generation passed ten assertions but logged a renderer
error; it remains non-clean evidence. World-quality/user approval remains open.

## Carried objects and shoreline reports - 2026-11-10

Shared grid/free object placement and Dev Bag furniture are installed, with
native support fitting, model/cell previews and paid placement. Source and
packaged inventory/drop/world checks pass; rendered previews reviewed. Natural
shoreline user review remains. Native DLLs stayed unchanged; predecessor archive
is hash-verified and staging removed.
The reported distant tree loss is not reproduced in the 8,742-tree actual-barrel
audit. Mining now shares the opt-in committed-edit water wake; automatic flow
is still blocked by shallow surface coverage and timing qualification.
[Evidence and open gates](../issues/carried-object-placement/README.md).

## Temporary pistol feel trial - 2026-11-10

Default-on independent Esc controls cover pistol bob/sway, reticle feedback,
native spring/animation hit responses, bounded GPU blood and extra limb severing.
Installed package passes 32 trial, 72 handgun and 36 actual-world projectile
checks; the actual executable passes startup smoke. Native DLLs are unchanged.
The predecessor is hash-verified in the archive and staging is removed. No
approved resource, firing or presentation caps changed. Native hit springs and
particle pools are reused; no additional actor integrator is introduced.
Foreground FPS and user feel review remain deferred. The synthetic G-key drop
check fails identically on unchanged installed baseline and candidate; preserve
that failure. Evidence, rollback and remaining qualification:
[pistol trial](../issues/px9-handgun/feel-trial-2026-11-10.md).

## Distant blasts and crater water - 2026-11-10

Removed blast admission's player-relative actor-collision dependency, retaining
terrain/block/water transaction admission. The existing default-world fixture
passes three actual explosions with the player stationary 160 m away; source
save unchanged. Packaged combat and the remote-chain check pass; the distant
blast PCK is installed with unchanged native libraries, verified predecessor
archive and removed staging. Actual executable startup smoke passes. The dense
lighting scan has the same one failing assertion on baseline and candidate.

Native blast-woken water settling passes finite-volume, interrupted-save, region
paging and actual-terrain mesh/query checks. It is **opt-in only**: cooperative
1 ms scheduling does not yet prove the performance budget (candidate maximum
1.120 ms). Transaction-local floor moments cut crater settling work about 37%
with an identical final snapshot and 16,896 exact native query comparisons.
Normal-world visual qualification is outstanding. The old water surface suite fails the same
14 assertions on the installed baseline and candidate; this remains visible,
not dismissed as visual acceptance. The 25 cm surface lattice can miss shallow
finite water entirely; connected-sheet surface coverage is an enablement gate.
Return to surface topology, per-face cost attribution, region
edge/compound-save qualification and installed gameplay checks before enabling
the water change. Details and retained failures:
[explosion/water follow-up](../issues/explosive-combat/distance-water-2026-11-10.md).
No new world, worktree, increased radius or raised resource cap was used.

## Roof material flicker - 2026-11-10

The native building shader now carries rounded, flat material IDs; interpolated
IDs could incorrectly switch zinc pixels between metal and non-metal shading.
Eight offscreen moving-camera comparisons match the exact-zinc reference, and
19 roof geometry checks pass. Structures-only DLLs installed with verified hashes;
textures, geometry, approved limits and the PCK are unchanged. Normal-world
movement review awaits resumed foreground testing and user visual review. See
[the issue](../issues/roof-material-flicker/README.md) for before/after evidence,
rejected checks and closure requirements. FPS/destruction work remains open below.

## Next-tick destruction implementation - 2026-11-10

Native field/mesh follow-up: the opt-in cohort preparation API and exact shading
height cache preserve all 14 field/receipt/mesh hashes. Generator 31 native field
median is 8.477 ms versus 26.982/24.332 ms in the baseline pair; four-region mesh
median is 5.040 ms versus 6.223/6.838 ms. These exclude Jolt/publication/GPU costs.
The native semantic gate passes including partial failure, reset, aliasing and
world edges. Source debug/release DLLs are built; installed gameplay is unchanged.
The optimizations remain qualification-only while foreground tests are deferred.
Complete atomic publication, GPU/frame-tail and full next-tick acceptance remain
open; see the linked contract for actual publication failures and prerequisites.
The actual-Jolt candidate now publishes in 27.738 ms versus 46.426/60.874 ms
baseline runs, but still misses tick 17 (publishes at tick 18). No deadline is
relaxed and no foreground/GPU acceptance is inferred from these headless runs.

Follow-up: the 96-body debris pool passes scoped reset/lifetime/contact checks
and reduces isolated enqueue work, but remains opt-in (`--pooled-debris`) and is
not enabled. Its gated script is included in the distant-blast PCK; no default
gameplay adoption is implied. The baseline lost focus; the user deferred foreground comparisons.
Revisit adoption after valid gameplay ABAs and matched visuals/contact checks.
GPU gaps are now available in the existing opt-in trace with separate units and
completed-frame identity; on-device/observer-overhead checks remain pending.
The instrumented coalesced terrain gate still fails at 59.100 ms (26.614 ms field,
8.009 ms mesh, 2.034 ms collision attachment, 0.122 ms final swap). Full next-tick
publication requires field/geometry redesign; scheduling alone is insufficient.
The linked issue preserves the failed gate and exact remaining acceptance work.

The native block-store/durability coordinator now stages bounded hit records and
commits both stores before observer notification, rejecting stale/reentrant
admission and unsafe mid-commit saves. Exact damage/impulse parity and normal
gameplay checks pass. Building collision retirement also removes obsolete bodies
from physics before incremental shape deletion: the 480-piece baseline/candidate/
baseline retirement medians are 0.309/0.072/0.314 ms, with unchanged geometry and
per-tick limits. Export and installed semantic checks pass, with all 14 native
library pairs matching. Installed frame acceptance fails: the legacy-retirement
control has better tails than the candidate, despite the isolated CPU saving.
Candidate GPU chain p99 is 25.048 ms and settled idle p99 is 18.670 ms; opaque
rendering and shadows need further investigation with visuals intact. This does not
complete atomic terrain/building visual and physical publication or 60 FPS:
normal gameplay still has draw-interval stalls and the 256-barrel deadline fails.

[Accepted contract, measured failure and remaining work](../issues/runtime-performance/next-tick-destruction.md)
tracks the 25% CPU/GPU reserve and full 256-barrel next-physics-tick requirement.
The first exact-deadline source capture accepted all 256 triggers but started only
one explosion by the deadline; 255 remained queued and terrain was unpublished.
Opt-in bounded event timelines, the deadline probe and verified automatic trace
retention are implemented. Native transactions, pooled effects, full publication,
renderer synchronization and endurance remain open. Existing approved limits are
unchanged; the installed scoped fixes are not a performance-completion claim.
The coalesced 256-edit native/Jolt prototype also misses its deadline. A lazy
height-evaluation experiment preserved exact fields and receipts and reduced
field-only time, but its normal-gameplay frame-tail comparison did not improve;
the source and DLLs were restored and the patch/captures retained in the linked
issue. Further work must resolve complete publication cost before adoption.

## World/player headroom and terrain retirement - 2026-11-10

[Measurements, rejected experiments and retained fix](../issues/runtime-performance/world-player-headroom-2026-11-10.md)
record the valid installed baseline: walking p99 21.028 ms / maximum 37.807 ms.
The renderer gap remains open. Detached preparation and prewarming experiments
regressed terrain activation and are removed. Only obsolete collision-body
retirement is changed; cached registration, incremental preparation and approved
limits remain intact. Actual publication, worker/slab and installed gameplay
checks pass. Walking p99/max is 20.525/22.202 ms; a 39.991 ms recovery frame
contains a 22.508 ms occlusion-update gap. Renderer dispatch diagnosis continues. Existing destruction-view terrain/vegetation
visual defects remain open. Stable 60 FPS with headroom is not achieved.

## Ground-cover render selection - 2026-11-10

[Measured native selection work](../issues/runtime-performance/render-selection-2026-11-10.md)
accounts for 3.287 ms in one slow foreground walking frame. Direct traversal of
existing page layouts reduces the isolated debug median from 772 to 478 us while
preserving all page/byte/upload limits and placement payloads. GPU partition
checks and headless static-placement checks pass; the GPU static-placement run
retains its failed exclusive-fullscreen assertion. Release static-placement and
GPU partition checks also pass; both native DLLs are installed with all 14 pairs
matching and the PCK unchanged at installation. The initial normal-world attempt
lost focus and remains rejected. The subsequent installed capture `094742623629`
passes walking, destruction and saving with zero lost-focus samples. Draw/physics
stall fixes and stable 60 FPS with headroom remain open; the component result and
functional pass are not whole-world performance acceptance.

## Approved FPS pacing retained - 2026-11-10

[Development storage audit](../issues/runtime-performance/storage-audit-2026-11-10.md)
records the accumulated report/build/world copies and the failed late launch
preflight. Reserve plus planned clone/capture space is now checked before files
are created; the approved limits remain intact. Hash-verified trace compression
recovers space without losing evidence. [Verified retention](DEVELOPMENT_RETENTION.md)
now archives completed receipt-owned worlds/builds and bounds new capture output:
161 test worlds, 11 frozen builds and 12 regional caches are now archived;
four obsolete worktrees are retired with their commits/evidence preserved.
The completed project-only GitHub backup has 55 remotely size/hash-verified
volumes, plus a real complete-world download/reconstruction check. Private
conversations remain local. [Final storage evidence](../reports/artifact_backup_20261110/cleanup_summary.json)
records 49.749 GiB net logical file bytes reclaimed and 50.490 GiB volume free;
all developer-output budgets pass with next-capture allowances. Nine small media
files refused by Windows remain recorded. No gameplay/native package changed.
Storage no longer blocks gameplay verification. Shared launcher/build admission,
receipt-owned archival, inactive-family cold retention and verified native-copy /
import-cache release now cover the discovered accumulation paths. Continue the
quiet renderer-marker comparison and normal gameplay acceptance; stable 60 FPS
with headroom remains unachieved.
The blocked renderer-marker attempt supplied no gameplay evidence. Its subsequent
repeat passes gameplay/shutdown checks and isolates a 14.670 ms early-scene marker
gap with unchanged occluder state; exact wait attribution remains open. The verbose
GPU-profile run also has larger pre-process delays and is not FPS acceptance.

[Canopy snapshot preparation](../issues/runtime-performance/canopy-snapshot-2026-11-10.md)
is another confirmed source of stalls: up to 5.333 ms on the main thread in a
foreground fullscreen 88 m walk. Native snapshot/index correctness and debug/
release parity pass; controlled walking snapshot median falls 4.872→0.074 ms,
with matching start views and the endpoint inspected. Whole walking max remains
22.989 ms. Installed foreground walking/destruction, exact-mask regression and
recorder-off checks pass, but 42–43 ms outliers remain. The next targets are the
31.262 ms renderer interval and combined terrain staging/LOD work; the linked
report retains exact evidence and closure requirements. Existing shadow limits,
assets, cadence and approved pacing remain intact.

[Shared animation cache invalidation](../issues/runtime-performance/animation-cache-2026-11-10.md)
is corrected and verified with the approved limiters. Normal-world physics work
decreases; grounded walking, damage, save/shutdown, pose and behavior checks pass.
Rendering waits still reach 49.358 ms total frame time in the corrected capture.
The installed bounded walking/destruction check passes but still reaches 25.243 ms.
The recorder-off control retains 24.462 ms walking / 26.749 ms recovery tails;
the later canopy comparison verifies foreground fullscreen and an 88 m walk.
Broader installed validation, traversal and endurance remain open; follow the
linked evidence and do not treat this local CPU gain as stable-60-FPS completion.

Keep the approved foreground cap, VSync and background cap while reducing actual
world/player/rendering costs. The uncommitted limiter-policy experiment was
reverted and never installed. [Evidence and open gates](../issues/runtime-performance/approved-pacing-2026-11-10.md)
retain the rejected rendering-thread trial, failing browser assertions and
the HUD change's subsequent normal-world verification. Stable 60 FPS with headroom remains unresolved;
normal-policy gameplay, visuals, resources and installed-package validation are
required before claiming completion.

## Firearm impact feedback trial - 2026-11-09

Confirmed projectile hits now drive compact material-aware chips, dust, sparks
or flesh droplets through the existing bounded impact pool, plus restrained
spatial sounds and irregular fading hard-surface marks. No new physics bodies
or damage rules are added. [Evidence/provenance](../issues/px9-handgun/README.md#realistic-firearm-impact-feedback---2026-11-09)
records native projectile/block checks and inspected renders. Final impact, blood/melee, combat, gameplay, resource and destruction regressions
pass after the coordinated performance-test window; user visual/audio feel
acceptance remains pending on the next varied-surface shooting playtest.

## PX9 faster reload feel trial - 2026-11-09

User requested a comparison on master: reloads now play at 1.25x (20% shorter),
normal 2.24 s and empty 2.56 s, retaining paired animation/event timing. User feel
acceptance is pending; compare both reload types while holding fire and decide
whether to retain the rate. [Trial record](../issues/px9-handgun/README.md#faster-reload-feel-trial---2026-11-09).

## PX9 merged into master - 2026-11-09

Accepted pistol/player work is integrated with performance checkpoint 40a40d72.
Merge is conflict-free, native lifetime repairs and performance DLLs are retained,
and combined-source gameplay, combat, drop, movement and tracing checks pass.
[Integration record](../issues/px9-handgun/README.md#master-integration---2026-11-09)
contains exact tests and native identities. First-person acceptance is recorded;
third-person, sustained performance and packaged/install qualification remain open.
No export or installed package was changed during this source merge.

## PX9 first-person playtest accepted - 2026-11-09

User accepted the pistol/player feel at 2fb599e1 and authorized master integration.
This supersedes earlier first-person feel re-review notes below. Integration is
being coordinated with the performance chat; third-person and packaged-build
qualification retain their existing scope. [Acceptance record](../issues/px9-handgun/README.md#accepted-first-person-playtest---2026-11-09).

## PX9 independent aim/recoil - 2026-11-09

User rejected the previous shortened transition pause. Aim now blends paired
hip/aimed poses every frame during the same recoil clock, including immediate
release/reversal. Separate aim clips no longer own a blocking action slot.
72 paired and 32 world checks plus loaded/empty movement pass; same-shot rendered
transitions inspected. [Evidence](../issues/px9-handgun/README.md#independent-aim-and-recoil---2026-11-09).
Earlier aim-priority/interruption approaches below are superseded. User gameplay
feel review remains pending for repeated aim changes while holding fire.

## PX9 continuous aim/fire - 2026-11-09

User reports aiming still pauses held shooting. Confirmed shots now interrupt
or bypass aim-in/out with a short paired-pose blend; full aim clips no longer
block fire. The timestamp regression checks held-fire cadence across both aim
changes. [Evidence](../issues/px9-handgun/README.md#continuous-held-fire-through-aim---2026-11-09).
User feel/visual review remains open for the next simultaneous fire/aim playtest.

## PX9 muzzle VFX - 2026-11-09

Original procedural warm-white muzzle flash, short warm light pulse and subtle
smoke are integrated at the confirmed-shot boundary. Hip/aimed bright/dim views
were checked with Compatibility and Forward+; temporary-world checks 31/31 and
paired handgun checks 68/68 pass. [Evidence and provenance](../issues/px9-handgun/README.md#muzzle-flash-vfx---2026-11-09)
record the renders and remaining user brightness/timing/feel review. Revisit
after live playtesting; third-person and packaged build acceptance remain open.

## PX9 automatic empty reload - 2026-11-09

An empty equipped PX9 automatically reloads from reserve after last-shot recoil.
The host no longer triggers dry-fire animations; no-reserve empty movement stays
active. [Evidence](../issues/px9-handgun/README.md#automatic-empty-reload---2026-11-09)
tracks trigger-released auto reload and no-reserve checks. User re-review remains open.

## PX9 held-fire action priority - 2026-11-09

Reload now interrupts PX9 recoil/dry fire and aim transitions; active reloads
retain their shot gate. Held fire yields to aim-in/out before the next shot.
[Evidence](../issues/px9-handgun/README.md#reloadaim-priority-during-held-fire---2026-11-09)
records focused input checks. User feel re-review remains pending.

## PX9 empty-magazine locomotion - 2026-11-09

Empty ammunition no longer overrides moving presentation with fixed idle. Paired
empty walk/run/jump variants keep authored locomotion and locked-open mechanics.
Loaded/empty physics motion checks and 68 handgun checks pass; rendered empty
motion inspected. [Evidence](../issues/px9-handgun/README.md#empty-magazine-locomotion---2026-11-09).
User feel/visual re-review remains open.

## PX9 held-trigger firing - 2026-11-09

PX9 now repeats shots while left mouse is held, with existing recoil and combat
gates. HUD/help text is updated. [Evidence](../issues/px9-handgun/README.md#held-trigger-firing---2026-11-09)
tracks held/released trigger and menu checks; user feel review remains open.

## PX9 running/jumping correction - 2026-11-09

The reproduced apex switch/restart is corrected: airborne state persists until
landing and the authored jump holds its endpoint during long flights. First-person
PX9 base animation keeps root/hips at the authored baseline while legs animate;
this removes torso/camera intersections. Short/long physics flights, continuous
running and 62 handgun checks pass. [Evidence and retained rejected views](../issues/px9-handgun/README.md#runningjumping-correction---2026-11-09)
record the scoped checks. Actual player feel and third-person review remain open.

## PX9 live grip correction — 2026-11-09

The user rejected the first gameplay grip. The live split-arm renderer retained
old hands beside the corrected full mesh; offline PX9 body/arm variants now feed
that renderer, and weapon meshes join its depth pass. The focused regression
fails before and passes after (62 checks); [comparison and evidence](../issues/px9-handgun/README.md#live-first-person-grip-correction--2026-11-09)
retain the rejected screenshot. Player re-review is still required.

## PX9 Eclipse source integration — 2026-11-09

The supplied revision-8 handgun is integrated in the isolated `codex/px9-handgun`
worktree: paired animation/hand-skin adapter, shared catalog/crafting/trader path,
independent native 15-round magazine and existing Kaino pistol/reload recordings.
[Issue and evidence](../issues/px9-handgun/README.md) retain intake, exact checks,
source images and remaining work. Paired presentation, actual temporary-world
combat, native save migration, universal/physical dropping and graphical G input
pass. Both player-runtime DLL variants were rebuilt. Performance checkpoint
64eb3cc7 is preserved; the installed game package is unchanged.

User visual acceptance, third-person qualification, dedicated remaining mechanical
recordings and packaged-build qualification remain open. Their return triggers
and required evidence are recorded in the issue; source checks do not close those
requirements or claim an installed release.

## World/player performance foundation and rolling trace — 2026-11-09

The latest default Frontier expedition was generated unchanged (seed 1703,
generator 29, three settlements/two districts, 51 buildings, 12 lakes). The
[original diagnosis](../issues/runtime-performance/rolling-trace-2026-11-09.md)
is now followed by [implemented fixes and exact evidence](../issues/runtime-performance/foundation-2026-11-09.md).

Native destruction uses revision-checked batched removal and exact binary-baked
debris collision. Actual 64-block batch calls now cost 0.8–2.1 ms; all bodies,
damage, visuals and physics settings are retained. Native water snapshot arrays
share immutable storage and detach on edits, reducing the 1,024-region capture
from 2.7–9.2 ms to 0.25–0.33 ms. Debug/release storage and destructive admission,
actual compound-water reopen, combat, first-person and provider checks pass.

First-person materials prepare behind the loading cover; photograph validation
and parked resource validation run on workers. Matched existing-photo release
fell from 223.6 to 26.6 ms. Built-in zombie loading joins startup dependency
preparation. [Exact binary anatomy geometry](../issues/runtime-performance/anatomy-geometry-2026-11-09.md)
removes a measured 46.603 ms first-use render-mesh readback; the first source
repeat's anatomy stage falls from 57.864 to 2.307 ms, preserving all 12,082
vertices, hit regions and fitted shapes. Debug/release geometry checks and source
combat/rest checks pass. First-use hit-area creation still costs 11.508 ms; scene/admission,
rendering and slow multi-floor pursuit remain open.
Two matching packaged repeats retain zero readback and 2.048–2.118 ms anatomy;
hit-area creation varies 9.628–19.121 ms. Packaged combat/replanning checks and
both save/shutdown runs pass cleanly, but triggered gameplay p99 remains about
32.3 ms and maximum reaches 40.257 ms, mostly draw. No overall pacing/headroom
improvement is claimed for this admission-only correction.

[Combat CPU follow-up](../issues/runtime-performance/combat-cpu-2026-11-13.md)
removes redundant animated hit areas while preserving all native damage regions,
uses exact offline render packets for native skin baking, and restores corpses
without constructing discarded debris. Controlled arm severing falls from 8.605
to 3.852 ms median; combat p99 is still 19.434 ms. Original human process stalls,
remaining frame spikes and sustained 60 FPS headroom remain open; the dedicated
report records reproduction, failed receipts and required follow-up evidence.

[Native query profiling and exact support reuse](../issues/runtime-performance/navigation-query-cache-2026-11-09.md)
identify dense support rays as about 69% of saved-world planning query time.
A bounded 3 MiB cache per navigator preserves every sample and all live movement
guards; all eight fixture route arrays match, while 50.36% of requested rays are
reused and the measured tower search changes from 640 to 404 ticks. Saved-world
outbound planning improves 40.551 → 33.125 seconds, but return planning worsens
46.059 → 50.411 seconds, so full-host latency remains unqualified. Both journeys
pass 13 checks with unchanged source saves. Debug/release physics contracts pass;
global invalidation, hazard cost and planning wall-time tails remain open.
The rolling trace retains each navigation physics tick before a draw, so a later
catch-up tick cannot overwrite an earlier slow pass.
Final packaged replan/response/interior checks pass 14/11/23 assertions; two
world repeats save and shut down cleanly. Their triggered-window p99 remains
33.338/33.251 ms, with GPU means 17.028/16.725 ms, worse than the prior 14.120 ms
sample. Rendering has not received a matched A/B explanation; it remains an
explicit performance regression candidate. These local gameplay samples have
zero support-cache hits, so only the regional fixture establishes reuse benefit.

[Controlled cover-render partition probes](../issues/runtime-performance/cover-render-partitions-2026-11-09.md)
now support excessive 32 m cover-batch shadow submission as a major GPU cost.
The 16 m diagnostic preserves 4,707 instance records and changes GPU phase
medians from 12.143/11.750 to 7.490/7.475 ms; point shadows fall from about
4.3–4.5 to 1.36 ms. An all-full-detail control also saves GPU time. The
prototype alone is not a production fix: it duplicates buffers and nodes.
[Native 16 m draw partitions](../issues/runtime-performance/native-cover-partitions-2026-11-09.md)
now replace that prototype with derived ranges inside unchanged 32 m owners.
The first integrated pair retains all 74,320 instances and lowers arrival GPU
median from 12.456 to 7.459 ms; outdoor matched-pose views fall from about 7.8 to
5.4 ms. Exact snapshots/fades, sparse edits, region replacement and bounded
retirement pass debug/release checks; packaged save/shutdown and inspected
outdoor views pass their scoped checks. Native selection/upload cost increases
during travel and remains a budgeting target. Walking/driving and general visual
acceptance remain open. The legacy 81-cell interaction fixture fails and requires
modernization; its failure has not been relabeled as a passing gameplay gate.
The linked report retains the exact implementation requirements and a separate
97.573 ms draw-dominated stall despite 7.634 ms reported GPU time.
An independent 503 ms idle sample spends 485.5 ms before processing while using
only 31.25 ms of main-thread CPU and 9–15 us planning per catch-up tick. Engine/
OS/presentation wait attribution is still required. Screenshot readback intervals
in the new outdoor harness are explicitly labeled and excluded from gameplay
statistics; their earlier misclassification and raw results remain retained.

[Local navigation invalidation](../issues/runtime-performance/navigation-local-invalidation-2026-11-09.md)
now preserves unrelated complete pursuits and shared graph connections across
bounded geometry edits. Building hosts retain native changed-cell bounds instead
of resetting every actor. The focused detour uses 765 versus 1,299 planning work
units after a local versus global reset, with the same route; repeated edits reuse
the same slots. Rolling traces include invalidation counters, cost and graph
storage. Cold discovery, unbounded model/tree/door-policy resets, broad-edit
pressure and continuous moving-crowd endurance remain open. Reliable old/new
geometry bounds are the prerequisite for making those remaining owner events
local; repeated full-host latency and long edit/travel traces are required to
close them. This is not stable-60-FPS or multiplayer acceptance.
Final source/release invalidation checks pass 30/27 assertions; two DLL comparison
pairs retain all eight paths and physics-query counts. The saved tower passes
13 checks with all 200 source files unchanged, but outbound first planning worsens
31.883 → 39.445 s while return improves 48.883 → 29.975 s. A new 69.363 ms planning
pass and 106.449 ms physics interval require per-physics rolling-trace/CPU-wait
attribution; the coarse journey trace misses the exact expensive pass. Packaged
replan/response/moving-interior checks pass 14/11/23, with inspected captures and
clean scoped shutdowns. Long-duration leak stability remains open.

[Bounded model/door updates](../issues/runtime-performance/navigation-model-invalidation-2026-11-09.md)
now retain old/new model geometry through ordinary edits, history, animated doors
and conditional interaction policy. The actual tower door no longer clears the
global graph twice: global count stays 34 and 862 vertices survive. Source/release
fixtures retain identical paths with 450 versus 1,299 replan work units. The saved
tower passes 13 checks with all 200 files unchanged; outbound contact changes from
126.833 to 86.342 seconds, while return stays about 87.6 seconds. Cold first paths
still take 19.8/29.7 seconds, and variable host timing prevents a universal speedup
claim. Native per-pass thread cycles/quantized CPU time and the 32 slowest journey
samples improve attribution; the former 69 ms planning tail did not recur and
remains unexplained. The new maximum is 4.422 ms, mostly hazard-query wall time.
Source/release collision/history/door contracts and rendered forest continuity
pass without reducing gameplay or visuals. Whole-collection/restore/tree events,
broad-edit pressure, cold frontier latency, normal rendering tails and long-session
leak stability remain open. Reliable geometry bounds, resumable planner work and
repeated full-host traces remain prerequisites; no multiplayer qualification is
claimed. The failed isolated door-content run and repaired test dependencies are
retained in the linked evidence.

The refreshed package passes replan/response/moving-interior checks (14/11/23),
with inspected captures, successful normal gameplay save and clean shutdown.
All 14 native libraries match source. Triggered gameplay windows still have
p99 23.210 ms and maximum 27.710 ms, despite mean GPU time of 8.138 ms. Save capture
reaches 7.682 ms in a long frame. This is an incomplete pacing result, not a new
60-FPS acceptance claim; remaining save-owner, draw and scheduling costs need
separate attribution and repeated traces.

[Native route-water footprints](../issues/runtime-performance/navigation-water-batch-2026-11-09.md)
now evaluate the same bounded hazard samples inside the water owner, removing
repeated Callable crossings without caching water answers. Source/release ABBA
fixtures retain identical complete paths and 989 work units; the selected release
uses 38% fewer thread cycles and 90% less hazard time. Both provider modes pass
14 actual tower checks with all 200 save files unchanged. Total hazard time falls
1.147→0.188 seconds; first paths change 32.636→15.603 s outbound and 48.338→40.609 s
return. Host timing varies, and these latencies still require fewer search
candidates or prepared connectivity with physical validation. A failed fixture
setup and an overwritten test control remain retained; observed counters now
enforce the selected mode. A 14.221 ms zero-work planner interval with very few
thread cycles calls for CSwitch/ReadyThread attribution; no scheduler trace has
yet established its cause. Starting the owned Windows `CPU.Light` capture fails
under the current system profiling policy (`0xc5585011`); no recording is active.
`water_cut_cells` fails the same six assertions with
the previous and candidate DLLs. Reconcile its legacy quantity/head/migration
contract before changing that water behavior; this remains an unresolved gate,
not a pass or a newly introduced footprint regression. Sustained frame time,
rendering, saves, destruction/crowd scale and leak endurance remain open.
The installed package passes replan (14), response (11), furnished moving pursuit
(23), and two clean save/shutdown traces with matching 14 native DLLs. Inspected
room/arrival captures show no scoped visual reduction. Triggered gameplay p99 is
25.393/25.053 ms with maxima 34.446/36.094 ms, worse than the prior single-run
23.210/27.710 ms checkpoint; this is explicitly not a pacing improvement. Those
largest frames have only 19/32 us navigation planning, alongside save capture,
physics and long draw intervals. Attribute those owners and waits before closing
the tail-regression concern; GPU averages near 7.9 ms alone cannot qualify 60 FPS.

[Frame-phase thread-work counters](../issues/runtime-performance/phase-work-2026-11-09.md)
now separate draw and physics CPU work from wall intervals without comparing
different threads or treating unavailable counters as zero work. Focused checks,
2,091 balanced captured rows, and packaged recorder-on/off save/shutdown pass.
The new evidence distinguishes a 29.210 ms draw interval with 20.979 million
thread cycles from a 12.229 ms physics interval with 30.472 million cycles; exact
wait owners and unmeasured physics callbacks still need attribution. Recorder-off
gameplay retains >32 ms frames and about 15 ms GPU cost. Device telemetry reports
active software power and thermal limits during that control, on AC with battery
saver off. This is an observed machine-level contributor, not an explanation for
every historical stall or a reason to waive code costs. Future comparisons must
retain clocks/limiting state, and physics-body/animation, save and render costs
remain prerequisites for a headroom claim. Both arrival captures were inspected;
the latest matching package and all failed/unqualified gates are linked above.

[Native structures save capture](../issues/runtime-performance/structures-save-capture-2026-11-09.md)
now moves canonical encoding/hash work to the existing ordered worker. Exact
full/partial data, admission, queued edits, rejected saves and shutdown checks
pass in source/release. Two packaged captures fall to 0.782/0.790 ms from observed
legacy costs of 7.068–11.572 ms; frozen buffers release after encoding. Four
packaged save/shutdowns exit without leak diagnostics and inspected arrival views
match. This does not establish frame-time nonregression: repeated gameplay p99
still varies up to 38.101 ms, and the final legacy control overlaps another
checkout's import. A 702.654 ms control stall is mostly time before process;
another sample has 22.080 ms physics and 19.862 ms draw intervals. Broad
physics/render attribution and waits take priority over further pursuit-only
optimization. Close the remaining pacing gate with uncontended traversal/save
repeats and clock/host telemetry; close memory stability with sustained workloads.
Native freeze remains O(resident data), with a 128 MiB pending-copy cap excluding
encoder temporaries. Return to copy-on-write/delta storage when scale/backlog
exposes that cost. Existing failing water/interaction gates remain open.

[Native building occlusion](../issues/runtime-performance/block-occlusion-2026-11-09.md)
addresses whole-world rendering: source indoor rendering CPU medians fall from
about 5.6 to 2.6 ms using exact opaque block geometry, with 24 native debug,
release and rendered checks passing. Count, input bytes and publications are
bounded; measured steps can exceed the soft 0.5 ms gate (about 2.1 ms observed).
Outdoor CPU overhead is a remaining tradeoff and requires repeated traversal
evidence. An alleged boulder size change was a visual-reading error, corrected
against the original PNG pixels; no boulder workaround was added. The first
indoor save maximum included diagnostic screenshot readback; the probe boundary
is corrected without explaining away unrelated historical waits. The matching
installed package now passes three save/shutdown runs; inspected indoor CPU
medians improve about 5.2 to 2.7 ms. Capped/uncapped open-view CPU overhead of
0.18–0.26 ms remains a regression candidate requiring policy refinement or wider
controlled evidence. Uncapped sweep median/p99/max is 7.647/17.792/34.616 ms;
another 26.795 ms settled frame has no physics callback and a 25.272 ms draw
interval. Investigate world/player processing and render/engine scheduling,
without assigning all tails to zombie planning. Dense destruction, continuous
traversal and sustained memory checks remain prerequisites for the broader gate.

[Render-stage attribution](../issues/runtime-performance/render-stage-attribution-2026-11-09.md)
now records shared render setup and optionally reads bounded CPU marker gaps.
Device results arrive late: offline association uses absolute timestamps inside
retained draw intervals instead of assuming a device counter is the current
gameplay frame. A 9.409 ms ordinary-view gap is localized to 3D scene setup, but
other >20 ms draw intervals have only about 0.3 ms shared setup. A profiled
224 ms before-process pause remains unexplained. This is source diagnostic
progress, not an FPS fix. Source checks and the matching installed availability/
save/shutdown validation now pass; all 14 packaged DLLs match source and four
installed captures were inspected. The earlier active-session wait is closed.
Next isolate
render-list/instance preparation and native world work, alongside the open-view
occlusion overhead; preserve all broader destruction/memory/navigation gates.

The ordinary-control follow-up also confirms non-navigation travel work:
native cover selection p99/max is 2.092/2.881 ms, and synchronous surface-result
handling p99/max is 1.988/2.833 ms across all 535 sweep frames. Publication is
nested in the receive stage; these are not additive budgets. Source review finds
simultaneous selection across cover collections and whole-reply soft-budget
overshoot as concrete investigation targets, while native block horizon,
residency and collision costs remain unattributed. Resume controlled source and
installed comparisons after the active interactive session ends, preserving
draw membership/fade continuity, collisions, destruction and save identity.
This offline evidence is not a new optimization or FPS/nonregression claim.

The first selection change (`83554b22`) replaces temporary per-page membership
trees with sorted arrays while preserving nearest-first admission and budgets.
Debug and release each pass 235 placement and 28 rendered partition checks; the
debug shadow fixture passes seven. One clean source pair changes active-selection
median 2.058→1.699 ms and sweep p99 22.346→18.641 ms. The first contended sample is
excluded; all six clean-pair outdoor images were inspected. Indexed authoritative
cover counts match at 81,497, but final render residency differs by 61 records;
arrival p99 slightly worsens. General performance nonregression is still open.
The matching 556,869,136-byte PCK (`a856edb0232bfb150fb66fc4d6edb59626e194f79ce07efc64717906324661b6`)
passes installed detailed-marker availability/save/shutdown with 14 matching
DLLs and no error/leak diagnostics. Peak private/GPU allocation is 4.043/1.551 GB.
Two other engine jobs overlap that diagnostic run; installed pacing is not
qualified. This closes functional installation, not long-session memory or
stable-60-FPS acceptance.
A new-build arrival frame remains 29.868 ms with only 0.005 ms native cover work;
return to native world callbacks and render costs. Wider traversal, dense
destruction, pursuit and the known water/interaction failures remain open.

[Native world callback attribution](../issues/runtime-performance/native-world-process-2026-11-09.md)
is source-verified with 53 recorder checks in each native variant, 65 headless
debug/68 rendered release model checks, 36 light checks and six analyzer tests.
The integrated run found and fixed a late-created block-owner tracing defect;
all three providers now have 6,061 current gameplay samples. Save/shutdown pass
without error/leak diagnostics, and eight source images were inspected. In a
34.638 ms frame, block/model/light callbacks total 0.056 ms, while physics is
10.806 ms; terrain collision attachment also reaches 2.182 ms in a selected
frame. This contended functional run is not an FPS baseline or an attribution of
all physics to zombies. Return to terrain publication, physics and render costs.
The authorized pistol/player merge is now exported after refreshing its startup
dependency index. All 14 native DLLs match; bake output identities are unchanged.
The installed required-profile/save/shutdown gate passes with 5,226 current
gameplay samples for each provider, and a recorder-off save/shutdown control
passes. No competing engine/compiler was observed in either run's one-second
samples. Recorder-off outdoor p99/max remains 17.169/27.356 ms. All eight installed
views were inspected. The recorder callback median is 0.291 ms, but larger
whole-frame and GPU differences prevent isolating total overhead from this one
sequential pair. That qualification and long-session memory remain open.
[Actual terrain collision publication](../issues/runtime-performance/terrain-collision-publication-2026-11-09.md)
now extends the earlier resource-only fixture with live-body attachment. Its
144 checks pass on 2,356 unchanged triangles. With the current 1024-piece limit,
median cold setup/attachment is 0.086/1.358 ms; live-reused attachment is 0.029 ms.
Smaller pieces reduce the largest individual unit but increase total work;
deferred admission concentrates cooking into a larger final operation. The
user's interactive playtest overlaps that microbenchmark. The subsequent four
default-world runs have no competing engine/compiler observed and pass startup,
configuration, save and shutdown without leak diagnostics. Typical attachments
shrink at 512, but no consistent frame benefit is established and more shapes
remain resident. Shared-section triangle hashes match in every pair, while final
resident sets differ. Eight inspected views show no obvious missing assets.
The 1024/512/512/1024 comparison rejects a production size change. The final
default sweep still reaches 25.081 ms with terrain staging below 0.139 ms;
return to broader physics and rendering/draw waits, not repeated size tuning.
The linked evidence retains host/GPU variation and all frame distributions.
Walking/slope/mining/cave/boundary, atomic-readiness, cancellation and recovery
gates remain prerequisites for any future collision publication redesign; they
were not run for this rejected candidate. Identical triangles alone do not
establish unchanged contact behavior or 60 FPS. Endurance remains unqualified.

[Unchanged shadow submissions](../issues/runtime-performance/shadow-updates-2026-11-09.md)
are now skipped in native retained-page selection and repeated policy updates.
The pinned engine queued renderer work even when the requested state was already
set. Nearby candidate/old/candidate controls reduce selected-frame draw median
from 13.890 to 6.449/5.311 ms; outdoor p99 is 24.408 ms old versus 22.353/21.080 ms
candidate. These are small live-world samples with varying residency/hardware;
arrival maxima and settled tails do not establish general nonregression. No
shadow distance, geometry, density or simulation setting was reduced. Both native
variants pass 12 shadow-boundary and 28 rendered-partition checks. The recorder
now separates scene physics callbacks from the following engine/queue/sync gap,
with 59 recorder checks per variant and seven analyzer tests. Both installed
save/shutdown controls pass without leak diagnostics; all 2,980 physics segments
close, and fourteen native DLLs match source. Sixteen source/package views were
inspected without obvious missing assets or shadows. The recorder-off package
still has outdoor p99/max 18.258/24.696 ms; GPU clocks change substantially between
on/off runs, preventing isolation of total observer overhead. Memory endurance
remains unqualified. Next work must attribute residual draw waits and physics
callbacks with these boundaries, then repeat normal recorder-off controls and
the existing destruction/pursuit/long-session gates. Scoped improvement is not
stable-60-FPS acceptance or approval of the rejected district layout.

[Local destruction owner queries](../issues/runtime-performance/destruction-owner-bounds-2026-11-09.md)
replace synchronous forest/boulder scans with a derived native bounds index.
Same-package callback medians fall from 1.036/0.852 ms to 0.011/0.012 ms, retaining
exact 3D forest coverage, horizontal boulder padding, insertion order, conservative
unknown bounds and the old scan fallback. Thirteen native/adapter checks and eleven
isolated release checks pass. The default-world three-barrel fixture removes the
expected 102 blocks, preserves edge durability, reaches all 96 debris bodies and
retires them normally. Collapse is explicitly excluded and remains required.
The new unprepared-combat fixture leak was fixed by the parallel firearm commit
`e69d8d57`; its 25-check destruction regression exits cleanly. Initial VSync drift
and observer-setup contamination are retained and excluded from whole-frame claims.
Pacing is now checked continuously and setup drains before gameplay measurements.
The final installed recorder-on/off chain maxima are 16.795/17.227 ms, but ordinary
arrival/settled phases still reach 29–33 ms. Both save/shutdown controls are clean;
peak private commit is 4.049/3.899 GiB, leaving memory endurance unqualified.
Return to residual terrain staging/atomic publication, physics work and draw waits
using recorder-on/off captures; close with comparable pacing, normal player travel,
collapse/water-boundary recovery and endurance evidence. Callback improvement and
short cleanup checks do not establish whole-world nonregression or memory stability.

[A source-only terrain scheduling correction](../issues/runtime-performance/terrain-publication-budget-2026-11-09.md)
now checks the build boundary before final atomic publication. A recorded 10.120 ms
staging frame contained 5.072 ms of final publication after preparation already
exceeded the 2.5 ms slice. The new real-mesh/collider regression fails six assertions
on old source and passes all 50 on the correction; coverage and edit recovery pass.
An overrun retains the old complete surface until the next available slice; an
ample-budget batch keeps same-call publication. This may add one process frame of
edit latency and is not yet exported. Return when user gameplay is closed and a
clean test/export window is available: compare populated destruction and travel,
vegetation edits, visual/collider continuity, edit latency, save/shutdown and frame
tails. Preserve the unrelated uncommitted pistol-audio trial. Functional atomicity
does not close rendering, frame-time, player responsiveness or endurance acceptance.

Stable 60 FPS with headroom is NOT established. Earlier combined traces include
a 91.4 ms gameplay frame and ~15 ms root GPU work; the native cover correction
improves sampled GPU headroom but leaves frame tails and waits. Rendering costs,
physics/draw tails, staged zombie admission, native regional route connectivity,
other save owners, first-ever photograph readback, dense barrel/collapse chains
and long-session/weak-hardware qualification are continuation requirements.
The linked table states each prerequisite and closing evidence. These are not
silently deferred as completed work; multiplayer authority, replication and
population-scale latency remain separate unimplemented requirements.

The [rolling recorder](FRAME_TRACE.md) remains opt-in during normal gameplay.
The prior audio export blocker is repaired using unchanged raw assets and
PCK-compatible reads; exports pass with fourteen matching native DLLs. Exact
source/package checks and remaining lifecycle caveats are tracked in the linked
implementation report. The earlier installed run's three anonymous ObjectDB
leaks prompted allocation-ID tracing. An orphaned NativeBlockMapRegion was
identified; immutable native survey payloads now cross workers, with engine
wrappers created by the consuming thread. Three source repeats exited cleanly,
but the first refreshed packaged run still leaked one object. Out-of-order
consumption then reproduced 48 surviving wrappers out of 80: the pinned binding's
Dictionary move assignment leaks its previous reference during queue erasure.
All fourteen native DLLs now use a source-hash-verified repair of that binding
translation unit, with original MIT notices and SDK version retained. The same
test has zero survivors in debug/release; four serial packaged enter/save/turn/exit
runs are clean. The reproduced leak is closed; endurance and other lifetime
defects remain unqualified. Earlier failures remain visible.

The furnished-tower failure is corrected by probing individual legal risers in
travel order, retaining the same geometry/safety/budget constraints. Its full
18-check fixture and 13-check saved tower round trip pass, including recovery from
live capsule-clearance rejection while preserving conditional door attacks.
Cold planning still takes about 18 seconds in the fixture and 35–45 seconds in
the full host. The
same-view light comparison preserves visuals and finds no material GPU win from
avoiding redundant setters: point-light shadows still cost about 4–5 ms. The
latest isolated source trace catches a 70.435 ms gameplay frame, mostly in the
draw interval, without new pipelines or substantial zombie work. Short clean
functional runs do not close rendering headroom, pursuit latency or later stalls.
The final longer ordinary-output packaged control still has p99 27.096 ms and
36.532 ms maximum in triggered gameplay windows, with mean root GPU work 14.665 ms.
A profiled run also captures an unexplained 480.259 ms interval mostly before
game processing (coarse main-thread CPU 31.25 ms); it does not recur in the
ordinary-output control. Keep that attribution open. First zombie anatomy setup
still costs 51–60 ms. The legacy unfinished-lake shutdown/ID-reuse assertions
fail equally with the pre-repair and repaired native binaries; they remain open.

## Frame-rate diagnostic playtest — 2026-11-09

Current-source scripted 1080p walking/sprinting/jumping/mining reproduces uneven
60 FPS pacing: movement p99 21.70 / 23.10 / 22.25 ms; capped maximum 48.08 ms.
Both functional runs pass and both performance evaluations fail. An uncapped
diagnostic improves movement but retains a 68.10 ms early-idle outlier requiring
post-setup warmup/repetition. No runtime, graphics, cap or power changes installed.
The [diagnostic report](../issues/runtime-performance/playtest-2026-11-09.md)
separates rendering/presentation waits, shader/contact setup, terrain/collision/
cover publication and NPC costs, with committed summaries and local raw traces.

Remaining: arbitrary-session rolling capture and missing stage attribution,
foreground matched scheduling/presentation traces, dense/cave/combat/driving/
save/load/endurance and weaker-hardware qualification. Deferred from this initial
diagnosis because the root wait and workload coverage are not established. Resume
with event-correlated hitches and matched tail/headroom evidence; functional
success, mean 60 FPS and non-recurrence do not close the performance requirement.

## Zombie recalculation pauses — 2026-11-05

The player reports long delays while zombies recalculate and act. A new regression
reproduces stopping on moving-goal replacement and navigation deactivation during
hit reactions. External navigation now retains only the next validated waypoint
from its prior complete path, plans from that fixed join, and waits there if the
replacement is not finished. No partial new route is traversed. Live movement,
collision/readiness, edit/profile/water/exclusion invalidation and a one-second
blocked-continuation limit remain mandatory. Hit/action animation still owns the
body while planning remains active. Work/node/query/deadline limits are unchanged.

Source continuation/retaliation, crowded moving goals, furnished pursuit and
commitment checks pass; final source/package receipts are tracked in
[the existing zombie issue](../issues/zombie-aggression/README.md). Player review
remains open. This corrects repeated refresh pauses, not the separately open cold
multi-flight tower search. Return on remaining slow first routes with timing,
query/goal, body progress and readiness evidence; the historical 10–17 s cold
cases and tower failure remain unqualified.

## World photograph availability — 2026-11-05

Recent worlds can have empty `.preview` folders because optional three-view
photography no longer blocks generation. The resource-loading cover also omitted
existing photographs until gameplay initialization. The follow-up assigns the
selected world's image to that early cover and shares image discovery between
browser thumbnails and loading (`north`, `road`, `market`, then `arrival`).

Normal writable play now captures one clean arrival frame after readiness when
no photograph exists. It waits for entry/waking and modal dialogs, preserves existing pictures,
and encodes PNG off-thread after a successful save; temporary/read-only worlds
are excluded. This adds no destination traversal or world-generation photo stage.
A world with no image still cannot show a real photograph on its first opening;
the next visit can use the new frame. Player review and weak-hardware timing
remain separate. [Checks, images and remaining work](../issues/world-photograph-availability/README.md).

Visual summaries and comparison images: [issue tracker](../issues/README.md).

## Modular world UI sets — 2026-11-05

World screens now resolve presentation through discoverable set manifests. The
Classic browser is extracted from its controller and is itself previewable using
the actual view modules. The UI studio lists five preserved references, supports
isolated reference/live previews, explicit activation and persistent selection,
and restores Classic when an active module is removed/invalid. The game resolves
browser, creation, shared generation/Last World and gameplay loading adapters.
World state, native jobs, measured progress and cancellation stay with their
existing owners. Adding a folder/manifest requires no registry dispatch edit.

The player rejected palette-only activation as looking unchanged. Activation
now opens the chosen world screens immediately. Survey/Planet have distinct live
library compositions, a survey beside actual recipe controls, and measured loading
footers/rails; Diorama/Campfire have their own live loading compositions and inherit
Classic browser/forms. Diagnostics start collapsed and expand through F1/ribbon.
The preserved sample references remain intact. Live adaptations deliberately use
real ItemList/form controls and current coordinator stages, rather than inventing
the reference's sample metadata/stages. Pixel-identical art approval remains open.

User chose world screens first, so HUD/inventory/menu migration is excluded.
Source/package receipts, rejected palette-only comparisons and new images are in
[the UI issue](../issues/modular-world-ui/README.md). Revisit on missing/invalid
plugins, preview actions touching live state or broken world transitions. Require
actual activation clicks plus normal open/save/reopen/cancel/loading checks.
Player visual review remains separate from those engineering checks.

## Last World startup presentation — 2026-11-04

The Last World route now presents loading before its asynchronous save scan,
then retains the same cover into game-resource loading. Empty/missing/error
cases reveal the browser; the startup request is consumed once. Source and
executable presentation checks pass 11 each. [Evidence and remaining review](../issues/last-world-startup/README.md).
User desktop/Steam visual confirmation remains open. Revisit on a visible browser
frame with first-frame captures and exact launch arguments/source-PCK identity.
The nine generator-policy and two preview assertions reproduced on the pre-change
browser remain failed outside this fix; update those contracts before claiming
the whole browser suite passes. Catalog/load-time performance is not newly qualified.

## Zombie gait continuity — 2026-11-04

Relaxed/alert walk changes now retain their shared foot phase. Short native
waypoint handoffs stop motion while retaining the gait pose; waits longer than
0.25 seconds return to idle. Authored loop seams were already continuous.
[Reproduction, verification and remaining player review](../issues/zombie-gait-continuity/README.md).
Revisit if the reported world still shows resets: capture clip/cursor, awareness
and route transitions around the event, then extend the real-body regression.
Terrain foot IK, dense mine crowding and animation art approval remain separate.

## Larger-building residents — 2026-11-05

New worlds now assign three persistent sleepers to large two-storey houses,
town halls, schools, warehouses, police, medical and research buildings; factories
and apartments receive four. The smaller church keeps ten. See the December 13
update for Saint Brigid Cathedral. The starting sanctuary remains.
New encounters apply only to new worlds. No load-time registration or saved
building retrofit is added. Stable authored identities preserve injury, waking and
death across retirement/save/reload, with no refill loop.

Groups use the existing sixteen-body encounter ceiling; ordinary surface pools
remain six. Near hidden authored residents can be admitted behind complete opaque
cover, and far unseen idle/sleeping residents can retire to make room. Perception,
route, collider and memory caps are unchanged. Source physical checks cover every
new type/four rotations; normal browser generation and fresh-process persistence
are checked. See [the building population issue](../issues/building-zombie-population/README.md)
for exact source/package receipts, earlier failures and pending user review.
Broader crowd performance and existing cross-floor AI limitations remain open;
return on visible spawn-in, missing groups or a cleared building refilling.

## Zombie sustained response and sleeper ambushes — 2026-11-05

The user rejected the route-only follow-up as well and requested a full engagement
rework. Navigation/search failure no longer clears motivation or starts an ignore-
player cooldown. Explicit bounded tactical recovery chooses a validated current-
storey destination after stalled progress; fresh sight does not cancel that action
every probe. Search retries preserve evidence, and finite unseen memory still
permits escape. Awake close sight covers six metres with actual occlusion; sleeper
caution remains directional. A 1.8-second stagger retrigger cooldown allows
retaliation while repeated blows still damage anatomy. Waiting bodies turn toward
their goal. Source/executable commitment, physical recovery and repeated-hit tests
pass, alongside existing safety/navigation/contact checks. Current evidence and
remaining player review are linked in the issue; earlier scoped success did not
satisfy the user's playtest.

Further playtest still rejects standing behavior, including hit reaction followed
by standing. The exact live event remains open. An isolated clone of the user's
actual sleeper-houses save confirms active actors waiting in regional planning;
a nearby saved resident can already attack, so that close test is not a full
reproduction. Follow-up corrections match the route radius to the actual 0.24 m
body and validate complete regional straight corridors before graph expansion.
A physical narrow-aisle retaliation and an open elevated route pass; the latter
uses three updates versus baseline 38. No partial/failed route authorizes motion.
Actual-hit diagnostics retain six seconds of gates/body/awareness/routes locally;
inspect that receipt if standing returns. See current response evidence in the
existing issue. Cross-building/tower-stair queries still need bounded complete
journeys; passing close cases must not close the user's repeated report.

Repeated playtest rejection led to a broader rework. Moving-player target updates
were restarting unfinished searches; ten separate local obstacle searches also
repeated the same expensive collision probes. Searches now finish before queued
retargeting, and obstacle paths share the existing regional graph early. The
same acquired-target wall fixture improves from 0/10 moving to 10/10 with contact.
Direct corridors remain local; geometry guards and planning/node caps remain.

Recognition is faster, confirmed sight renews interest, brief occlusion retains
the last clue, and audible updates/investigation/search maintain pressure.
Rotating overdue perception gives all 16 residents service at 20 Hz with the same
two-probe cap. Directional sleeper caution, faster guarded rise, stronger chase
and retaliation replace the earlier weaker tuning; finite unseen/search/blocked
expiry still permits escape. Fly no longer freezes the entire zombie host.

Normal-perception moving-player tests pass in actual furnished rooms and the
owned ten-sleeper mine station: all ten move and six attack while the player
travels 5.15 m. The executable repeat has ten moving/seven attacking and 3.43 m
of player travel. Source and packaged results, prior failures and exact scope are in
[the existing issue](../issues/zombie-aggression/README.md).

Player balance/animation review, arbitrary doorway crowding, distant streaming
and whole-world performance remain open. The broader regional tower-stair query
times out separately; its current/baseline comparison is retained in the issue.
Resume with frontier/storey evidence and an actual bounded multi-flight journey.
Revisit any standing resident with gate/intent/route/motion-rejection traces;
passing scoped encounters does not override further playtest feedback.

## Steam installation consistency - 2026-11-04

[Installation issue](../issues/steam-installation/README.md): the first discovery
fix (`cb73d62b`) was too narrow. Last World/artwork remained optional, desktop
creation rediscovered Steam/account and could silently fall back to the executable,
and diagnostics were split across three files. The default now installs both Steam
entries/artwork/Steam-routed desktop links, as one verified transaction. Account
selection is shared; first-time non-Steam accounts are supported. Re-reading after
shutdown preserves Steam's final changes to unrelated entries. Native desktop
launch requires an explicit option; failed registration cannot report success.

All diagnostics now share `steam/logs/install.log`, including bootstrap/import
failures, both output streams, traceback, actual exit code and installer hash.
Legacy GUI/history logs are preserved inside it then removed. The window's Copy
log action provides the current/latest run for pasting. Original AI-assisted tool
and regression changes use the repository's 0BSD code policy; no third-party code,
assets or dependencies were imported.

Verification: Windows regression fixtures write/read actual VDF, artwork and Shell
links, cover first install, repair, active/recent account selection, no-space paths,
shutdown-time merge, one restart, idempotence and complete logs. A real default
installer run here verified both live Steam entries and both desktop Steam URLs;
its existing registration needed no restart. A separate real shutdown/write/restart
then verified that both entries and both desktop URLs survived Steam's reload
(exit 0). The actual Tk widgets build with Copy log and preserve failure details.
All **62 Python tests pass**, including **34 Steam regressions**. The log folder
contains one file; precise remaining scope is retained in the issue.

Second-computer entry/link installation is verified: the user's 2026-11-04 no-argument
windowed run discovered standard-folder Godot from a system32 working directory,
installed/verified both entries after one Steam restart, copied ten artwork files
and verified both desktop Steam URLs, with result code 0. User response: "Seems
alright". The issue records the supplied installer hash and scope of this evidence.

Artwork visibility is reopened by the user's subsequent report: the successful
copy log did not show actual Steam appearance. User limited the follow-up to
artwork. Confirmed bugs were swapped portrait/wide filenames and copying images
after Steam restarted. The correction applies the proper `p.png`/`.png` slots
inside the closed-Steam transaction, refreshes artwork even with unchanged
shortcuts, and checks bytes/dimensions after restart. Original artwork is unchanged;
metadata work is excluded. Regression and live evidence are retained in the issue.
The updated suite passes **70 tests / 42 Steam regressions**, source artwork
freshness passes, and a real repair/restart checks all ten corrected files after
reload. This is stored-file/startup-order evidence, not Steam UI acceptance.
The subsequent second-computer no-restart log still identifies the older installer
hash and reversed capsule names. Published `master` was checked at `ed48a69e`;
a byte-verified runtime update bundle was prepared. Reinstalling the old files does
not apply the fix. Confirm the updated runtime/hash before further appearance
diagnosis; details and both source hashes are retained in the installation issue.

Browse Local Files was subsequently reported to do nothing. The installer's
quote-wrapped StartDir differed from the installed Steam client's own directory
picker representation; both local target folders exist. StartDir now uses a plain
directory path, with repair/exists/log checks and regressions. Actual Windows
Steam menu behavior remains unverified; record the field/client build if it still
fails. See the installation issue for the local client-code inspection and limits.
Validation passes **73 Python tests / 45 Steam regressions** and a real repair/
restart retaining plain Start In fields for both entries. Both folders, artwork
files and desktop URLs verify after reload; the Steam menu action remains open.

Remaining: exported-build discovery still retains the inherited executable-only
copy; separate PCK/native companion deployment is not implemented or validated.
Steam artwork appearance, non-Windows installation and game launch/Last World
reopen on the user's second computer remain unverified. Return on the artwork
repair/user visual review, packaged distribution or launch feedback;
close with complete companion deployment/successful launch of both entries, and
confirmed Last World reopen. The installed editor route is the
verified source-checkout path. See [installer instructions](../steam/README.md).

## Held-item G drop standard - 2026-11-04

Original-size option installed: **ESC → Player → Original-size dropped items**
defaults on and persists globally. Six tool drops retain authored held dimensions;
off restores compact size, including existing drops. Native render transforms,
physics boxes, placement/readiness and targeting share the same layout; canonical
save coordinates and metadata remain intact. Final actual-executable/PCK checks
pass 28 size/save/physics, 32 input/option and 15 model assertions; source 77
physical and 440 universal checks pass. Both native builds and export gates pass,
PCK `8a8f3b69`, 14 matching libraries. Evidence and inspected package captures are
in the [item-drop issue](../issues/item-dropping/README.md).

Targeting timing remains **open**, superseding the historical pressure pass below.
Latest size-aware p95 values are 1,012 / 1,018 / 940 / 210 microseconds against
the unchanged 500-microsecond goal. Correctness, invalidation, occlusion and native
work bounds pass; a bounded query cache has not closed the timing gate. Further
optimization is deferred from the size option; return before claiming performance
qualification or when profiling/feedback identifies pickup overhead. Closing
requires all pressure cases below the existing threshold plus moving-ray world
checks. Failed runs, precise limits and reproduction are retained in the issue.
User visual acceptance and wider upright-body endurance remain pending.

Current-model correction installed: old separate pickaxe/hatchet drop assets
survived an icon-only refresh. They now preserve the current held tool geometry,
wood/metal material properties and normal detail, still in one surface and the
existing 35 cm size. Separate headless drop-bake receipts are checked at launch
and export even when icons are current; a stale-output repair is verified.
Source/package model comparisons each pass 15 checks; actual executable G/option
checks 26, physical checks 77 and universal item checks 440 pass. PCK `6f7a6730`,
14 matching native libraries. Agent inspected the old/current-held/new-world
comparison in the [item-drop issue](../issues/item-dropping/README.md). User visual
approval remains pending; a running game must restart to replace cached meshes.

Physical-drop follow-up installed: **ESC → Player → Physical item drops** is
optional and enabled by default. One native 64-proxy engine pool adds gravity,
forward impulse, collision, bounce and sleeping; off preserves static placement
for new drops. Position/motion and metadata save together; pause/unready areas
freeze integration, collection retires bodies, and old saves use empty motion
state. Source and actual-executable/PCK checks each pass 77 physics / 26 input
assertions; disk state passes 15 and universal items 440. Both native builds and
export gates pass. PCK `b4bf1931`, 14 matching libraries. Upright 34 cm proxies do
not tumble; sleeping-proxy retirement and unqualified large-population costs are
explicit in the linked issue. Player visual/motion acceptance remains pending.

[Item-dropping issue](../issues/item-dropping/README.md): G drops one held item
only during active gameplay. Inventory selections, menus, text entry and developer
tools cannot invoke it. Every current/future registered inventory item inherits
native metadata-preserving drop/recollection and save support; new items without
ground art use one shared bounded parcel batch. Legacy drops keep their identities.
Source checks pass: 440 universal assertions, 21 actual-world input assertions,
13 disk autosave/reopen assertions and inventory/transfer/label/setup regressions.
The final 42-batch pressure check passes the existing 0.5 ms p95 threshold; earlier
failures remain linked. Actual executable/PCK verification of the gameplay-only
scope also passes all 21 assertions, with no errors/leaks or sampled resource
violations; installed PCK `55344a34`, 14 matching native libraries. Agent inspected
the final capture. Player visual review remains separate.

## Windowed mode across stages - 2026-11-04

[Windowed-mode issue](../issues/windowed-mode/README.md): the persistent host owns
the graphics choice and F11 across browser, generation/loading, gameplay, dialogs
and returns. Boot and normal launch paths no longer force fullscreen before the
saved preference can apply. Source and actual-executable/PCK transitions each pass 22 assertions with zero
violations across 1,515/1,464 observed frames; repeated mode cycles and ten launcher
checks pass. Source/pack fresh starts have 241/239 decorated native-window samples
and zero undecorated samples. Export gates pass; installed PCK `b2cf4535`, 14
matching DLLs. Agent image inspection passes; user desktop review remains.
Follow-up: the user rejected always-windowed boot before entering fullscreen.
Godot now reads the saved display mode before native window/splash creation,
using `user://graphics.cfg` as its project-settings override. Native boot keys
and runtime preference share one save; absent settings default to fullscreen.
Source startup checks pass in windowed/fullscreen/default cases with zero
mismatches across 576/451/414 native samples; six migration checks and graphical
mode cycles pass. Packaged startup also passes with 598/436/400 native samples,
zero wrong-mode samples, installed PCK `48751295` and 14 matching DLLs. Both modes
are inspected; user desktop review remains separate. Legacy files
migrate once; the browser launcher's headless check runs before its visible window.
The retained first run also exposed the existing derived-cache `include_hidden`
API error; the focused presentation fixture disables caching, leaving that
compatibility issue open for a normal cached reproduction and correction.

## Trader rifle handoff and empty-trigger reload - 2026-11-03

Installed usability follow-up: [Ranger issue](../issues/ranger-assault-rifle/README.md).
The first successful trader gift selects the newly added rifle using ordinary
toolbelt moves/swaps, preserving displaced tools even with a full belt. Empty
fire starts the existing matching-ammunition reload; R remains available.
Targeted source 27 and installed 28 checks pass. Exact broad combat/save results,
retained harness failures and package identities are recorded with that issue.
No new assets, native rebuild or player-save migration was required.

## Breakable room-light props - 2026-11-03

Installed / scoped checks: [house-light issue](../issues/house-lights/README.md).
User clarified GLB light objects, including the freestanding fireplace, rather
than block assemblies. New original lamp/torch/fireplace GLBs reuse native model
collision, health, salvage and saves. Existing grid, house geometry and saves are
unchanged. A native four-light pool and GPU flame surfaces replace per-prop nodes
or script ticks. Native room survey plus generation-only support/occupancy checks
published 203 props in 203 default-seed-1703 detected rooms, with no skipped sites.
32 native checks, source and package 27/14 generation/destruction/salvage/reopen,
and 16 strict old-save checks pass. PCK 5b54b611, 14 matching DLLs; both native
targets rebuilt. GLBs remain editable source, with checksum-labelled offline
baked mesh/LOD resources to avoid Godot's exported GLB remapping and runtime import.
203 props publish in 60.411 ms; package off/on p95 16.860/16.732 ms is only a short
capped offscreen sample, not GPU headroom. Current images and rejected first art
are retained; user art review remains. Earlier admission, export and strict-cleanup
failures stay explicit. Broad authored-room/entrance/NPC coverage and long/focused GPU/FPS
tests remain open; the larger expansion goal is not complete.

## Indoor generated vehicle parking - 2026-11-03

Installed / scoped checks: [parking issue and evidence](../issues/building-parking/README.md).
New-world C1 garage and W1 warehouse parking uses bounded generation-time native
block/model occupancy and support queries, pedestrian/departure clearance, public
approach separation, encounter/quest reservations and the existing native fleet.
No approved building geometry or existing save is rewritten. The new-world C1
sleeper anchor moves from the garage drive lane into a supported furnished room.
All four rotations pass 93 parking and 80 actual sleeping/waking collision checks.
Packaged default generation passes 34 walking/entry/exit/drive-out/save checks;
fresh package/source reopening pass 12 each. Positions, IDs and module state are
exact; quaternion basis roundtrip tolerance is explicit, not byte equality.
Installed PCK d218c056, 14 matching DLLs, no new native build. Inspected images and
failed trials are retained. Three-candidate parking work took 9.188 ms; short
offscreen departures p95 17.219/17.063 ms do not establish general headroom.
Broad seeds, populated street journeys and foreground performance remain open;
this milestone does not close the larger expansion contract.

## Quiet notices, town salvage and trading - 2026-11-03

Installed: routine actions no longer animate centre toolbelt notices; explicit
buff and quest changes remain. Four original salvage items have icons, batched
drops, recycling and finite trade prices. New unlocked generated chests receive
modest supplies. A bounded one-time pass upgrades empty existing town storage,
preserving nonempty contents and preventing marked-chest refills; paging retains
the original identity bound. Trader/player goods have searchable icon lists,
quantity drag trades and buttons. Native inventory remains transaction owner;
native model stats add only an upper identity including unloaded records.

Executable shop23 + reload15 checks pass, including real GUI drag, exact saved
wallet/stock/scrap and a chest staying empty. Generation37, source restore14,
salvage24, notices15, interaction10, merchant16, quest offers29 and native model60
per variant pass. Export gates/smoke pass. Earlier setup, list visibility and
stale-index failures remain recorded. Images inspected; user visual/economy
acceptance and broad performance/world qualification remain separate.
[Evidence and limits](../issues/town-loot-and-trade/README.md).

## Improvised door reinforcement — 2026-11-03

Installed rough boards and native locks: packaged generation/reopen (12 + 8),
lock/paging/reset (30 + 109), plus source zombie forced entry (17) pass.
[Images, exact evidence and remaining acceptance](../issues/door-reinforcement/README.md).
Visual approval and full generated-house journeys remain; played saves are unchanged.

## Generation/loading architecture — 2026-11-03

[Implementation, exact measurements and remaining contract](WORLD_STARTUP_ARCHITECTURE.md).
Normal **Generate & play through player control** now takes 57.579–66.623 s across
three runs (median 59.073 s), versus 86.535 / 95.697 s in matched before runs
(median 91.116 s). The latest exact installed pack takes 57.579 s. These retain
OS/shared caches and include normal fly-in/waking; they do not qualify cold-cache,
weak-hardware or the user's unreproduced two-plus-minute scenario. Historical
101.283 -> 83.543 s results and the earlier storage-only non-speedup remain recorded.

Preview photographs no longer block generation/publication/opening. My worlds
provides **Create / refresh photographs** on demand. Generation validates nearby
terrain/object/forest/boulder collision and the existing starting-room floor/capsule
in about 0.18 s, then saves the explicit arrival pose without releasing full-world
readiness. Map data warms independently of the interactive map UI. Ordinary opening
still requires full terrain, water, building horizons, map and local collision.
Fresh-process saved-world reopening remains approximately 26 s in this pass
(26.089 before / 26.411 after); no separate reopening speedup is claimed.

Fifteen optional-photo assertions pass, including early cancellation/clean teardown,
three full-size images, thumbnail/metadata update, unchanged save and no pointer
capture. Resource, metadata, 636 terrain-planner checks, integrated full-control
repetitions and export gates pass. Earlier map-warmup and preview-cancellation
failures remain recorded with their corrections. Terrain/structure bytes and
decoded water match baseline; original Emerald_Meadow hash is unchanged. Room,
landscape and browser evidence was inspected without broad world-quality approval.

The previous bounded prefetch, water publication, terrain-mesh handoff and native
building queue remain. New-world water is 11.39 MB versus 42.69 MB historically;
immutable checkpoint blobs do not change live-world mutability or old save families.

Still open: generation earthworks/object placement/saving and map work; persistent
cache indexing; true regional water residency and snapshot decode reuse; incremental
packs; cold-cache, broader-seed, low-spec foreground and sustained-travel tests.
The linked contract records return triggers and closure evidence. Existing seed
admission and world-quality failures remain open.

## Door height and world entry — 2026-11-02

The shared city/civic authoring helper used a 2.75 m door and a three-cell cut.
Production prefabs, future baking and player placement now use a 2 m door with
matching independent lintel cells. All 15 normal city/E2 buildings pass native
publication, size, clearance and lintel checks; matched renders were inspected.
Existing saves retain their independently authored cells and transforms. Any
retrofit requires an edit-preserving migration and saved-world roundtrip evidence;
no automatic migration is implemented or claimed. [Door issue](../issues/door-height/README.md).

The newer upstairs wake-up bypassed the fly-in, while indoor resumes also skipped
it. The user requested fly-in followed by waking. The corrected sequence approaches
the exterior roof, fades to the saved eye and plays waking once; focus loss pauses
flight. The actual upstairs-world source check passes with its first-entry flag
rearmed in memory only; source save hash is unchanged. Installed executable checks pass: 75 entry assertions across browser, populated
reload and upstairs room; 48 door assertions and all building export gates pass.
Door correction commit: `c35fe875`. User motion review and the older performance investigation remain open.
[Entry issue](../issues/world-entry-fly-in/README.md).

## Recent-request follow-through — 2026-11-02

Verified commits: `26c5132b` startup/prebakes; `7d9c9e64` player lifecycle.

Persistent native player health/death/shelter state now connects real damage to
safe respawn and the approved five-second waking. Ordinary new-world generation,
fresh-process health/shelter restoration, fatal return upstairs, selected-item
recovery, inventory preservation and blocked-anchor fallback pass in the package.
Legacy saves adopt a safe on-foot anchor without relocation. Full moving-service
death and catastrophic obstruction remain qualification work, not universal recovery.
[Actual upstairs image, checks and return criteria](../issues/player-respawn/README.md).

Startup now warms fixed pickup meshes, reuses byte-identical baked texture mipmaps
and yields between developer catalog construction groups. Latest installed Play
callback is 6 ms and largest opening interval 310 ms; remaining resource/restore
calls still hitch. This warm offscreen sample is not a total-time speedup or
foreground smoothness claim. [Measurements and remaining work](../issues/browser-responsiveness/README.md).
Installed pack `5b8c7c63...638920` is 471,060,252 bytes; 14 native files match.
60 FPS, VSync, Quiet Mode, user saves and the root executable remain unchanged.

Default seed 1703 generates and plays; seeds 8147/91823 still fail road admission.
Corridor/crossing/site-filter experiments introduced mine-placement regressions
and were reverted. Diagnostic road identities remain, not relaxed rules or a
claim that those seeds work. [Failures, rejected trials and required closure](../issues/gameplay-expansion/README.md#default-seed-admission--2026-11-02).

## Storage recurrence / approved cleanup — 2026-11-02

Real free-space exhaustion interrupted the recent-requirements audit. Approved
cleanup removes 89 verified published generation work copies and regenerable
report-image imports: 12.67 GiB of file lengths. Playable destinations, original
images, failed evidence, Git and other worktrees remain. Reports/reviews now avoid
Godot imports; native successful publication explicitly retires its generated
source, not ordinary world clones. [Audit, checks and receipts](../issues/resource-usage/README.md#storage-recurrence--2026-11-02).

The broader 100 GB recovery goal remains open: review persistent test destinations,
report retention and historical/additional checkouts with explicit approval rather
than deleting worlds or history by name. Require ownership evidence, preservation
checks and measured removal receipts. The follow-through above implements the
missing health/death/respawn loop. Startup single-call stalls and generation
admission failures for seeds 8147/91823 still need their scoped work and validation.
This cleanup is not gameplay
completion and does not change the 60 FPS limit, VSync or Quiet Mode.

## Player notices / staged startup — 2026-11-02

Installed Added quest animation after first waking, general messages above the
toolbar and a compact upper-right objective. Packaged notice, selected-item return,
guidance, ordinary generation and fresh-process save/reload checks pass. User
visual approval remains separate; player death/respawn is implemented by the follow-through above.
[Notice images, rejected first layout and evidence](../issues/player-notices/README.md).

Selector/generation/loading now yield between indexed resource loads and setup
stages, with forest asset work off-thread and no extra game window. In a matched
packaged pair, largest opening interval falls 5428 → 597 ms, but total harness
time is 26.4 → 29.2 s: this improves responsiveness, not proven total load speed.
The remaining single-call native/material/UI costs need incremental setup or
prebaking before entry can be called seamless. Return with repeated cold/warm
package measurements, cancellation and foreground evidence; gameplay HUD
performance is explicitly outside this task. 60 FPS, VSync and Quiet Mode stay.
[Startup evidence and exact remaining work](../issues/browser-responsiveness/README.md).
Installed pack `fcafbcee...9360a` replaces `8cd6f057...cbc4957`; the executable,
native code and player saves are unchanged. Failed threaded-script trials remain
documented, not counted as passing qualification.

## Upstairs introduction / quest search — 2026-11-02

Approved wake-up motion, upstairs C1 start, circular active quests, awake/sleeper
compass search assistance, ten-resident churches and baked pursuit posture are
implemented. Native persistence and rotated prefab clearance/traversal pass;
ordinary-world/package evidence is tracked with the
[gameplay expansion](../issues/gameplay-expansion/README.md).
The then-missing player health/death/respawn lifecycle is now implemented with real
death-to-respawn, selected-item recovery and fresh-process save/reload evidence;
see the player-respawn tracker linked above for remaining qualification.
Other biome/seed road and foreground performance limitations remain unchanged.
Installed generation/physical route/save passes 188 checks; fresh-process reload
passes 12. The final selected-item idle-return correction is now exported and
passes all 23 packaged checks. The user-requested disk-policy correction made
the former 10 GiB hard reserve warning-only, retaining a 2 GiB hard reserve plus
planned work. No player data was removed. Final pack `8cd6f057...cbc4957` also
passes guidance/posture checks and a fresh-process reload; see the tracker.

## Mountain coal mine prototype — 2026-11-01

Default new-world generation now includes a surveyed coal mine with short loot
branches, a rail loop, working portal door, harvestable coal, and a deep timber
station with exactly ten keyed zombies (13 residents across the mine). Five
original modular rail pieces are in the construction catalog. Native terrain,
publication and persistence checks and the rendered fixture pass. Normal source
generation, loot branches, loop, ten bodies/wakes, paid rail placement and coal
harvesting pass. The retained journey plus targeted hillside-exit continuation
and fresh-process restoration verify returning outside and durable game state.
The original installed PCK passes an uninterrupted 59-check fresh-world journey.
Its later physical restore failures exposed stale torch-held player poses and an
oversized zombie admission capsule, fixed by `016e3ffb`. Updated installed PCK
`2bf75c9e...907d72` passes physical doorway re-entry (59/0) and genuine underground
reopen (46/0): exact saved feet, torch inventory and all nine station survivors.
Both station images were inspected; all 14 native hashes and PCK stayed unchanged.
These package phases have distinct hashes/scopes; earlier failures are retained.
Player visual, crowded combat and foreground performance acceptance remain open.
Evidence and return triggers: [coal-mine tracker](../issues/coal-mine/README.md).

## Trader shop door choice — 2026-11-03

Proximity-only door opening after booking is replaced by a bounded visible-door
approach in the native walking direction and toward the goal. A private fixture
with both shop doors shut passes 20 source checks: stockroom stays closed,
entrance opens, trader seats in the car. Actual executable also passes 20/20,
with zero diagnostics/captures and sampled memory within budget. Export/smoke pass;
the updated package is installed. Packaged p95 17.664 ms, worst 59.310 ms; rejected
short-ray and wall-hit trials remain in the [trader tracker](../issues/trader-travel/README.md).
Quest and paid rides share this walker; quest-acceptance UI is not requalified here.

## Trader return obstruction — 2026-11-03

Player-reported expedition hold reproduced on a private save copy: downhill
creep left the car behind the return start, causing a false route obstruction
with live road checks clear. Scoped recovery preserves the original outward
approach; stopped waiting phases now park the chassis. Full source recovery,
home stop, safe exit, parked waiting and walk to shop pass (18 source assertions).
Installed executable also completes all 18 functional assertions, but its overall
runner retains a two-object exit cleanup warning. Export/smoke pass; updated pack
is installed. Original player save preserved. Evidence, retained diagnostic
warning and limits: [trader tracker](../issues/trader-travel/README.md).

## Paid trader road travel — 2026-11-01

Requested: select another town/city, pay coins, both board a car, trader drives
there on roads, player exits, trader drives home. Service source now includes
booking, passenger ownership, atomic fare/refund, saved identity, walking/door
permissions and bounded remote residency. Native road contracts pass 30 per
variant, service archives 35 and fare/refund 15; existing quests pass 53 per
variant. Focused remote terrain/model/block checks pass. In the actual copied
seed-1703 world, counter-to-car/player walks, atomic paid boarding, fresh-process
paid reopen, 1.5 km outward driving, stopped exit, 1.69 km independent return and
walk back to the counter all pass. Player position and streaming focus stay in
the destination. Exact cancellation refund passes 27 integrated checks. The long
run is retained as an overall failure only for its offscreen pointer assertion;
the mouse guard was fixed and subsequent zero-capture runs pass. A later UI
assertion sampled too early; final UI/cancellation checks pass 30/30 and fresh
unoccupied return/refund reopen passes 11/11. Fitted seated views are inspected;
inherited garment fitting and opaque car glass remain separate. Installed native
artifacts and the actual root executable now pass 24 packaged booking/departure
and 14 paid-reload assertions: same car and both occupants, exact 42-coin fare,
no second charge, physical travel and durable closes. Both runs record zero
pointer captures and sampled RAM/GPU use within budget. Wall-frame p95 is
17.634 / 17.232 ms; worst 66.310 / 47.187 ms at the active 60 FPS policy, excluding
startup and player fixture walking. Packaged menu/seated images were inspected.
The full outward/exit/independent return remains source-only evidence, and user
visual approval remains separate. Reports `20261101T185229667074Z` and
`20261101T185356591401Z` under `reports/trader_ride_world/`. Evidence:
[travel contract](TRADER_TRAVEL.md) and [tracker](../issues/trader-travel/README.md).

## Town roadside signs — 2026-11-01

Installed one or two named signs per new town: 18 native checks, normal installed
Generate & play 17 and fresh-process My worlds reopen 18 pass. Source and earlier
rejected/partial image evidence remain retained. Seed 1703 has two Coldwater and
two Dunvale signs with map-name parity, native collision and edited-ground support.
Final rear posts, vertical timber grain, flat panels and unobstructed views were
inspected. Main integration `20cabe9b`; owned review world `TownSigns_1703_18021c51`.
Stationary 120-frame samples have p95 16.94–17.62 ms; restored Dunvale retains a
67.10 ms worst frame. No signs-disabled baseline or broad travel/performance claim.
User visual approval and broader seed/performance coverage remain separate.
[Evidence and resume steps](../issues/town-road-signs/README.md).

## World entry fly-in — 2026-11-01

Default-on entry passes 49 source checks, 49 earlier frozen-package checks and now
49 checks through the exact installed TerraForest.exe with explicit matching PCK
and all 14 native libraries. Ordinary browser and read-only populated entry pass;
the source fixture remains unchanged. Buffered complete 3.078-second installed
motion is retained and relevant frames inspected. The prior failed launch/parity
receipts remain visible; the exact-executable dependency is closed.
[Scope, controls and remaining evidence](../issues/world-entry-fly-in/README.md).
Clean no-capture source probe: 53.27 FPS during entry, 59.21 FPS settled first
person, but a 143.33 ms first-frame handoff stall remains unqualified. Installed
capture includes GPU readback and does not establish performance or foreground
presentation. User motion review and the requested later dedicated optimization
pass remain open. Compare a matched installed no-entry baseline, attribute the
handoff and sustained rendering cost, preserve quality/power/frame settings, and
require measured improvement. Installed feature validation is complete separately.

This file retains the wider backlog; the tracker initially covers three cases.

## Native quest ownership foundation — 2026-11-01

Bounded native contract state and generation-owned location metadata are implemented,
not playable quests. Initial default generation publishes four locations/seven
sleepers in 620 bytes. Debug/release pass 53 native checks; streamed physical chest
ownership, normal save-return and fresh-process restore pass 31 source checks;
fresh generation/immediate saving/reopen pass another 35. The initial failed report
is retained. A separate deterministic regression confirms idle cache accounting
could delay asynchronous save completion; one priority guard reduces the same
world's measured completion from over 20 s to 2.332 s, without changing timeouts.
Matching package generation and fresh-process restore pass 25 + 10 checks, with
three measured save completions between 1.844 and 2.200 s. The 620-byte foundation
is installed; playable quests still require bounded multi-owner reset,
trader/marker interaction and live rewards. Exact scope and closure evidence:
[expansion contract](GAMEPLAY_EXPANSION.md#native-location-ownership-and-quest-state)
and [retained test reports](../issues/gameplay-expansion/README.md).

Bounded native terrain field patches now pass 33 standalone and 35 Godot
binding/archived-page checks in each rebuilt debug/release variant. They are included
in the combined package; no quest reset is enabled. This covers density/material samples,
not the remaining cube/block/model/stock/resident/water/vegetation transaction,
baseline retention, worker publication or player-edit safety. Continue these
dependencies before trader offers and marker/E acceptance; retain the explicit
normal-world reset/reward/reopen acceptance gates in the expansion contract.

The separate bounded native building-cell reset is now source-verified: 28 checks
per debug/release variant, 73 region checks, 36 prefab transactions, 294 structure/
history checks, worker stress and 31 model-admission checks pass. It preserves air,
shape words and outside edits, rejects stale/unavailable/capacity-conflicting
state, and rebuilds changed chunk halos. It is included in the package, not wired to quests.
Continue remaining model/stock/resident/vegetation/water
owners, baseline retention, safety and coordinated rollback before enabling
gameplay resets. [Evidence](../issues/gameplay-expansion/block-patch-evidence.json).

Exact terrain cubes now have a separate bounded native reset: 38 native and 35
binding assertions per variant pass, including allocation failures, two-million
world capacity, unchanged density/outside cubes, mesh invalidation, stale worker
rejection and persistent checkpoint/reopen. Maximum dense restoration is
7.23–8.06 ms in a standalone fixture, not gameplay performance. No quest reset is
enabled. Complete remaining owners, durable baselines and coordinated safety/
rollback next; then verify ordinary trader/reset/reward play.
[Cube patch evidence](../issues/gameplay-expansion/cube-patch-evidence.json).

Selected container supplies and locks now have a bounded native restoration
primitive: 64 identities/34,872 bytes, no whole-store replacement. Both variants
pass 42 assertions, the existing five inventory/lock suites and 53 quest-state
assertions. Package `32ded986` additionally passes nine headless suites using the
installed DLLs. Outside supplies/views and player inventory stay unchanged; tool wear,
water and lock random state survive. Physical models/removal protection and the
multi-owner transaction remain unfinished. Return to those owners and persistent
baselines before enabling actual quest reset.
[Container patch evidence](../issues/gameplay-expansion/container-patch-evidence.json).

Static model patches now pass 52 native checks and three fresh-process restoration
checks per variant, plus collision/history/render-page/horizon regressions. Installed
package `008043cc` passes 118 model/reset/reopen/horizon assertions. They
preserve outside edits and reject unavailable, boundary-crossing or protected
models; 4,096 selected records and 16,384 candidate records cap the work. This is
not a coordinated gameplay reset. [Model evidence](../issues/gameplay-expansion/model-patch-evidence.json).
Selected hinge/damage state now passes 58 owner and six fresh-process checks per
variant plus combat/harvest/container regressions; real authored-door checks cover
blocked mid-swing restoration. All eight installed-PCK owner/regression suites pass
(224 counted assertions plus door-component verification). Next: live rig quiescence, scoped identity/key
selection, resident/corpse/vegetation/water baselines, transactional safety and
ordinary trader/marker/E playtests. [Owner evidence](../issues/gameplay-expansion/owner-patch-evidence.json).

Selected authored-resident patches now pass 64 reset, four fresh-process and 33
population assertions in both builds, plus 204 encounter-regression assertions
per build. They retain outside identities and update only affected spatial buckets.
The installed package repeats all 101 resident/reset/reopen assertions and passes
47 ordinary-world admission/restoration checks; generated resident views inspected.
Next:
live actor/corpse cleanup, retained baselines and the remaining reset owners before
real trader/E quest integration. Corpse records now retain backwards-compatible
resident/anchor ownership; cleanup must use that link, never infer it from proximity.
[Resident evidence](../issues/gameplay-expansion/resident-patch-evidence.json).

Native selected vegetation reset is now installed and checked: 108 assertions per
debug/release build and 156 package assertions, including fresh-process storage,
ordinary tree publication/collision and compound save/reload. Outside plants and
removals survive. Corpse storage/package checks also pass; live cleanup is separate.
Next: exact generation-owned natural-root selection, water hydration/contact coordination,
durable baselines and coordinated quiescence/rollback/publication before enabling
question-mark/E quest reset. No player saves changed or gameplay reset activated.
[Evidence, limits and retained failed fixtures](../issues/gameplay-expansion/vegetation-patch-evidence.json).

Native bounded water restoration now preserves exact selected quantities/vacancies
and outside cells, with 96-byte dry baselines and bounded sparse wet patches.
Both native builds and the installed package pass 108 patch/reopen/real-contact
assertions plus eight ocean/storage regression scripts. Deferred/cached sea must
be hydrated before reset; unknown water never
silently becomes dry. Normal mesh/pick publication is reused. Dense maximum patches
take tens of milliseconds and still need cold-work scheduling in the coordinator.
This does not enable complete quest resets: durable world-bound baselines, live
quiescence, cross-owner rollback and normal marker/E gameplay remain prerequisites.
Matching package verification is complete; resume those dependencies now. Acceptance needs
real generated-world reset/reopen, outside preservation and foreground timing.
[Water evidence](../issues/gameplay-expansion/water-patch-evidence.json).

Durable location-baseline storage now passes 66 native creation/failure/capacity
checks, 11 fresh-process checks and 24 existing archive checks per native build and
in the installed package. Immutable
world/location/definition-bound payloads reuse the existing native archive writer;
128 references occupy only 10,320 bytes. Worker I/O leaves manifest queries usable.
The fixture restores real terrain and preserves outside edits, not a full live POI.
Follow-up: the actual persistence provider now registers compact references. New
generation creates a world identity once; existing worlds are not recaptured.
Native clone/recovery verifies and copies only referenced originals, with six
interruption phases tested. Read-only restore performs no directory creation or
payload scan. Debug, release and installed package each pass 172 storage/publication
checks; the real terrain-worker save/restore/clone path passes 15.
Default generation also creates 51 buildings and preserves its identity through
the ordinary selector, saves and genuine fresh-process reopen (12 + 13 scoped
checks). The old full quest fixture's pre-introduction generic acceptance now
correctly rejects; this follow-up does not count that as a passing quest journey.
The older broad
water-persistence test still fails its unfinished-lake shutdown assertions, also
reproduced with the previous persistence script; this change does not fix that.
Generation now captures the twelve owner sections at the pre-presentation barrier,
with stable definition identities and exact three-dimensional natural-root selection.
It includes full cave excavation plus structure/model bounds, native owner patches
and protected model identities, not whole-world copies. Existing saves are untouched.
[Capture contract and remaining reset semantics](GAMEPLAY_EXPANSION.md#generation-owned-location-originals--2026-11-02),
[generated-world receipts](../issues/gameplay-expansion/location-capture-evidence.json).
Coordinated in-memory rollback now passes 246 checks per debug/release/package:
all twelve native owners, cancellation boundaries, real late model rejection,
stale/freed ownership and the quest save barrier. One native patch runs per step;
the fixture is not maximum-size or foreground performance evidence.
[Batch contract and still-required live prerequisites](GAMEPLAY_EXPANSION.md#coordinated-owner-rollback--2026-11-02),
[receipts](../issues/gameplay-expansion/location-reset-batch-evidence.json).
Current-edit ownership planning now passes 80 checks per debug/release/package,
including actual native-owner restore/rollback, later in-region objects/plants and
chunked damage selection. Outside entries and inventory remain unchanged. A generated
survey mine reaches read-only preflight through normal destination loading, then
cancels before mutation and survives fresh-process reopening. Unready model pages
reject; the test now waits for actual model residency instead of assuming it.
The heavily edited fixture retains 292,242 bytes; cold planning takes 20.7–26.1 ms
in these headless runs, so cooperative scheduling remains necessary before gameplay.
[Planning contract and acceptance boundaries](GAMEPLAY_EXPANSION.md#current-edit-reset-planning--2026-11-02),
[exact evidence](../issues/gameplay-expansion/location-reset-plan-evidence.json).
Source-only live reset now coordinates checkpoint saving, scoped native patches,
owned scene-body retirement, protection transitions, deferred water invalidation
and local mesh/collision publication. Generated-mine cancellation reloads its verified
checkpoint; successful restoration preserves outside edits and player rewards.
Native corpse exclusion includes dormant bodies; transient tree/boulder cleanup is
scoped. Coin delivery now respects its existing stack limit instead of leaving a
false full-inventory backlog. [Live contract and exact remaining gates](GAMEPLAY_EXPANSION.md#live-location-checkpoint-recovery--2026-11-02),
[receipts and retained failures](../issues/gameplay-expansion/location-reset-live-evidence.json).
Source now exposes repeatable trader reservations, abandonment and one occluded,
range-checked question-mark/E rally using that live coordinator. Native manifest
eligibility avoids loading original files for UI. Generic active/completed guidance
and reward controls work after the introductory expedition. [Rally contract](GAMEPLAY_EXPANSION.md#repeatable-trader-offers-and-rally-interaction--2026-11-02),
[receipts and retained failures](../issues/gameplay-expansion/quest-rally-evidence.json).
Packaged follow-up now passes actual street-to-counter movement, trader selection,
mine reset/cancellation and fresh reopen with legacy and new compressed water.
The 40 m paused-focus regression preserves actual-player landscape admission.
Offer distance/bearing distinguishes repeated names. A measured 44.6-second
checkpoint wait exposed cache-accounting admission starvation; the coordinator now
allows its existing save reservation to preempt background accounting, with all
edit/queue/publication guards retained. Seventeen before/after admission checks
and existing cache preemption checks pass. [Package evidence and images](../issues/gameplay-expansion/quest-rally-package-evidence.json).
Remaining: uninterrupted trader-to-location journey, cooperative cold planning,
all POI/occupancy cases, real-game teardown/crash injection, user acceptance and
foreground timing. Retain the earlier unexplained timeout; this specific diagnosis
does not establish universal timeout resolution.
The legacy reward-UI crafting assertion also remains failing.
Direct scene teardown now preserves the last verified checkpoint instead of
recapturing already-detached sibling providers. Real native before/after and
normal graceful-close regression checks pass; packaged real-game fault coverage
remains required. This does not resolve the separate pre-reset save timeout.
[Teardown contract](GAMEPLAY_EXPANSION.md#detached-owner-checkpoint-protection--2026-11-03),
[receipts](../issues/gameplay-expansion/direct-teardown-evidence.json).
[Baseline evidence](../issues/gameplay-expansion/location-baseline-evidence.json).
[Persistence/publication evidence](../issues/gameplay-expansion/location-baseline-integration-evidence.json).

The combined package `4295d8f9` additionally passes 27 normal-generation and ten
fresh-process ownership checks: five locations, twenty sleeper identities and
twelve streamed stocked chests in 877 bytes. Three saves complete in 1.61–1.84 s;
quest capture takes 11 microseconds. This remains ownership-state verification,
not playable contracts. The mine follow-up exposed stale player-pose capture with
newer held items and an oversized restoration capsule. Both are corrected in
`016e3ffb`; follow-up package `2bf75c9e` passes 59 physical re-entry and 46 genuine
underground save/reopen checks, retaining the exact saved feet and all nine
survivors. No position nudges remain. Another 85 installed-package headless checks
cover field/cube restoration and actual zombie collision shape. Retained earlier
failures remain linked. Foreground performance, visual polish and the full
multi-owner quest reset still require their own acceptance.
[Combined gates and retained limitations](../issues/gameplay-expansion/combined-package-evidence.json).

## Wearable clothing packs and trader outfit — 2026-11-01

The user-approved woven trader outfit and trail pack are installed with the
plain-shirt/trousers/barefoot starter and new-corpse trail drops. All six pieces
remain craftable/equippable and can be mixed by slot; removing them returns to the
minimal starter. New corpses can supply one trail piece, rolled once at creation;
saved corpse contents remain unchanged. The trader retains its woven role outfit
through streaming retirement/recreation without consuming shop stock.

The fixed combined PCK passes 197 package checks: both paid crafting/equipment/
portrait suites 75 + 75, existing trail save restore 8, actual zombie death/loot/
equip/save 14 plus fresh-process restore 8, and trader idle/interaction/respawn 17.
All 14 native libraries match. PCK SHA256 and retained logs/metrics are in the
[package evidence](../issues/woven-clothes/package-evidence.json). Source native
loot checks pass 10 each on debug/release, with quest regressions 53 each.
Original CC0 garment-only GLBs and editable 0BSD generators remain available.

Broader animation fitting, frame pacing and human in-game review remain open.
Inherited crouch trouser/shirt shoulder defects remain outside this pack's scope;
return on a body fitting task with matching before/after poses. The early restored
loot portrait captures a background trader T-pose; settled trader evidence is
separate. All prior rejected trials and scoped approval remain in the
[clothing tracker](../issues/woven-clothes/README.md).

## Inventory navigation and on-demand portrait — 2026-11-01

Source UI and ordinary generated-world checks pass for Backpack/Character/Skills/
Journal/Map/Quests navigation, cached current-model portrait, real equipment drag
transactions and one close owner. Actual local viewport ESC/M input verifies that
first ESC closes UI, second opens pause, and standalone M still permits movement.
The inventory map reuses the survey/cache; first-open layout/redraw failures were
reproduced and corrected. Portrait rendering/animation stops when idle. Matching
export is installed; package HUD/world navigation checks pass (24 + 21), including
actual viewport ESC/M input and shared map imagery. Existing equipped clothing
also restores in the packaged portrait and animated player (8 checks).
Quests is explicitly unavailable until native contracts/location reset/rewards
are implemented. User presentation acceptance, wearable art, broader input and
performance remain distinct. Return next to quest ownership/reset and the rest of
the [expansion contract](GAMEPLAY_EXPANSION.md).
Exact evidence and retained failures: [expansion tracker](../issues/gameplay-expansion/README.md).

## Player experience and skills — 2026-11-01

Native bounded XP/levels/points, three functional skill ranks, compact binary saves
and an inventory Skills panel are implemented. Actual mining/felling and paid
crafting earned a level and spent a point in the owned generated world; fresh
process restoration preserves XP, ranks, materials and wear (50 + 8 checks).
Debug/release native contracts and real HUD/adapters pass. The five-row resource
feed aggregates XP without per-frame inventory scans. Matching package restoration
passes another 8 checks and is installed; this is not the completed progression/content request.
Consumable readables and food/hunger/buffs now have native state, real generated
loot/trade/use and exact source-world save/reopen evidence. Three food and three
reading models/icons are baked once; original texts persist in Journal. Legacy
merchant migration adds new goods once without replenishing old or sold-out stock.
Matching package generation/use/reload passes (37 + 12 checks), followed by 14
final-package reopen/UI assertions; installed. Memory remains within the declared
budgets, not a 60-FPS frame-pacing claim. Return next to full navigation
and the 3D character screen, quest ownership/reset, ordinary input/balance evidence,
renewable biome food sources and the remaining content recipe/biome/light expansions.
No player save is edited, no power/FPS setting changes, and no earlier terrain,
lookout-route or frame-pacing failure is closed. Exact evidence and retained failed
fixtures: [expansion tracker](../issues/gameplay-expansion/README.md).

## Authored door animation — 2026-11-01

The supplied BG5 Open/Close clips now drive native leaf timing and a compact
active-only handle/latch rig. Source/release motion contracts and real mid-swing
save/reopen pass. Normal-world restored-door aiming, both rendered directions
and 62 debug/release GPU ownership assertions also pass. Combined PCK motion,
ordinary E, mid-swing save/reopen and the other chat's lock restoration pass.
Main source and PCK/native libraries are installed with matching hashes; the usual
`TerraForest.exe` passes normal E/restore/overlap/occlusion checks. No new world is
needed. User visual approval and dense concurrent-door frame pacing remain separate. Exact retained failures and remaining evidence:
[door animation tracker](../issues/door-animation/README.md).

## Non-gameplay browser responsiveness — 2026-11-01

Source browser now reads saved-world metadata/photos off the UI thread, caches
eight thumbnails and loads generation code only when requested. Three alternating
rendered comparisons with 299 saves: median first browser frame 1.75 → 1.24 s,
filter update 45 → 2 ms. Focused concurrency/preview, presentation, credits,
cancellation, progress and continue-last checks pass. The coordinated export is
now installed with native/content milestone cb0c9cc8; all 42 packaged browser
checks and rendered credits pass, as do source/package exploration-world create
and restore checks. Source icon freshness preflight, full scene/native/GPU startup,
other menus and exported timing remain unqualified. Return when the shared test
window is available for exported timing comparison and player review; do not infer
general UI/performance completion. Evidence and exact remaining
scope: [browser issue](../issues/browser-responsiveness/README.md).

## Full gameplay expansion — 2026-11-01

Active implementation: native zombie temperaments, finite surface pursuit,
stable limb-loss variants and sleeper lifecycle foundations. The complete request
is preserved in [the expansion contract](GAMEPLAY_EXPANSION.md), including authored
POIs/quests/locks, progression/food/UI, biomes/content/roads/lights and performance.
The first encounter slice is installed: 58 native contracts plus legacy suites
pass in debug/release; source/pack normal-world admission and reload each pass 47
checks. Two generated amputees and all three temperaments are verified. Short
intent work p95 is 159 microseconds, not full frame-pacing/headroom qualification.
The overall checklist remains open. Six sleeper clips now have 58 pose/bounds
checks and a live native-clearance/animation handshake. Flat-host tests cover
noise/hits, ceiling refusal, limb loss, death, pause and fresh-process blocked-pose
restore. Version-three binary population state retains old-save compatibility.
Default generation now registers keyed sleepers in some unchanged A2/C1 houses.
Real cottage generation/wake and fresh-process injury/death checks pass; both poses
clear both furnished resources in every rotation. V4 keeps stable authored keys
and tombstones; old saves are not retrofitted. Hidden nonloading admission is also
checked, but this is not natural walking/entry, populated C1, dense encounter or
frame-pacing acceptance. Two authored underground locations now generate with
native arched cuts, shared grounded-prop checks, five supply chests and five stable
sleepers. Real entrance walks, chest UI/withdrawal, waking and fresh-load clearing
pass. Recessed portals remove the reproduced thin-roof/rim patch without changing
global lighting. W1 watchtower now uses shared native regional-road fitting,
thin-deck prop support and ordinary generation with stocked supplies and a keyed
sleeper. Source/package walking to/from both towers, looting, waking and fresh-process
restoration pass (76 + 15 each); four-rotation traversal, negative prop-support
checks and local destruction pass 55 assertions each. Broader seed/art/NPC routes
and foreground performance remain. Package offscreen travel p95 is 17.014 ms and
worst 38.401 ms, not seamless-60-FPS acceptance. Private commit 3.60 GiB and GPU
1.39 GiB remain within configured budgets; distribution is about 477 MB.
The older raw lot-earthworks check still reports two tiny pavement-support failures;
both reproduce identically in the previously installed pack, not a new regression.
The required current source/release building-contract gate passes; retain both facts.
Sparse underground dressing and town-to-POI/NPC routes also remain open; return
before art acceptance. Shared
location ownership/reset remains a next dependency, not completed by loot
seeding. Native container locks, lockpicks and forced entry are implemented in
source with 56 debug/release lock checks plus legacy suites and 24 HUD/attack
adapter checks. Actual generated-chest picking, forced entry, loot→metal→pick
crafting, E unlocking and compound-save/fresh-process restoration pass 30 + 11
checks; partial lock damage and contents persist. The combined door/lock package
passes another 11 fresh-process restore checks and is installed with matching
native libraries. Direct animation-input playtest remains pending. The broad
generation test reproduced the known second-lookout return-walk stall before
reaching locked chests; the passing dedicated interaction test does not close
that route failure. Arbitrary slopes and moving-obstacle review also remain open.
Evidence and remaining work: [expansion tracker](../issues/gameplay-expansion/README.md).

## Gameplay responsiveness verification — 2026-11-01

Follow-up installed: routine zombie lifecycle/hitch logging is verbose-only;
background surface callbacks use a 1 ms soft gameplay budget and admission
backpressure, with mining/targeting replies delivered first. Controlled zombie
logging costs up to 9.644 ms; installed admission peaks at 4.071 ms. Surface reply
bursts fall from 5.950 to 2.870 ms; requested ground-cover residency recovers to
100/100. A repeated 272.535 ms contact exposed optional cache writes during gameplay
windup; attacks now reserve worker I/O without blocking vegetation streaming.
Focused installed contacts are 22.671–29.497 ms. Incremental hidden terrain-root
attachment reduces the sampled attachment peak from 4.520 to 1.535 ms while
retaining atomic visibility/collision publication. Regression checks cover priority,
hidden preparation, native counters, population and actual terrain/vegetation edits.
Quiet Mode, visuals and production 60 FPS/VSync stay unchanged at the user's request.
The fully focused uncapped comparison passes but is diagnostic only; the user did
not visually review it and rejected extra GPU power. Strict 60 FPS frame-pacing
gates still fail. Historical large stalls are not closed by non-recurrence.
Return with presentation/CPU-wait attribution at 60 FPS and dense/cave/endurance
workloads; retain the legacy input/partition fixture failures pending adaptation.
[Follow-up evidence](../issues/runtime-performance/README.md#movement-stall-isolation--2026-11-01).

First-hit effect resource construction blocked terrain publication. Selected
resources now prepare during existing loading, with unchanged particles/contact
timing; uncontended first contact-to-draw 88.438 ms versus 42.493 ms in the first
installed check. Physical walking/running/jumping and 24 mining contacts are
instrumented separately. The pending 64 KiB ground-render page experiment is
installed with unchanged residency ceilings and density; native removal and
actual terrain/vegetation regression checks accompany it.

Not complete: frame-pacing gates still fail, including a retained 370.927 ms
pre-process sprint interval and a zombie-admission walking spike. Full 6,193- and
6,219-frame repeats replace the first trace's truncated recovery. All 72 packaged
contacts change terrain; first-hit latency is 25.967–42.493 ms. Another repeat
retains 107.783 ms sprint / 80.405 ms jump stalls; final non-recurrence is not a fix.
Return with engine/physics/scheduling attribution, foreground
playtesting and continuous/cave/endurance workloads; short road tests do not
qualify universal smoothness or close the paused architecture/LOD work.
[Measurements, repeats, failures and resource evidence](../issues/runtime-performance/README.md#mining-contact-and-ordinary-movement--2026-11-01).

## Production integration correction — 2026-11-01

Approved trader/civic/E2 content was still unreachable from normal generation.
This is an integration omission, not completed work. The production catalogs and
all five starting-recipe planners are now connected; normal Generate & play,
trading and fresh-process stock restoration pass in the combined exported build
(6 creation, 53 gameplay, 22 restore checks). Main checkout and package are now
integrated with all 51 pre-existing changed/untracked files byte-preserved. Final
source/PCK cache identities match; both five-recipe suites pass 48 checks, packed
assets pass 45, and the main executable passes 22 restore/interaction checks. The
other chat retains its unfinished performance work. Exact artifacts, scope and
retained failures are in [the expansion issue](../issues/building-expansion/README.md#production-integration-correction--2026-11-01).

## Building expansion E2 — 2026-11-01

User retention direction: keep every older building texture available alongside
E2, even if unused; do not reapply old materials to any building for this request.
Both earlier four-material sets are byte-identical to baseline `63337456` and
remain selectable. Existing GPU texture/switching checks pass in
`reports/checks/20261101T023833189351Z`; the material standard records this policy.

The [Places library](../addons/addon_places/README.md) groups 55 records
in nine collections. The [workshop checks](../issues/places-library/README.md)
opened 40 native documents. The furnished tower and Blackridge need editor
definitions for the stair rail and coal heap. Recheck full document fidelity
and normal placement when those definitions are available. Verify packaged
discovery and saved activation in a fresh launch and Last World separately.

The [Hollow Yew cemetery](../issues/building-expansion/hollow_yew/README.md)
is the first [next-generation POI](NEXT_GENERATION_POIS.md) in Places.
The [original survey](../issues/building-expansion/hollow_yew/TERRAIN.md)
exposed roof and footing failures. The [isolated contact trial](../issues/building-expansion/hollow_yew/PLACES.md)
supports all grave markers and lamps on three seeds at four rotations.
The [native integration check](../issues/building-expansion/hollow_yew/NATIVE.md)
verifies the covered roof, the 1,579-tick route and fresh-process restore.
The temporary expedition task reached normal starting-area validation
with all 53 buildings on seed 1703, including 103 Hollow Yew props and
marker 7200. Separate read-only gameplay captures use a four-section
archive with the regional grades and cemetery. Production activation
stays off. Return to ordinary browser creation and Last World, real save
compatibility, addon switching, release binaries, other recipes, object
interaction and repair. Resolve the combined-render memory failure and
compare matched populated routes for CPU, allocations, GPU and memory.
The rejected cottage treatment remains excluded. Complete Hollow Yew before starting Alder Run.

The [stable expansion issue](../issues/building-expansion/README.md) retains the
rejected E1 materials/images and failed checks. The user rejected the bright,
clean procedural direction and requested individual imagegen materials matching
the existing grim look. Eight separate originals and a timber-pattern correction
are generated and retained with prompts/hashes and CC0 contribution provenance.
The [material acceptance contract](BUILDING_MATERIAL_STANDARD.md) now records
art direction, construction patterns, physical scale, UV direction and world review.

Implementation includes 18 new grid-owned shapes, independent per-cell appearance
with legacy words preserved, styled archive version 3, native crafting/salvage
decoding, searchable palette families and baked orientation/assembly previews.
Roof courses/drain direction are checked from actual published triangles through
all supported mounts. E2 prefabs have separate identities and do not inherit R1
approval flags; no existing save or generation default is replaced. Their later
[hash-bound approval](../reviews/building_expansion/approval.json) records the user
decision without modifying the reviewed resources.

Engineering verification and user visual approval are complete for the reviewed
E2 scope. User approval, 2026-11-01: “I approve the new changes.” See the [final review](BUILDING_EXPANSION_REVIEW.md),
[captioned before/after gallery](../issues/building-expansion/GALLERY.md) and
[measured costs](../issues/building-expansion/PERFORMANCE.md). Mandatory source/release
checks pass 30 contact and 490 expansion cases each, plus 80 catalog, eight material
and 45 candidate-mesh checks. PCK startup and all 45 packed assets pass; modular
1978, construction 26 and actual palette/placement 30 checks also pass.

All nine proposed revisions have matched images and exact save/reopen evidence in
isolated clones. C1 passes 30 player/NPC/stair/basement checks. A new shared clipping
correction removes microscopic roof-joint triangles that caused a real Jolt error;
joined geometry is now an enforced export gate. Actual player travel passes 221.22 m
in both R1 and E2 without collision holds or unsupported fall. Source saves remain
unchanged; hash-verified review launchers open checkpoints read-only.

The earlier eight-lot route run retains three older market NPC planning failures;
Shop B1 reproduces on unchanged R1. Return to those native planner fixtures before
claiming universal NPC access. This limitation is visible in the review, not counted
as passed. Valley shapes still lack a justified actual-building application and
remain prototype-only for promotion. Normal/roughness and beam/chamfer/arch additions
are assessed follow-ups, outside this pack. Full-world frame-pacing and terrain/foliage
quality remain open. Exact E2 revisions are approved for subsequent integration;
the current branch retains its opt-in exposure and all older texture options.

Concurrency: work remains in `codex/trader-civic-buildings`. The other chat reports
BG5 integrated and vegetation validation pending, with its overhaul paused; this
checkout retains its verified `63337456` rendering baseline for matched evidence.
Its separate later edits are not overwritten or silently folded into this review.

## Trader house, civic buildings and terrain contact — 2026-10-30

[Final review and decisions](CIVIC_FINAL_REVIEW.md). The opt-in R1 complete world
integrates one player-based commodity trader, town hall, church, school and
warehouse. Finite-stock buying/selling and compound persistence are implemented;
the four large buildings have 81–99 m² basements. Final complete-world traversal
and trade pass 73 checks; fresh-process exact inventory restore and actual basement
descent pass 18 checks each. Ground/overview/basement/trader images were inspected.
The user approved all five exact R1 designs and the submitted trader/contact
work on 2026-10-30. Existing houses and saves are preserved. Approval recording
does not change the current opt-in generation path; integration may use these
exact designs without asking for the same approval again.

The user's recurring terrain/block report is handled at the shared layer by the
mandatory [contact contract](TERRAIN_BUILDING_CONTRACT.md) and
[stable issue](../issues/terrain-building-contact/README.md). Native shape-derived
subtraction and prepublication surface scans complement support/room-air checks;
a real grounded block footprint is required even with an attachment envelope.
Export enforces 30 debug + 30 release contract checks and 64 catalog checks
covering 46 buildings and six sidewalk sets on two seeds. Failed experiments
remain in the evidence. The apparent NPC oscillation was a too-short fixed test
deadline: its trace showed steady movement along a 49.4 m native route. A bounded
route-length deadline now passes with unchanged arrival/collision/work limits.

The whole-game export and packed civic/door checks pass. Package dependency
metadata now includes actual host dependencies; 13 package/runner tests pass.
The [shape/display/texture assessment](BUILDING_EXPANSION_REVIEW.md) is complete
and its direction was approved on 2026-10-30. The finished expansion and changed
existing-house revisions still require review/approval, demonstrating justified
improvements in real-world situations. The [mandatory comparison requirements](BUILDING_EXPANSION_REVIEW.md#required-real-world-review)
cover populated A/B views, gameplay, terrain/save behavior and measured costs.
Implementation and that evidence remain future work; return when the pack or a
revised building is ready, and preserve the approved R1 comparison baseline.

World quality and performance are not universally accepted. In the populated
1080p check, merchant incremental mean is 0.058 ms; broader capped moving-camera
p95 is 21.744–24.262 ms, above a 16.67 ms frame envelope. Keep general frame pacing,
road shoulders, landscape composition and material presentation visible in the
[review issue](../issues/civic-buildings/README.md). Return on user design feedback,
a contact recurrence, or completion of the other chat's performance work; require
matching-world visual/traversal evidence and timing before broader acceptance.

Work is isolated on `codex/trader-civic-buildings`; completed prop work `19fef843`
and doors `17398657` are merged. The other chat continues in the original checkout;
its unfinished changes remain separate. No default promotion or push occurred.

Integration snapshot: later concurrent commits `13788225` (retained model visuals)
and `cce00e89` (residency notifications) landed after this review baseline. They
are now merged for the expansion baseline. Both native targets were rebuilt;
model horizon and residency notification checks pass. Earlier civic timing and
package evidence predates this merge; expansion requires fresh matched evidence.
Uncommitted vegetation work in the other checkout remains separate.
## No-click world entry and Alt+Tab return — 2026-10-31

The user's current report supersedes October 28's click-to-play policy. That
policy blocked both world-ready capture and the earlier Alt-tool focus recovery.
The world now restores capture on readiness/focus return after checking actual UI
ownership, with bounded native-focus retries and no periodic watchdog. Source
checks pass: 36 focus/input assertions, 42 including real Windows Alt+Tab, 16
hidden-world ownership/teardown assertions, and the Esc interface matrix. The
rebuilt installed PCK also passes all 42 focus assertions and both OS round trips.
Retries disconnect on scene disposal. Menus retain
their cursor and background worlds make zero global mouse-mode changes.
[Current evidence and prior rejected behavior](../issues/mouse-capture/README.md).
Player review of the normal Last World/Steam route is still pending; close that
review only after no-click load/Alt+Tab plus usable Esc-menu cursor are confirmed.
Return on a regression or a new modal interface; preserve the event-driven policy.

## Vegetation invalidation during travel — 2026-10-30

Unchanged block/model paging no longer invalidates every nearby vegetation owner
or marks the world edited. Real changes, undo/redo, full restore and staged prefabs
retain content notifications. Near-camera missing owners fell from mean 3.65/max
11 to zero in the 160 km/h source and installed controlled sweeps; outer coverage
and frame pacing remain incomplete. See [evidence and remaining work](../issues/vegetation-lod/README.md#residency-notifications--2026-10-30).
Continue with bounded owner delivery/publication and physical-car/zoom/edit/endurance
comparisons; do not claim universal seamlessness or a whole-frame speedup.

## Readable door content and GLB replacements — 2026-10-30

The original door now has a JSON definition; an opt-in data-only pack adds a
second right-hinged door using the current built-in mesh. External packs can
replace visuals with self-contained GLBs without gameplay code or editor import.
Native placement, collision, hinge state and storage remain authoritative.
The original ID/save section/v1 hinge bytes are preserved; missing door mods
refuse loading and disable writes instead of discarding saved objects.
See the [authoring contract](DOOR_CONTENT.md) and
[scoped tests, failures and limits](evidence/door_content/README.md).

The supplied BG5 door, chest, chair, table and bookshelf have now been admitted
under the contributor's explicit CC0 confirmation. Editable masters are retained;
offline runtime bakes preserve model IDs, canonical sizes and collision proxies.
See [conversion contract and scoped evidence](BG5_RUNTIME_ASSETS.md).
The door frame is prepared separately and is not automatically inserted into old
worlds; automatic frame placement would require a separately designed native
derived-visual contract, layout review and old-save/streaming/edit tests. Chest
lid animation remains authoring-only until a bounded native interaction design
is requested. No general object scripting, hot reload or automatic save migration
is included. Human art acceptance and dense-world frame-time qualification with
the new art remain open; revisit with the intended dense-world scene and require
source/export frame-time, RAM/VRAM and visual evidence, not just node-count checks.

The BG5 full-addon ZIP check also exposed an unresolved dependency-closure issue
in the existing `tools/package.py`: unchanged scripts require omitted
presentation, `demo/world_launch.gd`, ecosystem and vehicle files. See the
[failed check](evidence/bg5_runtime/failures/standalone_bundle/load.log).
The game export and portable GLBs pass; the current standalone structures ZIP
is not qualified. This broader packaging repair is outside the supplied-model
conversion. Before the next standalone addon release, update declared dependencies
or decouple those host references, then require a fresh extracted import/load and
structures interaction check with no main-project fallback.

## Public-domain-first policy and initial inventory — 2026-10-30

Repository/project agent instructions and contribution guidance now set 0BSD for
new original code and CC0 for new original assets, with provenance and explicit
admission review for new exceptions. Existing grants and dependencies remain.
[Inventory, evidence, unresolved scope and closure criteria](LICENSE_INVENTORY.md).

A wholly 0BSD/CC0 project distribution remains a long-term goal. Dependency
replacement is explicitly outside this task. Original-rights evidence for the
listed gaps, complete source/asset notice mapping, binary linkage/runtime and
notice verification, and automated admission checks remain open. Revisit on new
rights evidence, upgrades, scope expansions or an explicit migration/enforcement
task; require the inventory's closure evidence before marking a record resolved.

## Startup identity and credits — 2026-10-30

The boot PNG retains the original Godot artwork and now reads **TerraForest •
Open source**. The browser adds a project subtitle and **Credits & licenses**,
with searchable offline project/asset notices, live Godot notices and a source
link. Scoped UI checks pass at 1080p and 720p, including Back/Escape focus return;
an isolated PCK check passes without loose source files. See
[implementation, retained evidence and verification limits](../assets/credits/README.md).
Human review of the new presentation is still pending.

The broader world-browser regression remains failing on outdated generator
identities and widget ancestry, reproduced against the unchanged browser. It is
not reported as a credits pass. Synchronize that test with the current launch
contract and hierarchy, then require `WORLD_BROWSER failures=0`; credits work
does not change generation behavior to satisfy old expectations.

## FPS / overview and modular runtime — 2026-10-30

The whole-project rendering/modding/generation request is **not complete**.
Implemented first foundation: independent native render-view planning, optional
smooth overview camera, player-local tree collision, trusted vehicle
packs with independent controllers and typed binary saves, and occupied-region
generation verification. No generated content or player saves replaced.
[Architecture, missing milestones and closure evidence](WORLD_RENDERING_CONTRACT.md).
[Vehicle API and current envelope limits](VEHICLE_PACKS.md).
[Actual-world images, measured costs and known gaps](../issues/world-overview/README.md).
Overview diagnosis found genuinely missing terrain: 37/64 roots after 30 seconds
of gameplay, despite all 64 being requested. Coarse columns now omit internal
ownership boundaries that do not exist, use 64 m owners, and retain exact outer
joins/edited caves. Missing base coverage precedes optional detail after collision
activation; play requires all actual roots. Source fixture reaches complete
coverage at play (27.49 s fresh-derived-cache load), with 185.84 MiB terrain payload
and eight coarse public-edit-to-draw samples at 75.2–93.1 ms. Installed verification
also passes: 28.22 s load, 185.80 MiB, 74.9–86.3 ms edits; 28 native/worker fixtures
and 7,251 release-DLL volume commands pass. No save/generator change.
This fixes the demonstrated missing-coverage path, not universal seamless LOD.
Natural forests now cover all 1,024 world owners before play (8,620 accepted trees
in the populated fixture, versus 4,646 previously local trees). Existing native
LOD selection/12-triangle far tier and 256-body local collision remain; accepted
owners survive travel. Checked binary surface pages reuse the existing cache quota
and local terrain dependency keys. Source cold/warm loading is 31.31 / 16.09 s;
one root excavation publishes in 38.99 ms with 0.135 ms support capture. The cold
case does more work than the earlier 28.22 s local-forest case; this is not a claim
of faster cold loading. A controlled 100 km/h, 585.58 m road-camera sweep has zero
missing forest owners/requests, forest update p95 0.285 ms; whole-frame p95 remains
22.81 ms. Physical driving and visual continuity are not thereby qualified.
Installed follow-up: 28.60 / 15.96 s cold/warm; 100 km/h sweep frame p95 17.46 ms,
forest p95 0.259 ms. Range extends from actual world bounds for edge/outside-world
overview cameras instead of imposing a 3,500 m cutoff. This is scoped evidence,
not a universal load-time or seamless-rendering guarantee.
Final adaptive-range pack repeats the checks: 31.68 / 15.88 s cold/warm, forest
update p95 0.284 ms and whole-frame p95 18.26 ms during the controlled road sweep.
Far construction exclusions now use compact native read-only pages from the archive
worker, rather than excluding whole unloaded regions. The 32 MiB / 256-page cache
allows two requests; gameplay records and collision are not hydrated. Debug/release
parity and 100,000-instance / 270-owner pressure checks pass. The installed populated
world retains 8,742 exact tree identities across real block admission/retirement and
cold/warm reload; its 63 occupancy pages consume 321,964 accounted bytes. Final
installed cold/warm pairs are 29.92 / 16.27 s and 29.74 / 16.54 s, not universal
speedup claims.
Missing-source and budget states are explicit and retain prior vegetation.
Teardown counters traced an intermittent retained page to the worker handoff;
owned native payloads replace Godot objects carried in cross-thread Variants.
Both installed pairs release all pages without ObjectDB warnings; 58 native checks
per debug/release configuration include 24 cancellation/consumption cycles. Mixed
streaming endurance remains open. Registered static models now use a native
whole-world visual owner in ordinary paged worlds. Exact archived transforms and
shared source meshes remain visible independently of nearby gameplay/physics.
Bounded publication, authoring/undo/door/prefab updates, reset invalidation and
loading coverage are integrated. Debug/release checks cover 100,000 props;
normal worker save/reload/reset tests and a fresh-scene edited pose pass.
The populated fixture retains all 660 model identities, including a table 997 m
away, through canonical admission without a duplicate renderer or GPU rebuild.
See `issues/world-overview/model-horizon-verification.json` for scoped results,
retained failed runs and installed-build identity. Dense real meshes, continuous
travel/zoom, shadow transitions, other medium vegetation and mixed-edit endurance
remain unqualified; return with those recordings and measured budgets.
The preceding 100 km/h sweep keeps forest coverage complete (0.260 ms update p95),
but local ground-cover residency still lags by up to eight near / 33 visible
owners. Natural boulders now use independent whole-world ownership and native
near/far fracture meshes, without globally activating grass or collision. Shared
forest/boulder support requests avoid duplicated owner dispatch. Harvesting,
excavation and compound checkpoint restoration retain their existing identities.
The boulder issue receipt records installed tests and limitations: final forest
cold/warm loading is 31.48 / 17.12 s; the new road-camera sweep retains every
boulder but still has ten near / 34 visible grass owners missing. Whole-frame
p95/max is 21.98 / 37.27 ms, not a frame-time improvement or seamless grass claim.
General medium-object qualification remains open.
Parked vehicles now retain native world-wide render pages independently of local
physics. Exact provider meshes and imported LODs are shared, with no 128 m visual
retirement. Known saved providers/coverage gate play; changed-ID updates and
same-frame near/far ownership preserve canonical fleet bytes. Debug/release native
checks and installed four-Ranger loading/handoff checks pass. The 65,536-record
pressure fixture uses one box: it does not qualify a dense real-car GPU workload.
Ranger's near-handoff bursts, shadow continuity and actual driving
endurance remain open; return with populated-world pressure and continuous zoom/driving
evidence. [Vehicle receipt](../issues/world-overview/vehicle-verification.json).
Isolated real-car cost is now measured through 4,096 Rangers: 2,048 draw calls and
GPU/render-CPU p95 4.96/3.48 ms in overview. A 76.60 ms close-view frame remains
unexplained. All 32 parts share one material; offline native consolidation now
reduces the far prototype to one part without changing near/body meshes. A
same-process 4,096-car A/B reduces draw calls 2,048 → 64 and transform capacity
12 → 0.375 MiB. The compressed derived mesh adds a fixed 5.91 MB file and shared
mesh memory; these are not total-memory reduction claims. Export fingerprints
refresh it automatically, with original-part fallback on stale/missing receipts
and no runtime rebake. The initial LOD-scale GPU regression was rejected; the
corrected version retains all distinct imported thresholds. See
[comparisons, measured costs and limitations](../issues/world-overview/vehicle-consolidation-verification.json).
The baseline
has no terrain, driving or cast shadows and does not close performance acceptance.
Terrain transition quality, general generator/module providers, arbitrary vehicle envelopes and full
generation/loading traces remain open. Return on those implementations and require
continuous zoom/driving/edit/reload evidence within budgets, not only fixture passes.

## Resource budgets and retained caches — 2026-10-28

ESC → Usage now exposes the same resource limits, live native process RAM/GPU
and free storage, saved folder totals and system-file-manager buttons. Opening
reads a small saved summary, not a directory walk. Export accounting provides
content size; the existing terrain-worker counters provide active-cache size.
Per-folder metadata refresh remains available with an eight-second work budget;
only complete results replace cached totals. Sampling/discovery stop on leaving.
No cleanup controls or
new gameplay monitoring loop. [UI verification and screenshots](../issues/resource-usage/README.md).
User review of the page remains pending; this visibility feature does not close
the storage-recovery or hardware-qualification work below.

The 67-second automatic full audit is replaced by cached readings and explicit,
targeted discovery; scan-removal commit `fe80b322` was reverted by `fd9c98d6`.
Cold untracked trees can still exceed the budget and remain marked incomplete;
this is not a claim that arbitrary recursive totals are instantaneous. The
first-counter initialization and net in-game memory costs remain separate work.
[Evidence and remaining scope](../issues/resource-usage/README.md#remaining--resume-here).

User targets: 4 GiB VRAM and 5 GB redistributable content. Provisional process-RAM
warning/limit: 4/6 GiB; not a system-RAM minimum. Automated checks now record
process RAM/GPU counters, fail observed budget violations and stop new work below
a 2 GiB disk reserve plus planned export space; below 10 GiB is warning-only
(2026-11-02 user-requested correction). Successful unique test caches are removed; registered
failed caches have a 1 GiB quota without discarding logs/images/saves.
Offline, leased and digest-verified maintenance targets 3 GiB of recognized
terrain cache across roots. [Policy, commands and limits](RESOURCE_BUDGETS.md).
The user raised this provisional storage quota from 2 to 3 GiB on 2026-10-28;
historical receipts/screenshots keep their original setting. RAM/VRAM/content limits are unchanged.
Current installed-pack walking checks pass with complete telemetry: observed
peaks 3.94 GiB private RAM / 1.65 GiB GPU; content is 423 MB. The profiler now
preserves its launcher-owned cache argument instead of replacing it when loading
the disposable snapshot. Real cache isolation/automatic cleanup also pass.
Offline cleanup recovered approximately 53.3 GiB net; free space is 54.2 GiB.
The final read-only content/cache/reserve gate passes, with recognized cache below
the then-2 GiB quota; one invalid packet remains. All world-associated bytes remain unchanged.
The requested 100 GB free-space goal is **not achieved**: further recovery needs
a separate approved cleanup/archive decision outside these verified caches.
[Receipts and scoped measurements](../issues/runtime-performance/resource-budget-evidence.json).
Remaining:
physical 4 GiB hardware, maximum-city/loading/mining/long-session peaks, and
legacy launchers bypassing the shared runner. Return after content/world-scale
changes; require measured process memory, not an engine-only allocation counter.
The separate existing source/addon-bundle suite still fails eight dependency
assertions; unchanged packaging declarations are not qualified by this work.
Return when shipping those standalone bundles; require a complete dependency
manifest rather than treating the game PCK gate as addon-bundle validation.

## Loaded collision / actor-state efficiency — 2026-10-29

Installed: native loaded-region bounds index with exact collision/body checks and
mutation/retirement/reload updates; lightweight actor state access avoids full
diagnostics in zombie awareness. No generation, visuals, AI or save rules changed.
4,096 loaded regions / 2,048 readiness queries: 37.564→1.179 ms. Same 248 m road
profile: residency 0.2120→0.1146/0.1228 ms, intent 0.1477→0.1062/0.1138 ms in two
installed repetitions. More route-planning work means whole zombie CPU does not
improve; frame p95 19.940→20.089/21.085 ms. No universal stutter/FPS claim.
721 assertions, two pack walks and resource gates pass. 422.7 MB content; observed
peaks up to 3.88 GiB private RAM / 1.65 GiB GPU. Saves unchanged, no mouse capture.
[Exact evidence, images and rejected trials](../issues/runtime-performance/README.md#collision-readiness-and-actor-state--2026-10-29).

Remaining: existing regional tower/storey tests fail twice on both old baseline
and current code; return to geometry/support and require the full fixture plus
actual floor-to-floor travel. An admission timing outlier is retained (unchanged
retry passes), not explained. Optional zombie phase attribution is now available;
publication/planning variability, dense narrowphase, historical stall, large/cold
worlds, loading/generation, endurance and weaker hardware still need matched traces.
Rejected exclusion experiments were removed, not shipped. Do not close these
limits from isolated CPU savings or an absent stall recurrence.

## Runtime maintenance follow-up — 2026-10-29

Installed: fuse native terrain eviction with the validated planning state; reuse
unchanged cut publication bookkeeping; index unavailable-model vegetation exclusion
through the existing bounds tree. No generation, visual, collision or save rules
relaxed. Same 248 m packaged walk lowers terrain scheduling 1.923→1.149 ms/update;
synthetic 4,096-region exclusion 21.017→0.875 ms for 1,024 two-candidate batches.
1,379 assertions, 15 Python checks, pack smoke and process-resource gates pass.
Walking p95 remains effectively unchanged (20.035→20.168 ms), so this is not
universal stutter resolution. [Evidence and comparisons](../issues/runtime-performance/README.md#maintenance-pass--2026-10-29).
Remaining: publication/planning attribution (zombie phases now available above), historical unexplained stall,
maximum-city/cold-arrival, loading/generation and endurance/weak-hardware tests.
Return with matched traces in those workloads; subsystem reductions alone cannot
close these wider requirements. Prior rejected/failed intermediate checks remain.

## Runtime efficiency pass — 2026-10-28

Native fused terrain planning, indexed unloaded-model collision readiness and
settled vegetation fast paths preserve generation, detail, collision and saves.
Matched 248 m walking samples reduce mean forest scheduling 202→79 µs/frame,
cover 181→153 µs/frame and terrain scheduling 2.20→1.93 ms/update.
Frame p95 does not improve in this pair (21.48→22.20 ms); the isolated 199 ms
baseline stall is not diagnosed. [Evidence and images](../issues/runtime-performance/README.md).
Scoped regressions and installed-pack 248 m walking pass, with unchanged save
hash and zero cursor captures. Pack repetition p95 21.85 ms, maximum 43.64 ms.
Multi-hour play, large
cities, cold arrivals, loading/generation and weak-GPU performance remain open.
Return with repeated comparable profiles, recorded zombie phases and unchanged
visual settings; lower per-subsystem CPU cost is not universal stutter resolution.

## Varied lakes and generated bridges — 2026-10-28

New profiles 28–31 add larger curved/two-lobed lakes and small ponds; old saved
profiles remain unchanged. Static native water and binary caches are reused.
Surveyed grid-block timber footbridges connect banks to regional roads when safe;
existing 12 m manual bridges remain intact. Native terrain budgets are unchanged.
Installed; 202 field/storage, 105 bridge-plan, 46 preset, 49 legacy-field and
51 production-world checks pass. Packaged fresh-process reopening adds 12 checks.
The seed-1703 bridge has 436 cells over 40 m; both player/NPC directions, entrance
contacts, block removal and persistence pass. Water bake is 2.56 s / 75.6 MiB peak;
stationary rendered p95 is 16.94 ms, not a moving-world or weak-hardware guarantee.
[Images, evidence and rejected trials](../issues/lakes-and-bridges/README.md).
Remaining: player visual review, more seeds, full bank-path traversal and endurance.
Return on player feedback or unsafe approaches; require actual-world support,
movement, water/map persistence and bounded performance evidence. No river-flow
simulation, every-seed bridge guarantee or player-save migration is claimed.

## Extended vegetation LOD — 2026-10-28

576 m forest visibility with native 640 m circular preload; at most 405 wanted
owners, two jobs, one batch/frame. Existing tree tiers and near shadows retained.
Distant fern/bush/twig meshes use 41–61% fewer triangles; near geometry, density,
harvest/persistence and grass remain unchanged. Scoped geometry, renderer and
actual-world travel checks pass. Installed with the city integration; exported
native hashes match source. [Evidence](../issues/vegetation-lod/README.md).
2026-10-29 driving follow-up installed: request-local native root cache, rolling
eight-job ground-cover admission and bounded cooperative worker sampling. No
density/mesh/visibility/identity reduction. 610 byte-parity assertions and 170
coordinator checks pass. At 160 km/h on a 585.6 m controlled camera route, frame
p95 30.14→23.73 ms (26.47 ms installed repeat); mean missing ground owners within
64 m 9.92→4.46 (4.31 installed). Forest coverage kept up. This is not physical-car
qualification or a seamless result. [Evidence and alternatives](../issues/vegetation-lod/README.md#driving-speed-streaming--2026-10-29).
Installed 100 km/h sweep: frame p95 21.54 ms, mean/max missing near owners 1.75/8;
no matched baseline at this speed. Both pack resource/save/mouse gates pass.
Remaining: sustained real-car/camera-turn/cold-cache/endurance and weaker-hardware
coverage; native versioned owner baking/streaming is the next candidate, not yet
implemented, and must share the 3 GiB cache quota. Require same-density visual,
save/edit correctness and frame/resource evidence before replacing any renderer.
The integrated edit suite passes 71/72: maximum-volume vegetation publication
26.475 ms exceeds 16 ms. Keep this budget failure open; compare the same prior-build
fixture to establish attribution before a separate large-edit fix. No relaxed gate.

## City architecture proposals — 2026-10-28

Six additional approved native prefabs: S1 warehouse, P1 police station, H1
medical centre, R1 pharmaceutical research, F1 factory and four-storey A3 apartments.
Offline recipes, baked cells/models, working doors, stairs, balconies, smooth modular
industrial roofs and a signed per-floor viewer are implemented. Existing approved
houses and player saves are unchanged; larger recipes gain a mixed-use district.
[Images, engineering evidence and approval checklist](../issues/city-buildings/README.md).

User approved all six designs on 2026-10-28. The second district of each larger
settlement now contains the six exact designs: industrial pair, civic/research pair,
medical/residential pair. Native full-envelope surveys retain 2 m fill / 3 m cut.
Floors meet surveyed grade; independent five-metre loading approaches and pedestrian
paths are baked before publication. Native sidewalk planning omits both plates and
their excavation beds at access crossings. Default one-district villages stay intact.
The largest recipe has 86 buildings, including 18 new city buildings; not 104 houses
plus 18 additions. Geometry remains individual destructible cells with existing LOD.

Installed integration passes 79 plan, 87 paving, 128 populated-world traversal and
20 packed-resource assertions. All six buildings retain their exact approved cells;
player/NPC entrances, six driven bays, upper-floor player routes and fresh-process
restoration pass. 180-frame approaches measure p95 18.96–21.08 ms on RTX 4050 Laptop,
not a universal 60 FPS guarantee. Gameplay-HUD repeat passes 83 checks, p95 up to
22.16 ms. Images, native hashes and retained fixture failures are linked in the issue.
Generated-site appearance needs player review, not another approval of the assets.
Specialized furniture, kitchens/bathrooms, functional services, loot balance, garage
shutters and roof access remain separate work, not completed gameplay. Legacy saved
single-pad districts are not migrated or retrospectively accepted.

## Request audit — 2026-10-28

- Closed implementation gaps this pass: extended vegetation LOD and approved city-generation integration.
- Largest inland seed 1703: nine-district plan now fits; bounded alternate search stays in the eastern half, with unchanged terrain budgets.
- Existing player/menu/inventory/harvesting/ore/mouse work is implemented; its issue entries retain test or visual-review limits, not missing implementation claims.
- Still partial: universal terrain/road-to-grid contact, natural-map close-up/canopy accuracy, and new climate ecosystems beyond the three temperate coverage profiles.
- Still qualification work: weak-hardware/endurance, worst-frame spikes, full-world NPC coverage and nondefault ragdoll physics rates.
- Explicitly separate city services/furniture and previously deferred grid/mining investigations are not silently marked done by this integration. Resume from the linked issue evidence, not a new duplicate tracker.

## Natural world map and woodland preset — 2026-10-28

Follow-up: normal loading now prepares cached layers before first M; coastal water
retains its saved identity across procedural residency and uses certified cache reads.
The final packaged 104-building flow opens M in 9.222 ms with zero water-source calls and
zero terrain patches, then reloads with water ready. Runtime terrain sampling is
1024² with four sub-samples on edited surfaces, bounded 16×16 native jobs and batched
uploads. Generation orders support earthworks before asphalt; native pavement no
longer paints the entire embankment/shoulder. All 5,724 seed-1703 road-center probes
are asphalt; three seeds retain ordinary/batched/paged bake equivalence. Existing
saved roads, town clustering and approved houses remain unchanged. Ground-level
shoulder contours and maximum-zoom finite detail are not universally approved.
The final flow passes 51 assertions; nine focused packaged checks pass after fixing
an external driver's missing fixture paths. Live mining updates six local map tiles,
maximum native call 2.131 ms. These are scoped measurements, not universal FPS claims.

Terrain/material surveys replace default gold road lines and mineral symbols;
optional annotation switches retain their diagnostic use. Native top-column
colors replace uniform building/object tints. Creation preview reads baked terrain
and prefab footprints; live edits retain bounded patch updates and versioned caches.
The largest preset now selects woodland, not sparse grassland. User explicitly
kept town clustering: no lot layout, road route, approved building or saved-world
generation changes are included. [Evidence and limits](../issues/natural-world-map/README.md).
Installed full 104-building generation/map/save/reload passes 46 assertions with
zero diagnostics; ten packaged focused checks and source UI checks also pass.
Screenshots are inspected, not user-approved. Failed intermediate runs remain linked.

Remaining: adaptive close-up detail, tree-exact canopy updates and additional climate
biomes. Current woodland coloration is a shared
generation field, not a claim that every standing tree is mapped. Return to map
occupancy after visual review; require edited/cut-tree comparisons and
bounded worker/upload costs. Building geometry LOD is now implemented separately;
see [its evidence and remaining qualification](../issues/building-lod/README.md).

## Building geometry LOD — 2026-10-30

Native cached, error-controlled LOD is default-on with an ESC Graphics switch.
Approved houses and authoritative cells/collision are unchanged. Renderer selection
adds no per-frame GDScript work. The 24-house fixture tests actual draw counts,
180-frame approaches, matched screenshots, edits, cache reuse and all 18 shapes.
This replaces the previously unimplemented geometry LOD entry.

2026-10-30: a separate default-on native horizon now retains compact actual block
meshes outside near-render/cell-paging range, including never-visited saved regions.
No distant physics or authoritative cell residency is added. Near/far publication,
edit/undo, reload/teardown and a read-only populated world are checked. Loading
waits for complete horizon coverage and shows region/mesh counters; camera clipping
covers the finite world rather than temporarily cutting buildings at 320 m.
The 19-region fixture uses 2.76 MiB of a 128 MiB derived mesh-payload ceiling.
Archive/budget failures are explicit; this is not unlimited content capacity.
See [building LOD evidence and images](../issues/building-lod/README.md#world-wide-distant-buildings--2026-10-30).

Remaining: player visual approval, denser custom-world/weak-hardware endurance,
and broad fast-travel transition acceptance. Near residency keeps existing budgets;
the new distant layer removes the former visibility cutoff for building blocks.
Over-dense chunks retain full detail rather than incur unbounded simplification.
Return on a visible transition or measured geometry bottleneck; require same-camera
comparisons, unchanged collision/edits and frame/GPU timings before expanding LOD.
Separate furniture/doors remain original models. No approved house redesign.

Broader checks found two C1 soil/slab clearance failures and the older headless
session test's mouse-capture assertion. No terrain generation or mouse ownership
changes belong to this LOD patch; retained logs are linked in the LOD issue.

## Distributed lakes, towns and generation cost — 2026-10-28

New immutable profiles 24–27 replace four lake anchors and central/west-biased
town hints for newly created worlds. Three seeds × four profiles produce twelve
lakes across four quadrants. The coastal regional-belt preset has 104 unchanged
approved-catalogue buildings across nine districts / four quadrants, 4.30 km of
regional links and 5.36 km of trails in seed 1703. Existing saves stay untouched.
Native graph reuse, indexed lake queries, exact reservation intersection and
deduplicated grading avoid repeated generation work. Native map height bounds
and bounded generation batching preserve the nine reference rasters; aggregate
visibility work falls from 201.188 to 8.451 ms and patch work from 267.229 to
5.543 ms in isolated checks, not a total loading-time or FPS guarantee.
Exact water-contact allocation fixes twelve-lake restore/capture rejection;
new five-metre basins remain within unchanged 128 MiB frozen / 64 MiB snapshot
limits across three seeds. Storage omits only regenerable, unmodified ocean.
The installed pack passes recipe/distribution/map/water/UI tests. Full production
creation, photography, map bake, play/save/reload passes 42 assertions; all 104
clearance envelopes pass separately. Creation phase is 96.19 s on this machine.
[Current images, hashes, timings and retained failures](../issues/world-generator/README.md).

Follow-up: maximum inland seed 1703 now fits nine districts using the approved
six-building expansion and a bounded eastern-half fallback; cut/fill and water
reservations are unchanged. Native plan checks and actual production save/reopen
pass; multi-seed maximum-layout qualification remains open. One 26/28
vegetation-readiness photograph timeout is retained, not declared
fixed; if it recurs, capture pending coverage jobs before changing readiness policy.
Regional city design, climate biomes, settled-map visual review, all-district vehicle traversal
and weak-hardware/endurance qualification remain open. Return after regional-preview
review and require ground-level/all-district evidence, not merely successful saves.

## Earlier generator UI and larger regions — 2026-10-28

World / Landscape / Settlements tabs, five working presets, three temperate
coverage choices and live plan counts replace the earlier two-tab form. Native
version-six recipes support three districts per center and additional road loops.
The maximum preset produces 104 existing-catalogue buildings across nine connected
districts; seed 1703 has 5.14 km regional roads and 3.99 km offroads. Explicit native
bake, footprint, navigation and cache limits now accommodate that scale. No house
geometry, trusted plates, player saves or 2 m fill / 3 m cut limits are replaced.
Full generation testing exposed floor-rounded clearance false rejections and a
missing small-cellar surface band; clearance now samples the interpolated field
while retaining support checks and genuine occupied-interior rejection.
Installed package checks pass; the full 104-building creation/photo/map/play/reload
flow passes 42 assertions in one window. All 104 clearance envelopes, 45 preset
checks and 56 C1 regression assertions pass separately. These are engineering
checks, not approval of city design or all-seed/performance qualification.
[Evidence, screenshots and remaining qualification](../issues/world-generator/README.md).

City follow-up: the approved six-design district and its role pairs are now integrated
above. Broader zoning, continuous urban street grids and additional climate/asset
biomes remain unimplemented or unqualified. Return after review of these experimental larger regions;
require multiple-seed ground-level access, walking/driving and endurance measurements
before promoting world quality. The 2 km bounds and current temperate biome scope
remain visible; larger repeated districts are not a substitute for those requirements.

## Additional large house C1 — 2026-10-27

User approved C1 R1 as an addition. Exact geometry is now a production prefab and
construction-palette entry; new terrain-fitted neighborhoods include one C1.
Basement, garage slab recess and driveway join the native generation-time bake;
native placement handles its surface/basement bands and generation counts all doors.
Legacy ungraded recipes and existing saves/designs remain unchanged. Two seed
plans, actual terrain/block stair routes, storage and default-plan cache are checked.
Full populated-world driving/performance and player review of generated sites remain
separate from the approved building design; see linked evidence and limitations.
[Review images and resume point](../issues/large-house-c1/README.md).

## Queued user follow-ups — 2026-10-28

Completed and installed after the approved C1 integration, in four focused changes.
These scoped engineering checks do not replace player visual/feel approval.
- Mouse: historical click-to-play policy; **superseded 2026-10-31** by the user's
  no-click load/focus requirement. [Current verification](../issues/mouse-capture/README.md).
- Ore: native generation now bakes continuous matching material below every marker;
  eight seed/profile cases and generated earthworks pass. Existing saves unchanged.
  [Verification and review limits](../issues/material-veins/README.md).
- POI/house placement: full envelope/apron and driveway surveys plus native rectangular
  pads implemented; support, access and generated images checked. [Remaining site
  review](../issues/site-terrain-fit/README.md) is distinct from house-design approval.
- Corpses: normal Jolt integration replaces per-limb forced rest. Ten packaged
  60 Hz stress fixtures, streamed-forest contact/loot suspension and four-direction
  walk-over pass. [Retained limits](../issues/zombie-ragdoll-stability/README.md)
  include alternative 30 Hz physics, endurance and new-solver save/reopen coverage.
- Combined verification: real production data generation creates 20 buildings,
  bakes 992 native edits, saves and reopens with continuous ore and no cursor
  authorization. `reports/checks/20261028T081755681198Z/` skips photos/map rasters;
  `20261028T082918413737Z_queued_pack/` repeats ore/site/mouse/walk/vehicle checks.
  Existing saves were not regenerated or migrated. Earlier overall-rewrite and
  world-quality backlog below remains separate from these four follow-ups.

## Developer shape catalog — 2026-10-27

ESC → Dev Shapes exposes all 18 integrated native block shapes, searchable by
name/ID with category filters, baked thumbnails and material/quantity selection.
One click grants normal materials and equips the native geometry without changing
gameplay/development mode. Selected shapes survive switching tools for this session;
placed cells use unchanged native persistence, costs and destructibility. No new
shape-item identities or house redesigns are introduced. Every current piece is
tested through actual placement and independent destruction; 94 focused packaged
assertions pass. UI review remains pending. Rejected layout/parse failures and an
older developer-belt test's two stale ESC-policy expectations remain visible for
separate harness maintenance; this feature does not change that input policy.
[Scope, images and cache evidence](../issues/developer-shapes/README.md).

## Progressive harvesting — 2026-10-27

Natural-resource damage now grants native, damage-proportional rewards at the
existing animation contact, with larger final payouts. Matching pickaxe/hatchet
hits give immediate stone/ore/wood; weak hits accumulate toward a whole item.
Built/repairable objects and player-authored vegetation are excluded. Existing
damage/inventory saves retain progress; full bags and failed removal preserve
resources, health and wear. The installed package passes 130 focused assertions,
including both ores, natural cover, real contact, boulder fractures and fresh-process
save reload; the separate release DLL passes 15. Player balance review is pending.
The broader old `world_attack` run remains 79/80 because its fixed-wait natural-cover
fixture was unavailable; retain it for readiness-aware harness work and a full
rerun, not as a passing check. No all-hardware or survival-economy claim follows.
[Images, reward table, failures and evidence](../issues/progressive-harvesting/README.md).

## Vegetation placement targeting — 2026-10-27

Reproduced stale camera targeting (up to 0.532 m lag at running speed) and complete
preview loss at the 3.5 m reach boundary. Motion/species/terrain changes now refresh
immediately; stationary validation stays throttled. A bounded 8 m scene ray keeps
out-of-reach ground marked red without increasing actual placement range. Clicks
still revalidate support/occlusion and inventory. The installed package passes
70 assertions, including real-terrain placement and existing player UI/navigation.
Original-location user review and dense-scene/lower-end profiling remain open.
[Measurements, images and scope](../issues/vegetation-target-flicker/README.md).

## Player navigation and menu access — 2026-10-27

Live vehicle spawn moves to Dev Spawner; carried vehicle items stay in Dev Bag.
ESC gets a top-right × and sidebar Save and quit in place of Resume. Player map
right-click supports persistent markers, selecting older marks, untracking and
removal; a top-centre compass shows bearing, distance and off-screen direction.
Markers use a bounded per-world binary archive section, not terrain edits or
extra generation work. The installed package passes six suites, 129 assertions,
including native archive disk roundtrip, right-click/pan/zoom, existing Ctrl-click
teleport, marker management, compass bearings and live vehicle spawning. User
visual review remains pending. [Scope and evidence](../issues/player-navigation-menus/README.md).

Inventory-header follow-up removes Session and replaces text Close with ×;
48 packaged navigation assertions pass, including real mouse-close from Crafting
and Character, restored gameplay capture and unchanged items. Tab/Esc remain.

2026-12-02 inventory keyboard quickfix: Dev Bag and Dev Shapes focus and select
their search on entry without changing selection during refresh. Tab closes
focused search, and reopening inventory starts on Backpack. The actual-world
input regression passes 22 assertions. Universal-item (1,273), physical-item
(196) and isolated-render G-input (33) regressions also pass, with no new saved
world or screenshot. Desktop user review remains pending.
[Scope, retained failed attempts and evidence](../issues/inventory-search-focus/README.md).

2026-12-02 Dev Spawner now uses a searchable three-column catalog with All,
Vehicles and Creatures filters. Accepted vehicle providers update live; cached
images, loading/unavailable states and existing spawn actions are retained.
Search receives focus on entry. Six strict suites pass 1,563 assertions across
actual-world spawning, search/input, item dropping and UI-only rendering.
Desktop review remains pending; retained failures and final evidence are in the
[spawn catalog issue](../issues/developer-spawn-catalog/README.md).

2026-12-02 developer catalog pack selectors add a shared left sidebar to Dev Bag
(including objects), Dev Shapes and Dev Spawner. All starts selected and retains
the combined catalog; individual pack buttons combine with search/category
filters and update with live item/vehicle providers. Native shapes currently
expose their one TerraForest source. The pack list scrolls independently below
All. Six strict suites pass 1,594 assertions. Scoped evidence and inspected previews are tracked in the
[catalog pack issue](../issues/developer-catalog-packs/README.md); desktop user
review and other display sizes remain pending.

2026-12-02 catalog scrolling follow-up replaces the whole-page scroller with
fixed developer page frames and inset result wells. Headings, search, filters
and All stay in place; result and pack scrolling are independent and the window
keeps its bottom gutter. Eight top/middle/bottom previews were inspected and six
strict suites pass 1,628 assertions. User desktop review remains pending; scope,
retained admission failures and final evidence are tracked in the
[catalog scrolling issue](../issues/developer-catalog-scrolling/README.md).

## Development storage — 2026-10-27

Completed the user-approved removal of 200 audited successful-test caches
(18.37 GiB); C: had 19.03 GiB free at completion. Played worlds, Git, failed-test
evidence and review images were excluded. The first-person and player-navigation
check runners now remove their own successful-run caches and record removal while retaining logs
and images; failed runs and explicit `--keep-cache` runs remain. Global retention
across other runners is still pending. [Receipt, exact scope and return steps](TEST_STORAGE.md).

## Headlamp self-lighting — 2026-10-27

The headlamp's original all-layer mask predates clipping protection and lit the
player's hands/tools. It now excludes both player-presentation layers, including
the optional detailed hands camera; the world beam, shadows, range and energy
are unchanged. The installed package passes all eight checks, 305 assertions;
focused renders show no headlamp self-lighting in all three rendering modes and
unchanged world illumination. User visual review remains pending.
[Cause, images and checks](../issues/headlamp-self-lighting/README.md).

## First-person clipping protection — 2026-10-27

Latest requirement: preserve the pre-work appearance and protect torch effects too.
Native depth scaling now replaces the default separate-camera color pass, retaining
the original renderer's lighting and shadow maps. The extra detailed-shadow camera
remains an optional mode. Equipment-root registration covers flame, embers, smoke
and late-added held geometry. At `8c1ddbb3`, all 13 render comparisons against
actual historical runtime `ec05af0c` passed, including tree shade, the approved
shop, all held tools, night torch and headlamp. All eight packaged checks passed,
277 assertions, including ordinary shading, torch effects, settings migration,
third person and real mining contact. The subsequent intentional headlamp
exclusion is tracked above; its night-headlamp view is no longer expected to
match the old self-lighting. User visual review remains pending.
Controlled fixtures are not exhaustive gameplay or future SSAO/SSR qualification.

Earlier rollout history:

User explicitly chose two cameras/layers without retraction or new contact rules.
Protection defaults on; world shadows on hands/tools default off under ESC > Player.
User clarified that clipping prevention, not hand-shadow fidelity, is the priority.
Normal lighting and world shadows elsewhere remain unchanged. One shared
world/skeleton; arms/items render over world depth, torso/legs remain world-tested.
Offline mesh baking and bounded shadow references are packaged; all seven packaged
checks passed for the initial rollout (194 assertions), covering geometry, near
walls, lighting, equipment,
real mining contact, preferences, crouching, vehicle and view transitions. Physical
wall intersection is not solved or claimed; user visual review and broader hardware
qualification remain. [Evidence and alternatives](../issues/first-person-clipping/README.md).

The shadows-off default passes 127 focused packaged assertions, including no
default caster allocation, near-wall rendering, older preference fallback,
explicit opt-in persistence and unchanged authored contact timing.

## Separate descending pickaxe candidate — 2026-10-27

User requested a more diagonal hold and a new right-to-left animation, with
default promotion only after approval. The first candidate was rejected for
missing the intended motion; the user clarified upper right to lower left.
The next revision struck below the cursor; the raised version (`bf81f85e`)
was also rejected for a central foreground hand, excessive right-side framing,
and motion that felt like sliding. Its grip/contact checks did not establish
acceptable animation. The rotational revision (`13c87bca`) was also rejected:
the head turned end-on and appeared to hit with its middle while moving sideways.
The latest version drives pitch in a diagonal forward working plane, with the
point leading forward-left and the socket/back behind and right. Impact is near
the upper center rather than forced onto the exact cursor. Actual-world stills accompany the studio
comparison. Separate 120 Hz Blender/library assets and an
explicit temporary-world launcher provide F6 candidate/default comparison.
Ordinary runtime selection and accepted pickaxe assets remain unchanged.
The user chose to keep this latest version as a separate alternate without
making it the default. Its feel still falls short for a reason not yet
identified. Resume by comparing the windup, point contact and recovery at
normal speed and locating the specific unsatisfying pose/time; retain the
accepted default until the user explicitly approves a replacement.

Candidate mechanics pass 31 checks across 1,902 key/half-key poses, including
point/velocity alignment, first steel contact and visible head orientation; 13 actual
world checks cover input, frame-timed excavation, wear and cancellation. The
accepted pickaxe's 11 checks and locomotion's 24 still pass. These do not imply
visual acceptance. User review of trajectory, hold, weight, grip and framing is
the return trigger; capture the pose/time for further revision, and require
explicit acceptance before any default promotion. Rejected evidence, revised
videos and launcher instructions: [pickaxe study](../issues/pickaxe-crosscut/README.md).

## Discoverable material veins — 2026-10-26

Native generation now locates real iron/copper veins under dry, gentle ground,
outside planned road/foundation works, and caches durable surface stones plus
binary map metadata. New-world Landscape option defaults on; disabling omits
surface clues/markers without altering existing underground geology. Existing
saves remain unchanged. Stones have 360 health and yield 8 matching ore; both
the generation preview and in-game map display deposits. Separate map visibility
toggle defaults on. No per-frame geology scanning or extra density-page bake.

Source native, gameplay and complete generation/reload checks pass; 172 packaged
checks pass across six suites. The default seed-1703 plan has 27 deposits; its
dedicated native search measured 2.89 ms. Human stone appearance, distribution and reward
balance review remains open. Resume after player review of a new world; long-run
and lower-end performance need separate evidence, not a 60 FPS screenshot.
[Images, scope, test history and return triggers](../issues/material-veins/README.md).

## Vehicle exit facing — corrected 2026-10-26; user review pending

Confirmed 90/180-degree body/view mismatches after turning the car: exit restored
the old local camera but retained pre-entry player yaw. Accepted E exits now align
the upright player and eye view with the car's horizontal +Z front, synchronize
mouse-look yaw/pitch, retain look pitch and use a right-axis fallback for vertical
vehicle fronts. Denied/unloaded exits leave facing intact; hosts without optional
yaw/pitch fields remain compatible. No native hot-path change is needed.

Sixty-five fixture checks and 45 actual-world first/third-person checks pass,
including the next real mouse event and actual on-foot save capture. Existing
world adapter, 13 contact/lifecycle cases and nine repeated moving exits pass.
Inspected first/third-person captures are retained with baseline evidence and
earlier harness/comparison failures. Ordinary player visual review remains open;
revisit if a pose or view/input sequence still exits facing away. This does not
close the separate unconfirmed high-speed return report.
[Implementation, receipts and images](../issues/vehicle-exit-facing/README.md).

## Reported vehicle return after fast travel and exit — unconfirmed 2026-10-26

A modder reportedly sees the car return to an earlier position after a distant,
very fast drive and exit. Reproduction was requested before changes. Current
`cb209aab` gameplay was tested without a production correction: four qualified
actual-world exits (stock boost at 128/384 m, fleet with injected 72 m/s initial
speed, and injected 100 m/s) recorded no reset/restore or return in 12 seconds.
Seven resident-floor cases also recorded none, including about 883 m of W+Shift
driving and a 60 m/s exit. Speed injection is not a recreation of an unknown mod.

An existing below-world recovery returns to spawn at Y below -10 m, but no valid
run triggered it. Unmet qualification targets and invalid headless/floor harness
attempts remain recorded and are not treated as negative/positive reproductions.
The exact modded build, speed, route, post-exit steps and intended return position
remain unknown. Resume with that configuration and a qualified relocation trace;
do not close this report or make a speculative gameplay change from the current
negative attempts. [Results, probes, evidence and return trigger](../issues/vehicle-fast-exit-return/README.md).

## ESC Player settings — 2026-10-26

Added Player navigation and moved Third-person camera plus the complete
Building-grid fit preference group out of Session. Defaults, setting callbacks
and session action buttons are unchanged. Source/package checks pass 18/18;
export/startup passes. The generator test's UI lookup was updated without rerunning
world generation. Human/DPI review remains open; [screenshots and scope](../issues/esc-player-settings/README.md).

2026-12-02 headlamp cleanup removes the Session toggle and repeated headlamp
status from the shared Esc-menu header. Gameplay F input and lighting are
unchanged. Godot's source parser check passes; other repeated menu information
was listed for review and left intact. See the same issue for exact evidence
and the distinction from its historical packaged screenshots.

## Vehicle sinks on exit — corrected 2026-10-26; user review pending

The baseline exit path reproduced a player/chassis contact during the player's
kinematic relocation, while its scene position was already beside the car.
Twelve flat/slope diagnostic comparisons isolated this contact from the physics
rate change, wheel rays and parking. A one-step car/player pair exclusion prevents
the shove while retaining ground collision. Six real-world E-input cases reproduced
it stopped and at 0.3/3 m/s, with matched collision-disabled controls remaining
stable. Stale pre-impact support/motion readings could then freeze the penetrated car.

After the user authorized repair, the exit now guards only the car/player pair
until the kinematic transition has completed. Player world collision stays active.
Parking requires current-tick suspension support and 0.25 seconds of stable motion
in the physics loop; loading holds cannot become parked state. Guard ownership,
rapid re-entry, removal and restore are covered. Native force application is
unchanged and the session physics callback stops when no transition/coasting work
remains.

Thirteen flat/slope/unequal-support cases and 18 repeated actual-world exits at
0/0.3/3 m/s across generators 1 and 4 pass; world cases have zero player/car contacts
and under 8 mm height loss. Existing adapter/streaming/braking/persistence and actor
occupancy/route checks pass. The actor fixture's older two-exit assumption failed
against baseline code too; it now covers all supported candidate positions.
Failed harness/fixture receipts and original diagnosis evidence remain visible.
Corrected full-foliage and clear-view captures were inspected. The original saved
depression and user visual review remain open; arbitrary excavations, fleet travel
and extreme-speed dismounts are not qualified. Revisit if the original workflow
still sinks a car. [Correction, evidence and remaining scope](../issues/vehicle-exit-terrain/README.md).

## Fly wheel stationary selection — 2026-10-26

The single-action backtick wheel no longer excludes its own centred Fly label
with an inner dead zone. Release/click samples the current pointer; outside,
Escape/right-click cancellation and short-tap developer switching remain intact.
Actual source/package interaction checks pass 26/26, packaged ESC priority and
export/startup pass. Earlier harness failures and one unassigned cursor-state
failure remain recorded; human/DPI review is open. No player saves or vehicle
wheel rules change. [Evidence and images](../issues/player-action-hover/README.md).

## ESC closes active UI before opening pause — 2026-10-26

Reproduced corpse storage remaining open: the session handler consumed ESC after
calling the disabled backpack HUD, instead of closing corpse UI. An input-only
priority policy now handles ESC before wheel/chord routing: close the active
dialog/map/wheel/storage/inventory/tool interface, or resume an open session menu;
open the pause menu only when no interactive UI is active. Repeats/releases are
consumed without cascading, and pending holds are cancelled before their release.

Packaged current-UI checks pass, including chest/corpse, focused Dev Bag search,
map, tool dropdown/workspace, Alt controls, pending/open wheels and confirmation.
Existing E-toggle and 29 focus-return checks also pass. No new native work or
per-frame scans; no player saves selected. Human visual review remains open.
Controls, images and scope: [ESC priority](../issues/escape-ui-priority/README.md).

## Wooden torch — 2026-10-26

New craftable item 6: authored wooden shaft, layered linen and charred crown,
packed PBR maps, firm carry grip, idle/walk/run/jump/crouch, flame/embers/smoke
and warm local light. Native inventory, drop/pickup and snapshot ownership work;
old loadouts receive no free grants. Craft with one Wood + two Plant or use Dev Bag.
26 presentation checks and 16 real-world checks pass, including terrain lighting
in a temporary dark fixture. Pickaxe 24, bucket 63, crafting 15, drop 16 and the
complete gameplay inventory UI 33 checks pass; package dependency and icon receipt
checks pass. The outdated fixed recipe-count fixture was updated for the catalog.
[Preview, evidence and limits](evidence/wooden_torch/README.md);
[editable Blender source notes](../addons/characters/authoring/WOODEN_TORCH.md).
The user rejected the hands as completely broken. The original fixed-grip
checks missed a 105–107-degree wrist bend and skin intersecting the shaft.
The repair rebuilds both wrists and every finger, keys the arm solve at 60 Hz,
adds a continuous equip raise and attaches the torch to the final blended hand.
Per-key/half-key skin and joint checks, comparison images and revised preview
are tracked in [torch hand deformation](../issues/torch-hand-deformation/README.md).
Revised hands remain unaccepted: player review of carry, free hand and equip is
the return trigger. Reproduce any remaining bad pose by clip/time and inspect
the deformed surface before closing the issue. Original evidence is retained.
Fuel depletion, ignition controls, underwater extinguishing, fire spread/damage,
melee and sound are outside this item-authoring pass and need separate gameplay
requirements if requested. Dropped torches are unlit collectible meshes.

## Backpack excludes toolbelt in container screens — 2026-10-26

Chest/corpse player grids now display only the 22 backpack slots (native indices
10–31), matching the regular inventory. The separate toolbelt is not duplicated.
Grid selection/drag retain native indices; hidden belt cells cannot be used as
backpack cells. Container capacity stays independent, including legacy overflow.
No item filtering by type, inventory capacity, save format or item data is changed.
Source checks cover same-type stacks on belt/backpack, first/last backpack slots,
exact deposits/drags, untouched belt data and compact/legacy container views.
Packaged backpack and actual chest/corpse input checks pass; rendered corpse UI
shows 22 empty backpack cells while the occupied toolbelt remains separate.
Follow-up with torch integration: the obsolete eleven-recipe assertion now uses
the declared recipe catalog; the full gameplay inventory UI passes 33/33.
The prior non-pass and wrong-mode invocation logs remain in the evidence;
[latest UI qualification](evidence/wooden_torch/qualification.json).
Evidence and latest visual status: [backpack separation](../issues/inventory-backpack-separation/README.md).

## E container toggle and grass pickup eligibility — 2026-10-26

E now closes open chest/corpse storage through the shared UI, consumes the event,
restores mouse/HUD control and cannot reopen the container on that same press.
Key echoes/releases are ignored; Esc/Tab remain supported. Grass joins bushes as
harvest-only. A native species-mask query skips those proxies for E before doing
intersection work, allowing stones/flowers/dropped items behind grass to be
collected. Preview and action share the mask; solid occlusion and raw harvesting
queries remain unchanged. No per-frame foliage scan or save-format change.

Debug/release vegetation DLLs and the PCK are rebuilt. Native overlap tests cover
exact rewards, unchanged grass, stale harvests, obstruction, invalid masks and
developer removal. Actual temporary-world input checks cover chest/corpse E
toggle, repeats, focused quantity input, no re-open and returned camera capture.
The corpse UI fixture does not requalify zombie death/targeting. Actual animated
grass harvesting is also checked; no player saves are selected. Latest player
visual review remains open. [Workflow evidence](../issues/world-interaction-hints/README.md).

## Quiet interaction hints and bush harvesting — 2026-10-26

Automatic ground labels remain for stones and flowers, but not grass, ferns,
twigs, bushes or boulders. Doors, containers, corpse storage, dropped items
and vehicles retain useful prompts. Eligible ground targets still take interaction
priority; harvest-only foliage is now skipped for E as described above.
Grass and low bushes require harvesting rather than E pickup, matching woody bushes;
existing durability, rewards, save data and developer removal remain unchanged.
Source policy/native collection and actual-world gathering, pickup and door
checks pass. Installed-package policy, 66 native woodland assertions and actual
gathering pass; no player saves are selected. Visual scope/evidence:
[interaction hints](../issues/world-interaction-hints/README.md).
The user rejected `6264d5ce`'s retained boulder instruction. The follow-up removes
that last automatic mining/harvesting hint and checks every large-species/mode
combination. Latest visual approval remains open; useful interaction categories
are preserved rather than suppressing all UI or collection.

## Saved pickaxe no-op — reproduced and fixed, 2026-10-26

Calm_Meadow's F5 position reproduced three accepted digs with no density change.
The small sphere repeatedly missed the remaining solid lattice samples beneath
the visible surface. Player mining now adjusts its centre minimally in the native
worker to include a nearby exposed sample; it does not enlarge every brush or
change generation, developer sculpting, grid placement or save formats.

The packaged saved-pose replay passes three actual animated clicks plus three
offscreen contacts: every strike changes terrain and matching collision. Animation
contact, single wear, resource accounting, protected/empty contacts, paged reads,
rejection recovery and binary roundtrips pass. Native debug/release each pass
137 assertions over 401 timed operations. Packaged saved-pose publication takes
13.777–50.444 ms in these six strikes, not an exhaustive performance guarantee.
Matching DLLs/PCK are installed; original save hashes remain unchanged. No new
world is needed. Harness-only failures and corrections are retained in
`evidence/terrain_editing/contact_mining/README.md` and `qualification.json`.
The rendering/focus-switch follow-up below remains explicitly deferred.

## Vegetation publication follow-up — qualified finite workload, 2026-10-26

Native slot/fade hash lookup, whole-group removal and bounded hidden GPU-page
retirement reduce the populated maximum-brush vegetation commit to 11.685 ms in
source and 13.014 / 11.679 ms in packaged repeats. All 72 integrated assertions
pass the unchanged 16 ms target. Removal is still immediate and exact; hidden
buffers count against the existing byte/page caps until actually released.
Complete maximum-volume terrain publication remains approximately one second,
not 11–13 ms. No generation, density, save-format or user-save change is involved.

Focused packaged 4,800 mixed edits plus sixteen large volumes pass: frame p99
17.987 ms, maximum 33.960 ms, zero runtime frames over 50 ms. Final ordinary and
coarse-parent arrivals pass unchanged 150 ms response/continuity and 20/50 ms
frame gates; maximum response gap is 104.790 ms. Release ownership, 235 placement
and 56 incremental-retirement assertions pass. Matching DLLs/PCK are installed.

Not universally resolved: the intermediate run retains a 21.290 ms vegetation
miss, a 20.287 ms arrival p99 miss and a 66.552 ms draw/presentation stall during
confirmed window switching. Another draw stall has no demonstrated cause.
Windows refused WPR profiling policy; no security setting was changed. Return
with a focused reproduction/permitted platform trace, correlate native and
world-stage timings, and retain unchanged performance gates. Multi-hour,
populated travel and other hardware remain unqualified. Two older vegetation
fixtures also fail against the baseline DLL and need current-contract refresh;
their controls and output-path errors are retained, not counted as passes.
Details and reproducible evidence: `evidence/terrain_editing/vegetation_pages/README.md`.

## Post-travel mining response — reproduced paths fixed, 2026-10-26

The recorded ~289 ms generator-1 case reproduces at 294.134 ms. The target mesh
was ready but hidden behind unrelated missing sibling coverage. The ordinary
stream now uses the existing native available-coverage policy, previously gated
to the regional renderer. Packaged first changes measure 92.370–108.616 ms in
three repeats, within the unchanged 150 ms gate. Existing visible parents still
remain until complete replacement; collision, atomic edits, distant transitions
and native coverage regressions pass. A packaged 1,200-edit stress run passes
frame gates (p99 17.136 ms, maximum 39.453 ms). The PCK is installed.

The separate generated-world failure (243.948 ms first change / 320.786 ms maximum
gap) rebuilt an already-visible 256 m owner for 182.766–223.114 ms. Coarse tiles now
use native 32 m-wide full-height columns; fine terrain remains unchanged. Edits
replace only affected columns, preserving outer geometry and collision atomically.
An empty affected-column list also now means retain, not rebuild the whole tile.
This additional bug appeared only after requiring a visible coarse parent in the
actual-input test; the simpler unloaded-destination pass was insufficient.

Three source existing-parent runs pass unchanged 150 ms first-response/continuity
and frame gates: first response 81.125–85.199 ms, largest gap 100.371 ms. A separate
Wild_Ridge snapshot also passes and original save hashes remain unchanged. Exact
fresh-geometry comparison, shared joins, cache restart, cancellation, atomic
collision and distant coarsening pass. The experimental all-LOD slab renderer is
still off; no generation, density or save-format change is involved.

The installed PCK passes three existing-parent repeats (82.227–98.075 ms first
response; maximum gap 109.311 ms) and the Wild_Ridge copy (82.999 ms first;
100.227 ms maximum gap). Captures confirm local excavation without removing the
surrounding target terrain; unloaded distant terrain remains a separate visible
limitation. The readback run is not a performance pass.
Final packaged 4,800-edit regression passes with p99 17.661 ms, maximum 33.760 ms
and no runtime frame over 50 ms; ordinary edit p95 is 35.461–51.285 ms.
The packaged matrix nevertheless retains one frame-only non-pass: unconditioned
generator-23 arrival has a 106.539 ms maximum response gap but p99 21.014 ms against
20 ms (maximum frame 24.321 ms). Cause is unassigned; return with native/render/OS
scheduling traces and unchanged frame gates. Do not call the entire matrix clean.
Three subsequent unconditioned PCK repeats pass all gates (84.501–104.220 ms first
response; frame p99 at most 18.436 ms), without explaining away that earlier miss.

This closes the reproduced arrival paths, not instantaneous whole-world loading
or universal performance acceptance. Multi-hour/populated travel, large cold
histories, other seeds/hardware and earlier intermittent render stalls remain open.
The maximum-brush vegetation gate is qualified by the follow-up above.
Retained failures, qualification and
reproducible commands: `evidence/terrain_editing/README.md`.

## Per-instance vegetation terrain response — 2026-10-26

Mining and terrain building now sample resident roots/stems against the native
field before and after the same edit, rather than waiting for whole-owner
resampling. Excavated/buried plants and trees disappear with terrain publication;
neighbour identities/poses/fades remain unchanged. Picking, collision and existing
removal storage follow the same deletion without inventory rewards. Native worker
filtering and local GPU-page reuse avoid per-frame forest scans and replacement
of unaffected render owners. No user save or generation profile was changed.

This closes the previously recorded delayed resident-vegetation reconciliation
path, not all terrain/performance work. The 18,517-instance maximum brush improved
from 32.514 to 17.980 ms vegetation publication in the packaged test but still missed
the unchanged 16 ms target. All 71 functional integrated checks pass; the packaged
1,200-edit endurance passes 35 assertions with p99 17.467 ms and no >50 ms runtime
frame. Small tool vegetation publication measures 0.263–0.777 ms. These measurements
exclude startup stalls and are not universal performance acceptance.
The later follow-up above passes the maximum-brush gate with exact survivor and
byte-ownership checks. Earlier intermittent render stalls remain open; further
attribution needs native/platform evidence and unchanged frame/latency gates. Ordinary player edits,
full save-state restoration and published render identity are tested separately.
Packaged results, scope and retained failures:
`evidence/vegetation_terrain_support/README.md`.

## Terrain editing stress campaign — 2026-10-26

Fixed the unsupported 0.25 m developer brush control, nonmutating rejections that
disabled the terrain world, and allocator-failure corruption of voxel-column
membership / paid-stamp replies. All 704 allocator attempts pass with unchanged
successful fixture hashes. Corrupt storage and partially applied groups remain
fatal save-protection cases, not falsely claimed rollback successes.

Native volume/history checks cover 7,251 operations, exact saves, capacity and
smaller-edit recovery; integrated tests cover held sphere/box/sculpt/voxel tools,
paid materials, road grading, terrain/water interactions and vegetation. Target
mesh priority now works in the default renderer. Ground-cover owner retirement
is bounded across frames; development tool refresh no longer draws and discards
inventory presentation. Evidence and retained failures:
`evidence/terrain_editing/README.md`.

The final source suite passes 25 cases and retains the first-arrival failure.
The 4,800-edit rendered run (grass/trees active, entities disabled) passes unchanged
frame gates including tool switches: p99 17.171 ms, maximum 40.484 ms, no >50 ms
frames. Ordinary edit-publication p95 is 35.52–50.81 ms; all twelve rounds retain
966 authored pages. Native release volume/history checks pass. These are finite
current-laptop measurements, not multi-hour or universal performance acceptance.
Packaged core/54 placement/37 developer-belt checks pass. A quiet 1,200-edit PCK
run also passes frame gates (p99 16.995 ms, maximum 45.505 ms), but two earlier
PCK runs retain 105.619/81.805 ms draw-span stalls whose root cause is unassigned.
Keep render/presentation profiling open; the later pass does not erase them.

The readiness and coarse-column follow-ups above close the reproduced absent-root
and existing-parent arrival gaps, not finite unsaved-page limits, multi-hour /
populated / larger cold-save or lower-end qualification. Large 64 m edits remain
asynchronous but can take roughly a second to publish. Revisit broader
qualification with staged histories, explicit storage ownership and retained
frame traces; do not call all terrain editing universally fixed. Player saves
are untouched; terrain-grid generation/contact remains separately unresolved.

## Black mining-face lighting repair — 2026-10-26

Latest recurrence: Hidden_Hills' backup root reproduces the new black recess;
18 of 23 nearby zero-sky vertices also see no sky with 256 diagnostic directions.
Disabling cached sunlight does not repair it. Local diffuse-probe trials were
visually insufficient and reverted; native code/DLLs remain unchanged. The user
now explicitly permits faint visibility even in sealed caves, superseding the
strict-darkness policy described in the earlier history below.

The terrain shader floors its existing fill multiplier at 0.12. This adds one
maximum operation, no new baking, rays, textures or passes; ordinary nonzero sky
shading above the floor, real lights and distant tree shadows remain unchanged.
It is a gameplay readability floor, not bounced GI. Zero restores the old policy.
Source and installed-package same-save captures show texture in the recess with
identical density hashes and untouched saves; zero-light GPU controls pass.
Packaged contact mining passes 137 assertions; the 1,216-command rendered workload
passes unchanged gates (frame p99 17.084 ms, maximum 24.491 ms, no >50 ms frames).
Latest visual acceptance and broader cave/material/hardware qualification remain
open. Return on new dark-face reports with matched no-lamp/lamp and raw-visibility
captures, preserving performance gates. Evidence and rejected/failed trials:
[readability follow-up](../issues/terrain-mining-dark-patches/readability/README.md).

Earlier repairs and their original qualification follow:

Reproduced the Wild_Ridge excavation in an isolated read-only copy. The faces and
textures were present; cached sky visibility was falsely zero. Lighting treated
exact-zero excavated samples as solid during probe placement and followed a fixed
smoothed normal into neighboring rock. Native projection now follows the local
density gradient, stops at cleared zero samples/cell boundaries, and has a bounded
same-surface air-corner fallback. Connected-probe reuse uses the same air convention.
No terrain geometry, save schema, global brightness or per-frame shader work changed.

The saved view is repaired in source and packaged checks. Native regression repairs
44 previously buried probes and preserves 49 zero-air starts; 19/21 existing
lighting/LOD/cache assertions pass, including sealed caves remaining dark. Both
native builds and the package are installed; source-save hashes remain unchanged.
Evidence: `evidence/mining_darkness/README.md`.

The later Hidden_Hills F5 report exposed a separate failure: twelve sky directions
miss narrow steep openings, and a dark shared probe suppresses nearby visible sky.
Near edited density pages, all-blocked samples now refine with 64 hemisphere rays;
zero sky is reused only at the identical origin. A bounded exact-position cache
retains bit-identical results and is invalidated by edits. Untouched cave regions
keep the existing budget; ordinary open-air terrain keeps its fast path. This is
native worker-time baking, not new per-frame rendering or a global ambient floor.

The saved black band is visibly repaired in source and matching packaged captures,
with identical density hashes and unchanged original saves. Narrow-shaft/sealed
chamber/cache tests pass 20 assertions at O2 and O3; existing lighting/LOD suites
pass 19 and 21. Saved 32 m patch cold builds measure 5.49–5.60 ms versus baseline
4.81–4.98 ms. Packaged contact mining passes 137 assertions; a 1,200-edit and sixteen
large-volume run passes existing response/frame gates. Both DLLs/PCK are installed.

The first unrestricted refinement trial was rejected for a large cold/warm cave
cost and failed reuse check; retained in `evidence/mining_darkness/refinement/README.md`.
This closes the reproduced false-black face, not all possible cave lighting:
very small openings can still evade finite samples, and untouched caves retain
the old approximation. Full bounced GI is not implemented. Revisit with a saved
viewpoint, diagnostic sky/albedo views and unchanged performance gates if another
false-black report appears. The user reported improved appearance on 2026-10-26
("I think it's better"), not universal cave-lighting acceptance. The separately
deferred render/focus-stall investigation remains open. Current visual summary:
[terrain mining dark patches](../issues/terrain-mining-dark-patches/README.md).

## Player movement, map, graphics and placement workflow — 2026-10-26

M map allows walking without pausing encounters or permitting map clicks to attack
the world. ESC adds one Graphics fullscreen/windowed control and direct Save and
quit. Hold backtick shows the fly action wheel in gameplay without changing the
development belt. Ctrl crouches the native capsule/eye, checks standing clearance,
and uses a cached bent-leg third-person pose rather than the GLB's standing
"Crouch" placeholder. Sharp-contact sliding is improved without noclip/teleport
escape; swept stair and wall/ceiling restrictions remain.

Vegetation has actual-species ghosts for valid/rejected/updating spots. Moving
block outlines no longer wait on a stale timer or disappear behind their own soil
overlap. Hold-RMB terrain placement submits paid samples as native edits complete,
with bounded input and an amber pending marker. This does not alter or close the
unsolved terrain/road generation contact problem. Corpse/chest capacities are now
8/16 native slots; old occupied overflow remains accessible without truncation.

Source workflow, capacity, low-ceiling/sharp-contact, 54 terrain-preview, cottage
stairs, map-travel and corpse save/reload checks pass. Debug/release builds and
23/13/29 release storage/drag/transfer assertions pass. A Windows engine transition
anomaly is reproduced: the windowed control falls back to a decorated maximized
window when normal windowed requests re-enter exclusive fullscreen. One native
window is retained. Evidence, packaged checks and rejected diagnostics:
`evidence/player_workflow/README.md`.

Packaged workflow/terrain checks pass 22/22 and 54/54; corpse contact retains all
14 joints and returns all 15 bodies to sleep, and actual loot/save/reopen passes
18/18 plus 9/9. New stance/capacity/movement fixtures also execute successfully
against the release DLL. Final windowed-policy reapplication is idempotent, so
scene startup does not bounce an already-windowed game through fullscreen again.

Remaining qualification is aesthetic crouch-walk/attack motion, sustained
edit-heavy/lower-end performance, and any newly reported trapped geometry case.
Return with physical/input/rendered reproductions and measured frame traces;
do not declare all collisions or terrain-building performance universally fixed.
Visual/player acceptance remains separate from engineering checks.

## Corpse contact and restoration repair — 2026-10-26

Historical scope; default-solver/contact/walk-over results are superseded by the
2026-10-28 queued follow-up above and its linked tracker. Retain the earlier
save/reopen evidence without claiming it was repeated under the new solver.

The intact-corpse vibration/explosion report exposed asymmetric player collision,
ragdoll joints deleted during sleep and joint-frame disturbance across menu
suspension. Native rest now keeps joints connected, wakes the articulated group
on real contact/impulses, and recognizes supported stationary poses without an
unconditional timeout or velocity clamp. Player stair assistance cannot treat
limbs as treads; corpses are not moving platforms. Active CCD remains enabled.
Six-axis angular recovery is gentler; linear locks and disabled death motors stay.
Loot freezing retains physics-space registration and authoritative velocities.

Fresh-process inspection also caught a saved-corpse defect missed by the old
byte/residency-only test: native collision fitted the standing skeleton while the
script used the saved lying pose. Restoring the skeleton before native death
capture/fitting fixes the offset and sinking without changing save schemas.
Missing limbs stay missing. Existing player saves remain untouched.

Native debug/release builds, 50 release anatomy checks, 39 physical-region checks,
alternate-pose reactivation, source forest contact/landing/loot/wake cycles,
ladder/cottage/zombie stair regressions, 43 source world-combat checks and 18/9
source lifecycle checks pass. The lifecycle now also verifies visible targeting,
rest and physical reactivation after reopening; severed-corpse restoration retains
and settles twelve bodies. The final package passes all fifteen contact phases
(14 joints retained, 15 bodies asleep, peak anchor error 5.409 mm), 43 world-combat
checks and 18/9 lifecycle checks. Export/startup passes with matching native DLLs.
The restored-corpse capture was inspected. Evidence and retained failed runs:
`evidence/zombie_corpse_contact/README.md`.

This supersedes the old six-second forest settling failure for the tested fixture,
not all varied-terrain/endurance coverage. Earlier animated-hit failures (6 and 11
assertions in two packaged runs) remain retained; later traced graphical checks
pass, but their earlier cause is not assigned. Return if those failures recur with
the new cancellation/focus trace. Wider qualification is now tracked in
`../issues/zombie-ragdoll-stability/README.md`: the expanded campaign exposes
real initial-impact stretch and dense-pile instability, not universal resolution.
Small support withdrawals and cross-owner contact islands have native corrections;
the new tests retain their failed gates. Close the remaining varied-pose/terrain,
extreme-impact and lower-end/endurance scope only with repeatable physical/contact/
rendered evidence. Player acceptance is still separate.

## New saved shoulder failure; universal contact is not achieved — 2026-10-25

The user rejected another deeply embedded block in GridPreference_1703_2756a200
and saved the exact position. Read-only reproduction at (953,35,1137) measures
ground heights 35.298618–35.398205 m across nine collision samples. Base 35 gives
39.82 cm maximum burial; base 36 would give 70.14 cm maximum air gap. Neither
integer cell satisfies the existing diagnostic 10 cm gap / 25 cm burial limits.
This is a genuine failed contact, not stale terrain, a missing toggle or a mesh bug.

The aim is 3.55 m from a 3 m half-width settlement road, inside its 5.5 m soil
support bed. Every neighboring curved stamp evaluates the same designed grade
there, approximately 35.35 m. It lies on the smooth descent between integer-level
streets. This particular failure is not caused by different road stages overriding
each other: the shared grade itself passes through a non-fitting elevation.
The earlier analytic road screening did not cover this shoulder footprint.

General rules exist, but remain preferences rather than an enforced final-surface
contact contract. Terrain eligibility fades out on slopes; road optimization has
fixed entrance grades, curvature and earthworks constraints. Their error reduction
does not establish universal contact. Future work must measure the final composed
surface, including shoulders, yards, foundations, crossings and natural terrain,
instead of substituting road-centerline success or selected screenshots for it.

There is also a real feasibility limit: a smooth surface crossing a one-metre
height interval must pass intermediate elevations that fit neither adjacent
integer base shallowly. No amount of longer/softer interpolation removes that.
Universal softening remains a useful objective; universal shallow contact cannot
be promised while also retaining the exact metre lattice and continuous slopes.
See the explicit feasibility contract in PLACEMENT_STANDARD.md. Do not conceal
this conflict by burying blocks further, mutating terrain on placement, adding
supports, turning the world into stairs, or changing the grid without approval.

No production geometry/default change was made for this diagnosis. The saved case
and Wild_Hills remain byte-identical. The audit now accepts an explicitly named
review world, retains unique evidence, evaluates full piecewise stamp curves, and
reports whether *any* integer base can meet the contact limits. Evidence:
`evidence/connected_grid_roads/rejected_shoulder/`. The broader acceptance item
remains open: prerequisites are an explicit feasible treatment of
transition zones and final-surface-wide quality coverage; completion requires
multi-seed rendered/collision evidence including this case, not another spot fix.

Following the request for generation-internal rules, a shared native contact policy
and experimental footprint-aware road recipe are now implemented. This uses the
existing native planning iterations and earthworks bake, not a post-generation
repair scan. Natural terrain math is extracted unchanged; it is not a new terrain
improvement. Road/support descriptors share their actual bed widths, and native
constraints evaluate nine-point building footprints before baking. Binary recipe
v4 / road_grid=3 was initially isolated from default mode2; old recipe identities remain.

Targeted debug/release, three-seed plan/cache and full creation/reload checks pass.
The separate review has 44/45 passing collision footprints, but this shoulder is
still rejected at 30.12 cm burial (previously 39.82 cm). Same-footprint support
coverage improves modestly across all three seeds. No quality threshold was raised.
The candidate was initially kept optional. The user's subsequent explicit request
promotes this measured improvement to the new-world default, not to a finished
universal solution. The existing road toggle still disables it; terrain preference
remains separate, and saved v1/v2/v3 worlds are not migrated.
The creation UI groups both enabled controls under Building-grid fit; the existing
placement preference has a matching group in ESC. No new toggle or placement
behavior is introduced, and saved player preferences are respected.
Measured added cold planning cost is 94–182 ms, with no new loading stage
or per-frame grading. Warm plan reuse takes 51–125 ms. Evidence, rejected trials,
remaining coverage and reproduction: `evidence/generation_contact_native/README.md`.
Return trigger remains final composed-surface/transition treatment and multi-seed
collision/rendered acceptance. Shared code and a faster cache do not close it.

## Connected road grading implemented; broader fit still incomplete — 2026-10-25

The audit-only stopping point below is superseded by working native generation
changes, not a targeting adjustment. A bounded graph solve now chooses adjoining
road heights together, surveys the full road width, and constrains the resulting
cubics to 20% grade and 0.04/m curvature. Infeasible adjustable regional corridors
request up to four alternate native routes instead of silently keeping the failed
road. Seed 9137 exercises that route replacement. Protected lots/entrances and
trusted plate cells remain unchanged; existing saves are never regraded.

Before the footprint-default approval above, new worlds used durable recipe v3 /
road_grid=2 when the existing road preference toggle was on. Off is unchanged.
Legacy recipe v1 and v2 retain their identities
and algorithms. Terrain preference remains the existing separate 22/23 option;
no per-placement terrain modification, foundation supports, lattice offsets or
larger burial allowance are introduced.

Three-seed planning and debug/release native checks pass. At the exact 2,037
seed-1703 audit footprints, unfit cells decrease from 1,009 under the previous
normalizer to 646 (unmodified roads: 1,136). Regional failures decrease 782 to 406;
settlement failures increase 227 to 240, still better than unmodified 265. Do not
hide that regression or claim every location improves. Seed 42 improves 688 to
470 against unmodified roads. Seed 9137 requires a new route: fresh coverage is
634/2,009 unfit, versus original 973/1,874; the changed route must not be presented
as a like-for-like count of the same cells. Native collision tests additionally
cover 1,209 rays across three lanes of the reported regional corridor.

The universal shallow-contact requirement remains incomplete. Smooth changes
between integer elevations still have non-fitting intervals; protected entrances,
shoulders, crossings, offroads and broader natural-terrain coverage need further
work. Human visual acceptance is pending. Return trigger: this connected solver
is now available, so continue with transition/settlement-fit improvements measured
against the same footprint contract, plus actual baked collision and on-foot
review. Do not increase burial limits or treat skipped/missing samples as success.
Evidence and current playtest details: `evidence/connected_grid_roads/README.md`.

## Prior grid-preference rejection and diagnosis — 2026-10-25

The user supplied another failing regional-road screenshot from the default-on
GridPreference_1703_f3de49d9 playtest. Read-only reproduction at the saved position
confirms the ordinary green cube target at (1076,47,838) is buried 42.30 cm. The
physics surface is 47.3756–47.4230 m across its nine support samples. This is not
a stale preview, rendering error or different save: the planned road height at the
aim point is 47.40881 m and physics hits 47.40873 m.

The relevant 101 m regional segment remained unchanged. An isolated call through
the production normalizer reports `changed=0, earthwork_skips=1, ok=true`. The
current algorithm falls back to the old road instead of solving/replanning that
corridor; the separate 60 cm placement allowance then accepts deep embedding.
It also freezes each original segment endpoint and has no building-footprint
quality objective. Passing curvature/cut/fill tests is not a grid-fit guarantee.

A whole-network analytic screening at the same 2,037 integer footprints finds
1,009 still cannot meet both 10 cm gap and 25 cm burial limits at any integer base:
227/769 settlement and 782/1,268 regional samples. Road normalization reduces that
count from 1,136, but the remaining failure rate rejects general acceptance.
This is a profile-screening result, not collision coverage of every shoulder,
intersection or cell. Actual collision is verified at the saved player target.

No new terrain, road, placement or default change is made by this diagnostic.
Both source saves remain byte-identical. A new independent audit records explicit
quality rejection instead of treating a successful diagnostic run as quality PASS.
Evidence: `evidence/grid_network_audit/README.md`.

Follow-through: the connected native grade solver and bounded rerouting described
above now replace this fallback for new road_grid=2 worlds. Shared-node solving,
multi-seed footprint screening and baked collision are implemented. This closes
the missing-implementation item, not the remaining world-quality requirement.
Continuous rises still cross non-fitting heights; making them longer alone cannot
remove that limitation. Flat frontage terraces remain rejected as a general answer.
Full-network transition quality, protected settlement fit and landscape character
remain incomplete and require review beyond the original fixtures.

## Bidirectional grid preference; visual acceptance still open — 2026-10-25

The user rejected the contact-first revision: it removed sampled gaps by burying
some cubes almost completely. That is a failed result, not an accepted trade-off.
Its images and measurements are retained in
`evidence/grid_preference/rejected_contact_first/`. The unrestricted downward
snap is removed. Small gaps must not trigger nearly one-metre burial.

New-world generation now has separate default-on terrain and road controls.
Native terrain profiles 22/23 widen smooth grid-height levels, then correct small
remaining height errors in both directions toward integer height plus 8 cm.
Profiles 20/21 and existing saves remain immutable. The road option uses bounded
native cubic grading, protects entrance intervals rather than skipping whole roads,
and retains ordinary full-width sampled cut/fill limits. Neither option alters
terrain when a player places a block. Buildings and plates remain ordinary parts.

An independent session toggle enables bounded embedding preference. It cannot
replace a gap of 10 cm or less with deeper burial, or bury a cube more than 60 cm.
This is a safety ceiling, not a claim that 60 cm is acceptable visual quality.
Both gap and burial are measured in the review; provisional review thresholds are
10 cm gap and 25 cm burial. User acceptance, not engineering pass status, decides
whether this version is good enough. Universal shallow contact on continuous slopes
is not established. Do not describe these defaults as perfect block fit everywhere.

The latest separately generated seed-1703 review passes both contact limits at
all 43 old-case footprints: road gaps are 0–4.50 cm (1.95 cm mean, zero burial);
the old natural case has zero gap and 8.01 cm burial. Inspected engine renders
show substantially better contact without hiding the cubes. An intermediate
14-footprint road-edge failure (12.93 cm gaps) came from sidewalk-bed cuts; the
road option now makes those cuts shallower without moving any trusted plate.
Full generation/save/reload passes 31 checks, including all three approved
buildings. Automatic review confirms Wild_Hills and the review save unchanged.

This does not close general world quality. The wider analytic four-seed survey
still has 1,110 of 5,269 gentle-terrain candidates with gaps over 10 cm (previously
1,459); only 3,441 meet both limits (previously 2,693). Human acceptance remains
pending. Remaining: qualify these transitions, other roads and edited terrain,
and review populated on-foot/vehicle travel and long-run cost.
Revisit any location failing either contact threshold rather than
silently accepting floating or hidden cubes. Closing the general requirement needs
multi-seed rendered collision/contact evidence and the user's visual acceptance.
See `evidence/grid_preference/README.md` for the current measurements and failures.

## Earlier opt-in submergence and gentle road-cut prototype — 2026-10-25

Historical entry below; the current direction and controls are described above.

The user asked to prefer submergence and consider gradual road corrections where
blocks would otherwise be buried too far. This is now an isolated native preview,
not a generation default or a finished Create World option. Normal gameplay stays
on the original rules. The rejected frontage-road scene/banner remains removed.

Native targeting can choose the lower existing cell for full cubes, using the
same nine footprint rays, a provisional 0.60 m maximum burial and a burial/gap
trade-off. Adjacent faces stay in their exact cells; thin shapes and objects are
unchanged. No supports, offset blocks, terrain poking or retroactive block moves.
The native generation experiment smooths bounded road cuts over several metres,
anchors original segment joins and preserves flat sections. It is called only by
the preview adapter/tests, before a normal density bake; no per-frame road work.

At 42 actual collision footprints on the Wild_Hills/1703 road, average air gap
falls from 31.1 cm to 8.6 cm, and gaps over 50 cm fall from 13 to zero. The cost is
up to 57.5 cm burial; the worst remaining gap is still 43.2 cm. Most improvement
comes from targeting. This short road's gentle correction is only 1.81 cm; it
reduces worst burial from 59.3 to 57.5 cm, not to a shallow-contact guarantee.
Inspected engine images show this trade-off. The existing saved floating brick is
deliberately unchanged. All 291 original save files remain byte-identical.

Engineering checks cover bounded deterministic profiles, preserved junctions and
flat streets, binary density roundtrip, actual placement and floating/partly buried
face adjacency, default support rules, world recipes, and trusted paving. Debug and
release DLLs build. Human visual acceptance is **pending**, not implied by tests.
See `evidence/road_burial_trial/README.md`, including the early failed check.

Before production integration: approve/tune the visible burial allowance; validate
full-width natural cut/fill budgets and building/plate/entrance reservations across
multiple seeds; check traversal and fresh-process complete-world restoration;
reduce or justify the increased bake stamps (316 to 1,178 in the trial plan); then
add an explicit off-by-default recipe field/UI, binary persistence and cache key.
Return to these gates after visual review. Long-run performance, all-road contact
and terrain outside roads remain unqualified. This commit completes a testable
prototype, not those production requirements.

## Original behavior restored; frontage experiment rejected — 2026-10-25

The user rejected the frontage preview as a solution to terrain/block mismatch
and requested the original game and removal of its preview label. The temporary
review was closed normally. Its scene, banner, launcher and tests were removed;
native generation source and both terrain DLLs were restored to the pre-preview
baseline. Normal roads, placement, accepted buildings and the installed gameplay
pack remain unchanged. All 291 Wild_Hills source files were unchanged when the
interactive preview closed.

The near-level street approach may be relevant later as a local town road type,
not a general fix and not an approved default. Evidence remains archived in
`evidence/road_frontage_trial/README.md`; implementation can be recovered from
commit `bdb1c501` only if explicitly revisited. Passing contact measurements did
not establish user acceptance. Do not launch or promote that preview again as
the requested solution.

The user's new preference is some submergence rather than large floating gaps.
No new burial/targeting rule is silently enabled during this restoration. A
future explicit placement preview should compare lower existing grid cells with
the current upward choice, retain exact grid adjacency and intentional floating
builds, and show burial depth across slopes/terrain joins before approval.
Automatic supports and placement-triggered terrain filling remain rejected.
The mismatch is still unresolved; the prior whole-world, traversal, reload and
performance gates remain open rather than being satisfied by the rejected trial.

## Road-grid preview and loaded-world HUD identity — 2026-10-25

The user rejected automatic foundation blocks beneath player-placed blocks as
the wrong visual/design solution. The uncommitted review scene, placement
override, test and launcher have been removed. Do not reintroduce automatic
supports or terrain filling on placement as a substitute for better generated
roads and terrain. Normal placement, the block lattice, accepted buildings and
saved worlds remain unchanged; this experiment never entered gameplay defaults.

Local diagnostic evidence remains under `reports/road_foundation_review/`:
`78f66d8fa1bb41babdb36b3a1e08c3f6` failed on an unsupported test-fixture method;
`0b3801c01a2d448bab47b8eb025b032f` passed the corrected interaction checks and
confirmed all 291 source-save files unchanged. Those checks do not override the
user's rejection. A small in-memory near-level road sample in that run is not a
frontage-aware generator implementation or approval of the road layout.

The subsequent frontage-road preview was also rejected as a general solution;
see the restoration and updated placement preference above. Terrain-fit,
multi-seed, traversal, reload and performance gates remain open; no
automatic-foundation follow-up is planned.

Follow-up long-rise study: a native 1 m rise spread across 100 m still leaves a
42.6 cm midpoint gap under the unchanged grid rules. A 100 m near-level stretch
varying only 10 cm above an integer grade instead gives all 99 sampled footprints
contact, with at most 15.04 cm burial. See
`evidence/road_grid_trial/long_rise_study.md` and its four-panel engine render.
This supports planning long near-level building streets, not claiming that a
gentle continuous climb solves fractional heights. The subsequent four-house
frontage preview is tracked above; generation defaults, saves and the earlier
experiment remain unchanged.

The HUD now identifies the actual loaded slot and seed in one small line.
The Wild_Hills/1703 read-only audit confirms integer street nodes do not make
intervening ramps block-level, and base-terrain terracing does not cover baked
roads. Existing saves and default generation remain unchanged.

An explicit native road-grading experiment is available only through
`tools/check_road_grid_preview.py`, not normal generation/loading. It reuses
editable volumetric terrain and fixed grid targeting; no new plate kit or
continuous sidewalk mesh. The tested left brick's 86 cm gap closes, but a
42-footprint survey improves only from 19 to 21 footprints within 15 cm; eleven
still exceed 50 cm. **Not accepted, not a complete road fix, not default.**

See `evidence/road_grid_trial/README.md` for limits, actual engine comparisons,
source-preservation checks, retained fixture failures and the extra bake-command
cost. Further frontage-aware grade planning, whole-footprint earthworks validation,
all-road/multi-seed coverage, traversal, complete-world reload and performance
evidence are required before production integration. Return to these gates after
reviewing the preview; do not treat this prototype or a commit as approval.

## Loading and photograph cursor ownership fixed — 2026-10-25

Offscreen photograph worlds were capturing the process-global cursor when their
loading completed or their map/menu closed; the visible generation screen released
it again each frame. This explains repeated recenters without extra Godot windows.
All player-flow mode changes now use a root-viewport ownership boundary, ignore
unchanged modes and reject hidden-world requests. Generation presentation no
longer forces mouse mode each frame, and background job cleanup no longer restores
a cursor state it never owned. No generation layout or saved-world data changes.

The reproduced hidden-world failure is fixed in source and exported pack (11
checks each). Default connected generation, all three photographs, cancellation,
play and return pass 15 checks with exactly one capture at playable handoff.
Three-photo refresh/normal session flow passes 24 checks with zero photograph
mode changes; Alt-Tab and modal UI regressions pass 29 checks. Native window
handles and job PIDs remain stable; OS sampling observed at most one concurrent
Godot. User mouse movement remains allowed; earlier stationary-pointer fixture
failures and their explanation are retained in
`evidence/loading_mouse_ownership/README.md`. Broader unfinished work below remains
unchanged; this is not whole-project or universal performance acceptance.

## Approved-building readiness audit and destination-loading fix — 2026-10-25

The user's interruption/readiness audit confirms A2, B1 and B2 are integrated;
no additional unapproved building redesign is made. Default two-settlement
generation, native road-plan identity, all three exact approved building records,
destination streaming, saving and selector reopening pass 31 checks in one window.
Only isolated audit saves are created; existing player worlds remain unchanged.
See `evidence/approved_building_readiness/README.md` for commands and retained failures.
The six-district, 68-building custom-world roundtrip also passes 30 checks.
The pack is rebuilt; exported startup and the 25-check packed teleport regression
pass. This qualifies the approved-building playtest path, not all historical work.

The audit found a genuine loading error during travel to a distant building:
old encounter navigation interests remained outside the native planner's budget
after player focus changed. World teleport now clears the shared residency
coordinator and its consumers before changing focus. The exact Ctrl-click
regression fails before the fix and passes 25 checks after it; destination
navigation resumes without disabling validation or changing native budgets.

The previously recorded settlement-capacity/preset fixture failures are also
closed: old assertions predated tower stair rails and later building revisions.
Current source-count arithmetic preserves the fixed five-cottage/three-tower
preset and adds the exact safe/overflow attachment boundary. Both suites pass;
their original failures remain available. This closes those specific stale tests,
not every test or every world-quality/performance milestone below.

## B2 roof approved; both shop designs integrated into generation — 2026-10-25

The user explicitly approved B2: "i approve this roof." Its exact 1,028 native
block records and attached objects are copied into the production
`village_shop_thin_roof_b2.tres`. New `village_shop()` instances use B2 with the
same public name, while `legacy_village_shop()` preserves B0 for historical
comparisons. Existing saved buildings are not migrated. The comparison keeps
original B0 on the left and approved B2 on the right. Walls below eaves, floor, partitions, steps and attached objects
stay unchanged. Thin native slope/ridge/seam blocks replace the chunky roof/ridge;
the upper gable backing follows A2's timber construction. Front/back roof overhangs
extend one grid cell, but the foundation is unchanged. Every roof piece retains
independent grid ownership. B1's approved hipped-roof geometry remains unchanged.

Evidence: `evidence/shop_roof_b2/README.md`. The graphical comparison passes
26 checks, fresh-process compound restore passes 3, and A2 comparison regression
passes 16. Exterior, underside, edge and one-block-removal images were inspected.
These verify the isolated review, not terrain integration or populated performance.
Launch `python tools/review_modular_buildings.py --shop-roof` for the comparison.

The preceding B1 request is resumed: each newly generated market now has one
gabled B2 shop and one hipped B1 shop, instead of two identical gabled shops.
Neighborhood shops use B2; worlds without a market do not automatically get B1.
Both derived placement-plan cache versions advance to 5 so enlarged roof
envelopes are refitted. Saved-world formats and existing worlds do not change.
Current integration evidence is recorded in `evidence/approved_shop_generation/README.md`.
This closes the recipe hookup, not general settlement/world-quality acceptance;
arbitrary roof pitches, structural collapse and long-run populated performance
remain separate unfinished requirements.

Integration checks pass: exact source/PCK prefab/native market placement,
foundation/road probes, custom-plan cold/warm caches, production six-district
generation/save/reopen, and a separate read-only populated traversal of B1 and B2.
The latter checks every approved stored cell, opens doors through gameplay and
walks street-to-stores-and-back. The saved root hash remains unchanged.
Inspected final generated-world images are in the integration evidence. Short
1920×1080 capped wall-clock samples measure p95 17.363/17.224 ms and worst
19.710/19.934 ms (B2/B1); these are not a sustained-60-FPS or headroom guarantee.
Initial wrong-load flags and the reduced-systems probe remain documented rather
than being counted as populated performance evidence.

## A0 thin-roof revision A2 approved as cottage default — 2026-10-25

The user explicitly approved A2: "I approve this roof, seems better."
The exact reviewed blocks and attachments are now copied into the production
`cottage_thin_roof_a2.tres`. New enclosed cottages, including recipes that compose
that cottage, use A2; raw legacy templates and already saved buildings are not
rewritten. The public prefab name and construction-palette index remain stable.
Both derived placement-plan cache versions advance to 4; canonical world storage
does not change. The historical comparison explicitly uses the preserved A0 recipe,
so neither A0 nor rejected A1 silently changes when the production default changes.
Launch `python tools/review_modular_buildings.py --roof` for A0 on the left and
approved A2 on the right, including an individual roof-block removal demonstration.

Four new native shapes (IDs 15–18) form a continuous 45-degree shell: thin slope,
slope seam infill, thin ridge and ridge seam infill. The 1/8-metre vertical skin
is split exactly at grid boundaries; no mesh extends out of its owning cell.
Each part retains independent placement, damage, removal and binary save identity.
Cached native templates and the existing worker/collision/query paths handle the
geometry; no per-block nodes or runtime scripted roof meshes are introduced.
Existing shape IDs and geometry, including approved B1, remain unchanged.

The cottage keeps its original footprint, walls below the eaves, stairs, rooms
and exact attached objects. The upper gable backing is rebuilt as continuous
timber, not a staircase of alternating exposed wood wedges and brick. Tiny seam
cells complete the overhangs; the original solid walls are not replaced with
those slivers. There is no A1 porch or unrelated house redesign.

Engineering and inspected comparison evidence: `evidence/cottage_roof_a2/README.md`.
Approval/default integration evidence: `evidence/approved_cottage_roof/README.md`.
The explicit roof-design approval gate is closed. Generated terrain fit,
populated-world routes and sustained performance remain separate acceptance
requirements, not implied by adopting this roof in future cottage recipes.
Return to those checks before declaring generated settlements accepted; require
street-to-interior traversal and populated-world frame-time evidence.
This solves the reviewed 45-degree shell, not arbitrary/shallow pitches,
automatic structural collapse or whole-city quality.

**Verification:** 32 approval/default checks pass in both source and exported
game, including exact approved geometry, independent instances, rotated footprint,
native placement and compound restore. Custom recipe cold/warm caches and both
historical comparisons pass. At this milestone two older fixed-count settlement suites were
failing, including when rerun against historical A0: the tower-only attachment
count in `settlement_capacity` and mixed-layout count in `settlement_presets`.
Their failures and the corrected new-fixture failures are retained in the approval
evidence. The subsequent approved-building readiness audit above reconciles the
source-count expectations, strengthens the boundary checks and passes both suites.
That does not imply every settlement test or world-quality gate is complete.

## Building review decision: Shop B addition only; cottage rejected — 2026-10-25

The user's review supersedes the pending decisions below: **Village Shop B R1
(B1) is approved only as an addition to the existing designs. Cottage A R1 (A1)
is rejected.** The original cottage's chunky roof is also disliked. Approval of
B1 does not approve A1, the old cottage roof, or a replacement for either original.

The exact B1 records and model attachments are copied into
`addons/structures/prefabs/village_shop_hipped_r1.tres`, with explicit approval
metadata, and appended to the construction palette as `Village shop B / hipped
roof`. Old prefab indices, original recipes and existing saves are not replaced.
At this earlier milestone B1 was a palette addition only. The subsequent B2
approval and B1 market integration above supersede that restriction, with separate
terrain-fit, placement, saved-world and traversal evidence. The original palette
checks alone do not qualify generation.

The default review is now one signed walk-around scene: A0 original cottage,
B0 original shop, B1 approved addition. It starts at the shops; A1 is not placed.
The explicit `--comparison` mode retains the historical two-pair viewer with
correct rejected/approved-addition labels. Review scenes do not read/write player
saves and stay excluded from exports. Native cells own the buildings, signs and
trusted plate paths; native grounded movement handles the review character.

**Roof work updated:** A2 above implements native 45-degree thin roof/transition
pieces and is explicitly approved as the new enclosed-cottage default.
Exterior/underside/join/removal, collision and save evidence accompanies A2;
existing saved buildings and historical A0 comparisons remain intact.
Shallow-pitch families and settlement-wide acceptance remain unfinished.

Verification and retained failures are recorded in
`evidence/approved_shop_review/README.md`. The first walk-scene test exposed an
Esc-resume blocker, corrected by handling Esc before focused menu controls. A
later visual-refinement run was interrupted and is not a pass. Neither isolated
walking nor palette integration establishes generated-world quality acceptance.
Two replay runs also missed injected E input while desktop focus was uncontrolled;
their logs are retained. The final fixture explicitly restores simulated focus
before injected keys and passes 60 checks. This qualifies input/focus handlers,
not an operating-system Alt+Tab end-to-end test. Palette checks pass 12 assertions
in both the source game and exported PCK; the historical comparison passes 41
headless checks plus three exact fresh-process restore checks.

## Two modular building proposals ready for review — historical, superseded

The user asked for whole-building demonstrations rather than testing loose shapes.
`reviews/modular_buildings/` now contains baked, review-only R1 alternatives to the
existing furnished cottage and village general store. The comparison viewer shows
unchanged originals on the left and candidates on the right, with matching cameras,
exterior/interior/detail views, a 45-second guided tour and independent arch-block
removal/restoration. Launch with `python tools/review_modular_buildings.py`.
The review folder is excluded from game exports. No production prefab, generation
recipe or user save is modified; the demonstration is not a new gameplay world.

Cottage A adds a block-built porch arch with level side pedestals, closes the front
roof edge, replaces the ridge with peaked blocks and adds thin timber gables/ceiling.
Shop B changes the tall gable silhouette to a hipped roof with individual corner
blocks and adds a ceiling and segmented internal stores arch. Existing attached
doors, windows, furniture and storage remain unchanged. Neither design uses a
complete arch/frame mesh or a block stretched outside its grid cell.

Evidence: `evidence/modular_buildings_r1/README.md`. The final graphical suite passes
47 checks, including actual native player movement through each entrance/aisle and
back out, GUI actions, block removal, baked assets and compound storage. A separate
process passes three exact-storage restoration checks. Images were inspected; the
first awkward cottage verge and unsupported side-upright bases were revised before
the final review. The initial support-test failure is retained and explained.

**Decision updated above:** Cottage A R1 rejected; Shop B R1 approved as an
addition, with subsequent B1 market integration and B2 roof approval recorded above.
The later integration revisits placement envelopes, terrain fit, generated-save
restoration and representative shop access; whole-world acceptance remains open.
The viewer's neutral ground plane, short capsule walk and 60 FPS cap do not qualify
terrain integration, NPC navigation, dense-world budgets or structural collapse.

## Native modular building blocks integrated — 2026-10-25

Six selected shapes are now native individual grid cells: thin panel, frame corner,
quarter arch, ridge, outer roof corner and inner roof corner. They have 24 proper
grid rotations, native cached previews, worker meshes and partial-boundary culling,
matching physical/authoritative collision and convex solid queries. Normal material
payment, timed tool damage/destruction, history, prefab yaw and binary persistence
retain independent cell ownership. Both the ALT quick panel and detailed palette
expose them, including R yaw and Shift+R mounting changes. Legacy-only mesh fixture
bytes and TFBL v1 saves remain unchanged; extended cells use version 2, which older
builds reject. No existing house, generator recipe or trusted road plate is changed.

Native source/release component checks, real-game placement/destruction and separate
process restoration are recorded in `evidence/modular_blocks/README.md`. The prior
18 structures-suite failures were caused by three stale rejection fixtures using
the now-valid round-column word 7. They now test reserved word 256 with the same
atomicity assertions; all 294 checks pass. Legacy-word acceptance is also tested
explicitly. The old standalone palette layout gate still fails on unchanged HEAD;
the real game's quick controls and scrollable workspace are distinct from that
standalone fixture. Keep its layout requirement open, with baseline evidence,
rather than treating the new geometry tests as a replacement. Return with a scoped
standalone layout repair and the original layout gate if that standalone UI is used.

The initial addon assessment below is retained as history. Its selected-block
integration prerequisite is now complete; this does not approve any house or every
upstream variant. Remaining expansion: integer-grid phase pieces for continuous
shallow hollow roofs, other requested shape families, dense-city/endurance budgets,
and house-by-house design approval. Return to those with concrete modular recipes
and real-game geometry/performance evidence; do not install the upstream
GDScript/JSON world backend or silently broaden the block catalogue.

## Initial shape addon assessment — 2026-10-25, historical

The supplied block-shapes r3 archive has useful reproducible numeric geometry,
but its synchronous GDScript/JSON world implementation is not a suitable native
runtime replacement. A corrected portable copy fixes Windows generated-document
line endings and passes source, actual Godot import/runtime/export and isolated-PCK
checks (74 Python tests passed, one platform skip). Original failed gate and the
assessment's wrong-shape-ID fixture failures remain recorded, not counted as passes.
See `evidence/block_shapes_addon/README.md` for archives, hashes, timings and images.

The construction standard now explicitly requires all architectural fabric to use
individual grid blocks: arches, frames and roofs are 2/4/6/8-or-larger assemblies,
never whole-feature meshes. An isolated 20-cell component proof shows four such
assemblies, removal of exactly one arch cell and its collision, unchanged neighbors,
and save/restore. This is not native gameplay/damage integration or a house approval.
Visible source-rendering artifacts and shallow-panel integer-grid continuity remain
unqualified. Existing houses, trusted road plates, generator defaults and saves are
unchanged; every redesigned house/revision requires explicit user approval.

At initial assessment, pending native integration was: stable backward-compatible shape/rotation encoding,
baked geometry/solid data and worker meshing, partial-face culling, collision/query
holes, item placement/preview, per-cell damage, binary persistence and water/navigation
consumers. Current storage is already uint16_t, but legacy word consumers cannot
accept the upstream catalogue as-is. These compatibility and geometry prerequisites
are the reason the addon is not installed as a second world backend. Return with
selected modular blocks in the existing native pipeline; close with old/new save
roundtrips, real-game removal/placement/collision tests, mixed-shape/cold/edit timings,
and then separate per-house approval. Also resolve the existing 18 legacy structures
failures without treating the addon pass as their replacement. The selected six-shape
integration and stale-fixture correction are now recorded above; the full upstream
catalogue is not adopted. No broad rewrite completion was claimed by this assessment.

## Doors usable while touching/blocking the leaf — 2026-10-25

Player E interaction no longer vetoes a hinge toggle because the operating
player occupies its swing or final pose. Normal leaf collision remains enabled;
other actors, zombies, ragdolls and vehicles retain their native occupancy guard.
The shared interaction ray now opts into native inside-origin hits so the hint
and E action still work if the camera is inside an open or closed leaf. Existing
scene-ray callers retain the previous default; no object scan or extra per-frame
query is introduced. Three-metre range and solid-wall occlusion remain intact.

Source component and real-world E checks pass; final exported gameplay checks
also pass contact from both sides, swing/final-pose overlap, inside-leaf hints
and actions, native-player escape after overlapping closure, save-state capture,
range and wall occlusion (including a camera inside the blocking wall). Native
scene-ray regression passes 12/12 with debug and isolated release libraries.
Both native variants and the packaged game are updated. Evidence:
`evidence/door_close_interaction/`.

The broad structures suite still reports 18 legacy prefab/invalid-shape failures;
the original HEAD test and release DLL reproduce the same failures. These are
retained, not masked or changed by the door fix. They need a separate audit of
the shape catalogue/fixture contract before the whole structures suite can be
called green. No player saves or unrelated icon-bake changes are included.

## Regular walking hitch fix — measured source and package, 2026-10-25

Reproduced 15 walking frames above 50 ms in 45 seconds, worst 229.745 ms, each
coinciding with resident zombie geometry construction. Native validated mesh
and convex-shape reuse replaces repeated surface extraction and GDScript
skinning/fitting; native contact sampling and hand grouping remove additional
temporary ArrayMesh/readback work during attacks and corpse handling. Cached
geometry is scoped to the world, invalidated on resource changes and never
copies health or missing limbs. Population, visual density and collision are
not reduced. This bottleneck needs avoided work, not extra GPU/CPU dispatches.

Matched source traversal: 246.54/247.08 m before/after, worst frame
229.745/24.909 ms, p99 26.342/17.558 ms, 15/0 frames above 33.4 ms. Final packed
fresh and read-only Hidden_Grove-copy walks each cover 247 m with zero frames
above 33.4 ms; maxima 30.352 and 26.034 ms. Subsequent resident construction is
2.57–3.78 ms. Core i5-12450H/RTX 4050 Laptop GPU, 1080p60, warm renderer.
Original and copied world roots/companion stores remain byte-identical.

Geometry/reference/contact checks pass 30/30; clean release geometry and
anatomical/physical-region checks pass 30/30 and 39/39. Actual world attack and
population restoration evidence is retained. The forest player-strike suite
passes 40/41: its six-second all-bodies-sleep assertion still fails, also with
the historical script geometry/hand implementation and unchanged native rest
solver. Keep that terrain corpse-rest defect open; do not weaken the assertion.
The 2026-10-26 corpse-contact repair now passes this unchanged six-second gate
and adds restored-corpse/contact tests; see `evidence/zombie_corpse_contact/`.
This supersedes the fixture failure, not broader terrain/endurance qualification.
The incomplete saved-world-copy and boulder-blocked walking probes are retained
as failed fixtures rather than counted as successful traversal. Arrival and
physical-corpse images were inspected. Evidence: `evidence/walking_stutter/`.

Remaining qualification: cold first-use asset/shader work, lower-end/endurance
travel, edit-heavy play and large saved populations. Actual severed visual mesh
baking remains script-based. Return with separate frame traces for those paths;
the broader terrain corpse-rest requirement needs varied-support/endurance
coverage beyond the now-passing integrated rest gate. This is a measured hitch fix, not a claim
that all world rewrite/performance requirements are complete.

## Water bucket hands/use - original rejected, revision 2 awaiting review, 2026-10-25

The user rejected the original hands and filling/pouring gestures. Revision 2
replaces the vertical fist and single-pulse tip with an overhand hold, separate
bail/pail pivots, a left palm supporting the base, and distinct 2.4-second scoop
and 2.8-second pour sequences. The pail tips away from the eyes; the visible water
changes during the tip or upright lift after the native transaction completes.
A taller bail provides room for the tipped pail without passing through the arm.

The revised assets pass 63 runtime checks and 13 actual-world interaction checks.
These cover fixed grip, ear pivots, support contact, wrist angles, forearm clearance,
actual skinned fingertips against the floor, visible fill timing, native collect/
pour/recollect and equipment switching. Shared attack timing (27), accepted pickaxe
(11), locomotion (24), character runtime, inventory drop (16) and character packaging
also pass. Studio and world frames were inspected; engineering passes do not approve
the appearance.

Early candidate renders/checks exposed a sharply bent support wrist, a raised
elbow, the pail crossing the right forearm, an interpolated arm-roll flip and
fingertips through the floor. The final grip, elbow continuity, taller bail and
mesh-fitted support palm correct those defects. The new appearance remains
unaccepted until the user reviews both use motions in game. First-person framing
still crops the lower pail/offhand; skin/sleeve finish remains the original character's.
The water surface is a timed visual without a fluid simulation or pouring stream.
Review the [new preview and evidence](evidence/water_bucket_visuals/README.md).

## Water bucket visuals - first implementation, 2026-10-25

The floating procedural pail is replaced by a 16,700-triangle Blender asset with
thick hollow walls, rolled rims, a round bail, wooden sleeve and embedded 1024px
metal/wood PBR maps. The actual character grips the handle; a separate R11 library
adds carry/walk/run/jump and cosmetic scoop/pour recovery. Pickup and inventory
icon share the new artwork. The bucket reuses the repaired finger-weight mesh;
switching tools restores the original tool mesh and accepted pickaxe/axe actions.

Inventory `water_ml` controls the visible interior, including modern item 401's
empty/full states and legacy partial states. Presentation follows confirmed native
transactions, including pending completions, and adds no combat events, reach,
damage, water rules, save changes or body-integration owner.

Thirty-six visual/runtime checks and eleven graphical world checks pass, including
actual collect, pour, recovery and recollection. Shared attack timing (27), accepted
pickaxe (11), pickaxe locomotion (24), character runtime, inventory drop (16) and
the targeted character package check pass. First-person, third-person, asset,
icon and actual-world captures were inspected. An early single-step capture
sampled the old animation crossfade endpoint; normal frame increments corrected
the evidence capture. The initial grip exposed old finger weights; the bucket now
uses the repaired hand mesh and a wrapped thumb.

The first version's hands and actions were rejected; see the active rework above.
The lower body of the pail is cropped by first-person framing, and close-up skin
and sleeves retain the existing character finish. The interior surface represents
fill state without slosh or a pouring stream. Revisit these limits if the playtest
calls for changes; close appearance review after inspecting carry, walk and use
in game. [Source/rebuild](../addons/characters/authoring/Human.bucket.README.md) and
[preview/evidence](evidence/water_bucket_visuals/README.md).

## Development map teleport, 2026-10-25

Holding Ctrl and left-clicking the world map in development mode now travels to
the clicked world coordinate, including after panning and zooming. The gesture
finishes on mouse release; Ctrl-drag remains pan and releasing Ctrl cancels travel.
The request rechecks development mode, map visibility, world bounds, active edits,
loading and vehicle state. It closes the map, clears movement and reuses the
existing height-query/collision-loading/floor-arrival pipeline, not direct player
placement at a guessed elevation. Gameplay and ordinary destination tracking remain
unchanged. A development-only hint appears on the map.

Evidence: `evidence/map_teleport/`; the interaction test exercises actual GUI input,
guarded rejection, loading and arrival, unchanged terrain/inventory and recovered
mouse control. Initial fixture failure assumed an ungenerated temporary world
already had a destination; the fixture now explicitly adds its own map marker.
Source and packaged teleport checks pass 21/21; the packaged map hint, loading
screen and arrival captures were inspected. The broader legacy `world_map` check
still fails its two road assertions: it assumes exactly four base line segments,
but this generator produces 96. Its fixed-offset authored-road lookup also emits
an index error. Road rendering is unchanged here; update that separate fixture
against the current layout/segment contract and rerun it before claiming a full
map-suite pass. Failed output is retained alongside passing teleport evidence.
This does not qualify arbitrary edited terrain, occupied interiors or every ocean
arrival as a safe playable location; destination landing retains the existing
teleport policy. No terrain, navigation, population or save schema changes.

## Dev Bag and Dev Spawner separation, 2026-10-25

ESC now separates the searchable, categorized inventory-item bag from living-entity
spawning and global Developer diagnostics. All 36 registered carried item types
use their existing baked icons and native atomic inventory grants; vehicles stay
in Dev Bag with a separate one-click live-placement action. This does not require
switching to free-development mode. Tool-specific Alt controls remain separate.

Dev Spawner currently exposes zombies, with normal support/readiness/occupancy
checks and the existing six-active-body budget. Explicit additions receive native
persistent identities, preserving wounds and irreversible death. At most 256 extra
records extend the binary population section; old 2,500-record snapshots remain
version 1, while saves containing added residents use validated version 2. No
procedural encounter refill, actor-cap increase or silent resident replacement is
introduced. Older builds cannot load the extended section.

Evidence: `evidence/developer_tools/`; workflow details: [PLAYER_UI.md](PLAYER_UI.md).
Checks cover all catalog grants, full inventory atomicity, search/hotkey ownership,
one-click vehicle placement, actual zombie spawning/reactivation with injuries,
native debug/release and fresh-process binary restore, and legacy population and
development-belt behavior. A broader item fixture initially clicked before the
asynchronous terrain target resolved while its game physics loop was disabled;
it now waits explicitly for the real target, retaining all edit/payment checks.
The initial packaged vehicle fixture also failed to create its screenshot folder
through a virtual resource path; the fixture now resolves the filesystem path.
Both initial failures are retained with their corrected reruns, not counted as
passing application checks.

Additional creature families can be registered once their actual controllers and
persistence contracts exist; no placeholder spawn entries are exposed. Settlement
actor authoring/selection remains in its existing Alt tool workspace. The earlier
navigation, travel-time zombie construction cost and world-quality gates remain
open; menu reorganization does not qualify those systems.

## Configurable world creation and regional networks, 2026-10-25

The creation screen is rebuilt around a real map preview, separate landscape and
settlement controls, seed shuffle, measured planning stages and responsive actions.
Controls now persist native biome coverage and generate one to three communities,
one/two districts each, connected regional roads, optional alternate routes and
dirt offroads. The largest tested layout has 68 buildings in six districts; it
generates, publishes, plays and reloads in the same OS window. Native binary recipe
storage is 28 bytes and is checked during publication. Existing worlds and the
trusted flat-plate recipe are not regraded or replaced. No continuous sidewalk
meshes or rejected ramp pieces are added.

Nine large-layout seed/profile cases pass, including bounded relocation where the
first road network cannot meet terrain/crossing limits. Cold planning ranges from
roughly 1.1 to 25 seconds in that matrix; expensive failed placements still need
profiling before claiming uniformly fast generation. The UI reports real activity
during these passes. Native release tests, source/package UI checks, full generation
and exact save/reload are separate from visual world acceptance. Evidence and
the recipe/storage contract: [WORLD_GENERATION_RECIPES.md](WORLD_GENERATION_RECIPES.md),
`evidence/world_creation_recipes/`. Initial failed checks and their corrections are
retained there, not silently counted as passes.

Map-cache reliability follow-up: one packaged reopen exceeded the outer
180-second test deadline after becoming playable. The root cause is not established.
The instrumented warm rerun and a forced cold-terrain rebuild both pass, with the
latter measuring 29.6 s including loading followed by a 10.3 s warm reload. Keep
the timeout evidence; if it recurs, capture native queue/worker state with
`tests/world_recipe_reopen.gd` before claiming consistent cold-load performance.
This milestone adds no speculative map-cache fix.

Remaining: city zoning/continuous urban street grids, more building families,
additional climate/asset biomes, and broad district/road entrance walking/driving
and lower-end performance qualification. Current biome choices are woodland/meadow
coverage profiles using existing assets, not complete new climate ecosystems.
The 2026-10-28 larger-region milestone above supersedes the earlier request to defer
city work; full urban design still requires the existing terrain-fit/access gates.
Require representative real-world captures, traversal and frame-time/memory data
before closing those items. Larger layouts do not override earlier rejected or
unreviewed world-quality requirements below.

## Persistent world zombie population, 2026-10-25

The requested world-present population replaces the 18-second grace / 8-second
player-ring encounter scheduler. Native seeded identities and a spatial index
cover the world; nearby scene residents load behind the playable-world barrier.
The loading stage reports admission counts and pending surface sampling. Ordinary
travel activates existing identities only; waiting or killing does not refill the
pool. The six-controller bound, collision-readiness gate and initial 40 m safety
sanctuary remain. Compound saves now include native binary resident positions,
body/limb health, detachment and irreversible death state alongside corpse loot.
Old saves gain the absent section without terrain/construction conversion.

Engineering checks pass: 26 native checks in debug, isolated release and the pack;
15 rendered world checks in source and the pack; fresh-process compound disk
save/reload (7 + 7 checks); awareness, anatomy, behavior, crowd encounters,
navigation, real-world combat and character runtime. Disabled-zombie loading also
passes. The generated test save is archived under reports, not left in the world
selector. User saves were not opened. The playable pack is updated, startup passes,
and both packaged runtime DLL hashes match source builds. Included in the baseline
commit requested on 2026-10-25; no push requested.

Testing found a restored crawler still standing while its capsule was prone:
first the fall transition was retained, then a normal animation blend concealed
the restored prone pose. Restore now initializes the prone capsule and immediate
unblended pose. The regression checks the actual head bone height before any
simulation tick, and the final source/package images were inspected. The initial
isolated release fixture also required explicit extension loading/report-path
correction; its successful rerun is preserved. A character-check runner initially
requested the wrong success marker; the correctly configured rerun passes.

Further world-quality qualification remains: representative generated towns,
coasts, caves and seeds; population density/pacing; long travel on lower-end
hardware. Current dormant residents are not an offscreen whole-world simulation.
The travel-time scene-construction concern was reproduced and addressed on
2026-10-25: repeated surface extraction and script skinning/convex fitting caused
15 walking frames above 50 ms (worst 230 ms). World-scoped native geometry/shape
reuse reduces subsequent resident initialization from 99–147 ms to about 3 ms;
the matched 247 m source walk has no frames above 33.4 ms (worst 24.91 ms).
Attack contact sampling and corpse re-admission now use that same native data.
See the walking-stutter evidence below for package checks, limitations and the
retained terrain-ragdoll failure. This is not an all-hardware performance gate;
keep lower-end/endurance traversal and cold first-use construction open, without
increasing actor caps or returning timed spawns.
Broader route/crawler gates in NAVIGATION_STANDARD remain unqualified. Evidence:
`evidence/zombie_population/`. This is verified residency/persistence behavior,
not acceptance of all generated-world placement, gameplay balance or performance.

## Mining must not populate bare slopes, 2026-10-25

Reproduced in seed 1703/profile 21 with the normal pickaxe brush: a small cut
flattens nearby density facets enough to cross vegetation slope thresholds. The
previous native sampler tested only the edited inclination, so resampling added
plants to originally bare mountain terrain. This is separate from the repaired
renderer-page blinking issue; adding a fade would only conceal the wrong admission.

Native command 17 now retains the edited root position but uses the stricter
original/current support inclination for procedural placement. Original support
uses the same quantized lattice and local bracket; reconstruction is limited to
root/normal footprints overlapping authored density pages. Unsupported plants
still disappear and valid shallow grading still follows the edited surface. No
new persistent state, global density increase or per-frame work is introduced.

The old packaged build creates two new plants in the actual temporary-world
pickaxe destruction test; the fixed source build creates zero, preserves all
60,882 resident cover records and their unaffected transforms, and passes all
14 checks. Before/after images were inspected. All 23 native support checks pass
in debug, release and the exported pack, including steep-slope reload, original
terrain restoration and deep-mining continuity. Tree resampling and settlement
earthworks pass; all nine generation-plan digests still match the trusted flat
plate baseline. Export/startup passes and packaged/source terrain DLLs match.

Retained unrelated failure: the 156-check ground-cover stream fixture has one
stale total-count expectation; the identical failure reproduces in the old
packaged baseline with its stub terrain. Do not report that suite green. Revisit
its expected counts when updating ground-cover test fixtures, without changing
production density to satisfy it. Broader mountains/seeds, repeated gameplay
mining and lower-end sustained cost remain unqualified; require those playtests
and measured worker/frame costs for broader acceptance. Captures/readback are not
performance measurements. Evidence: `evidence/steep_mining/`. User saves were not
opened or changed; the graphical checks explicitly skip saving. Included in the
baseline commit requested on 2026-10-25.

## Flat-plate baseline restored, 2026-10-25

The user rejected the shallow-ramp experiment and requested only the trusted
flat plates committed. The experimental prefab, profile encoding, automatic ramp
planner option and horizontal subdivision changes are removed. Keep the existing
1 m square, 0.25 m thick plates and smooth editable terrain slopes; no new ramp
pieces are part of this baseline. Do not resume the rejected kit without a new
user request. Broad road/settlement acceptance still requires the evidence below.

The seed-1703 experiment was a separate copy, not the original world. Its final
bounded conversion passed local support/walking checks and saved, but its visible
result was rejected; those checks do not make it accepted. The earlier failed
automatic-road join checks remain failed. Mixed-work snapshots, rejected sources,
images and the owned trial save are preserved locally under
`reports/rejected_ramp_20261025/`; prior run logs remain in their report folders.
The trial is removed from the world selector rather than opened with an
incompatible flat-only build. All 261 recorded original-save file hashes were
verified unchanged. Existing player worlds are not converted by this rollback.

Restoration verification: all nine seed/profile generation-plan digests match the
pre-experiment flat baseline byte-for-byte in source and exported builds. All 83
plate checks pass in debug, release and the pack. Native earthworks, raw-lot,
lattice, region, worker, solid-query, inventory and vegetation regressions pass.
Packaging/startup and source/package DLL hashes match. The rendered loading-UI
suite was mistakenly launched headless and stopped waiting for a draw signal;
that rerun is incomplete, not passed. Prior rendered UI evidence remains below.
No new graphical world trial was launched; the original flat-plate captures are
retained as original evidence, not presented as new images.

## Grid-aligned roads and destructible paving, 2026-10-24

New settlement generation replaces the decorative road-side model strips with
native 1 m square, 0.25 m thick concrete block plates. Each has normal picking,
collision, material cost, damage, removal, undo and binary-region persistence.
Flat plate tops and street nodes meet integer building heights. Different grades
remain smooth editable terrain ramps, as the user requested; regional asphalt
roads remain volumetric terrain. Rendering and collision are chunk-batched, not
one node per plate. The ALT block palette also exposes `Top plate`.
Native planning keeps the existing 2 m fill / 3 m cut limits; new plan cache
version 3 prevents reuse of old layouts. Loading counts sidewalk publication.
Existing saves are not regraded or converted, including legacy decorative paving.

Engineering verification: 83 native plate checks pass in debug, release and the
exported pack; nine seed/profile generation plans and cache roundtrips pass in
source and pack. Raw-lot, earthworks, legacy mesh-byte, region, worker, solid-query,
24 inventory/payment, vegetation-invalidation and loading-UI checks pass.
The production seed-42/profile-21 world generates 20 buildings; actual pickaxe
contacts remove one plate without its neighbor, and a paid brick stacks flush.
The real walking controller traverses a smooth roadside ramp without jumping.
Fresh-process read-only restoration matches complete captured block/model/water/
region signatures, including the removed plate and added block. Export/startup
passes, and packaged/source native hashes match. Ground, removal, stacking,
overview and ramp images were inspected for this local change.

This is not broad settlement/world-quality acceptance. Existing entrance,
landscape, raw-road-end and architectural-variety requirements remain open.
Varied-seed full-world travel, vehicle approaches and sustained/lower-end timing
remain unqualified; revisit for broader road acceptance, requiring those journeys
and measured frame/CPU costs rather than this short stationary review.
The older `structures.gd` suite still reports 18 failures because it treats valid
round-column word 7 as invalid, corrupting its later expected-state chain. The
unchanged suite reproduces all 18 with the pre-change `ab32f4e3` DLL in isolation;
it is not reported green or silently rewritten here. Revisit its stale fixtures
before treating that broad suite as a release gate; require correct reserved-word
fixtures and a complete passing baseline. Other recorded backlog remains intact.
[Implementation, inspected images and retained failures](evidence/road_block_paving/README.md).

## Windows launcher exit-status fix, 2026-10-24

`Worlds.cmd` could return silently before opening the browser. Windows PowerShell
did not wait for the GUI-subsystem Godot executable, leaving `$LASTEXITCODE` null;
the icon-check branch treated that as failure and then exited with a success code.
Both native invocations now pipe to `Out-Host` to wait and retain their real exit
codes. Launch steps and failures are visible, with dedicated icon/game logs under
`reports/`. Automatic icon refresh remains enabled.
All four `tools/test_worlds_launcher.py` checks pass using a compiled GUI-subsystem
fixture through the actual CMD/PowerShell chain: check-only, ordered successful
launch, icon failure and game failure, including paths containing spaces.
Launching the real `Worlds.cmd` opens a responding TerraForest window after the
successful icon check. No world-save or gameplay behavior changed.

## Flesh hit blood, 2026-10-24

Accepted flesh hits now produce a short dark-red GPU droplet/mist spray at the
surface contact. Zombies classify automatically; other damageable objects use
an explicit cosmetic flesh marker, independently of damage material. No health,
wear, save or animation timing changes. Blood respects the existing impact master
toggle and appearance modes and shares their eight-emitter/384-slot budget.
No persistent decals, CPU particle loops or physics debris are added.
The 46 focused effect checks and both 39-check impact appearance regressions
pass; inspected captures show the localized spray and fade. All 20 real-world
zombie, corpse and tagged-prop contact checks pass in source and exported builds,
including unchanged damage/wear and rejection of repair/missed/cancelled effects.
Export/startup passes and the playable package is updated.
Player visual acceptance and low-end performance remain unqualified; revisit
appearance if playtesting requests it. Existing ragdoll settling and world-quality
gaps below are not closed by these cosmetic checks.
[Implementation scope and verification](evidence/blood_impacts/README.md).

## Shared zombie health and increased severing follow-up, 2026-10-24

The user's follow-up makes shared 180 HP the primary combat bar, without removing
separate limb health. Their clarification restores the struck limb's own HP as a
smaller readout and thin secondary bar; debug-only visibility is a possible later
change, not the current behavior. Every region receives full base damage to overall
health; separate native limb integrity controls local injury/sever effects.
Punches cannot sever, ordinary tools
cause 30% sever trauma, and the light hatchet causes 50%. Heavy/firearm adapter
profiles retain full sever trauma; no gun item is added. Head loss remains fatal.
Animated contact timing, tool wear, accurate hit geometry and body ownership stay
unchanged. Missing corpse bones also no longer break pose capture after detachment.

Earlier native debug/release runs passed 43 checks each; surface/ragdoll, character, encounter,
gait and timing regressions pass. In-world shared health and the revised HUD are
verified. Export/startup passes; the previous exported-world suite passed 37/38 assertions
with no script errors. Source and packaged runs miss the six-second
all-pieces-asleep criterion despite all health and corpse-data checks passing;
the overall suite is therefore not green. Keep this settling variability open for
a separate varied-pose/terrain investigation and isolated/endurance retesting;
close only with reproducible passive settling evidence, not a health-test pass.
Update 2026-10-26: the corpse-contact repair passes the unchanged integrated
six-second rest gate in source and graphical packaged checks. It also preserves
joints through pushes/loot pause and tests saved-corpse reactivation. The retained
failures and broader unqualified terrain/endurance scope are documented in
`evidence/zombie_corpse_contact/`; the old logs remain unchanged.
After playtesting, the user requested higher dismemberment frequency for now and
committing/pushing all current work. The increased trauma above replaces the
earlier 10%/25% tuning: a hatchet now needs four focused hand hits instead of
seven, or six forearm hits instead of eleven. Overall damage and both health
displays are unchanged; this remains provisional balance. Current tuning
verification is recorded with its own evidence, not substituted into older logs.
The new tuning passes 50 native checks in debug and release, 39 isolated
surface/anatomy/ragdoll checks, and 45 scoped health/HUD/severing checks in both
source and exported worlds,
checks, including an actual ordinary-hatchet chain detachment on strike six.
The severed-limb HUD capture was inspected; export/startup and packaged
interaction verification pass, with matching source/package native DLL hashes.
The secondary limb-health display follow-up passes 35 scoped health/HUD checks
in both source and exported worlds, plus all 43 native anatomy checks; both bars were visually
inspected. These scoped checks deliberately do not close the ragdoll failure.
[Evidence, thresholds and retained failures](evidence/zombie_shared_health/README.md).

## Current work accepted as baseline, 2026-10-24

After launching the updated playtest, the user explicitly accepted everything as
the baseline and requested committing and pushing the current work. This includes
terrain targeting responsiveness, buffered placement clicks, the compact marker,
unarmed reach and the pickaxe locomotion follow-up with its source assets/tests.
Earlier pending-review labels describe the previous review state; this acceptance
supersedes them for the included baseline, not the documented technical backlog.
Existing failures, limitations and unfinished world-quality work remain recorded.
The terrain-placement approval prerequisite for road work is now satisfied;
road adjustments are the next separate task, not part of this checkpoint.

Checkpoint validation also exposed existing standalone add-on packaging failures:
six bundle subcases omit the `demo/world.tscn` reference, and the dependency check
misses `structures` in the world-generation dependency closure. The previous
HEAD test source reproduces the same seven failures; the failing reference files
and package implementation are unchanged. Exported-game verification above is
separate from standalone add-on packaging. Retain this packaging backlog rather
than altering the accepted runtime during the checkpoint. Revisit before the next
standalone add-on distribution; close it with complete dependency/resource closure
and all seven package test methods passing.
[Reproduction](evidence/terrain_placement_responsiveness/baseline_package_check.json).

## Moving terrain placement - accepted baseline, 2026-10-24

Baseline `8249e0c0` includes the requested current-work checkpoint and 1.65 m
unarmed reach. Subsequent terrain responsiveness changes are included in the
new accepted baseline. The reported non-green octahedron is reproduced: an 8 cm cache threshold
caused 46 worker queries and zero ready frames during 60 frames of moving aim.
Native local empty-sample-mask reuse yields 60/60 ready frames with no new queries
in the same test, without bypassing field freshness or collision checks.

One explicit cold/pending-edit click is buffered briefly and revalidated before
payment; changing focus, slot, aim, world or expiry cancels it. Native debug/release
each pass 76 checks; the source and exported worlds pass 54, including two quick paid stamps,
stacking and a grid block on the added soil. Planner/material/payment regressions
pass. Export/startup and all 76 packaged native checks pass; source/package DLLs
match. Ready/blocked and packaged-stack images were inspected. This is scoped engineering
evidence, not a promise of gap-free terrain. The user has now accepted this
baseline; road work can resume separately under the existing world-building rules.
[Evidence, retained failures and limits](evidence/terrain_placement_responsiveness/README.md).

## Requested baseline and punch reach correction, 2026-10-24

The user requested committing the current work as a baseline after correcting
empty-hand reach. Bare-hand reach is now 1.65 m rather than 0.72 m, providing usable
building/object interaction distance while retaining the tools' separate 3.5 m
reach. Hit timing, line of sight, damage and inventory behavior remain unchanged.
This is a gameplay allowance, not a claim that the authored fist reaches every
target physically. Prior close-contact animation captures remain historical.

Baseline authorization includes the current unarmed and topsoil work, not blanket
visual acceptance. The latest topsoil feedback rejects frequent non-green targets
during normal building. Fix that responsiveness next; do not close its acceptance
gate using stationary-test results. Roads remain deferred until user approval of
terrain placement. Existing hand/wardrobe and world-quality gates remain open.

## Topsoil targeting and stacking - baseline with responsiveness defect, 2026-10-24

The prior near-surface rounding could embed the compact marker and select a
filled sample on low soil crowns. Native bounded empty-sample selection now keeps
the marker outside the aimed surface plane. It runs on the existing terrain
worker, with cached stable aim and revision/epoch/edit-ticket freshness checks.
Single-unit stamps, payment/refunds, block-grid rules and floating construction
are unchanged. Pending queries use amber, not repeated blocking notices.

Actual-world checks pass repeated paid topsoil stacking and a paid building block
on that newly added soil, plus material readback and existing UI/clearance guards.
Native material conservation and mining/reward persistence regressions also pass.
The final source and exported-world runs each pass 33 interaction checks; native
debug/release each pass 70. Ready/placed/stacked/blocked source captures were inspected.
This correction is included in the requested baseline, with frequent non-green
targeting now reported by the user. Review and correct normal moving-aim
placement, slopes and previously edited ground before calling the feel accepted;
existing mesh/terrain-gap limitations are not waived. Resume grid-friendly road
work only after that approval. [Targeting evidence and failures](evidence/topsoil_targeting/README.md).

## Build-friendly terrain - accepted improvement and default, 2026-10-24

The user's clarification is authoritative: fix generated terrain, preserve the
block grid and allow floating construction. The attempted extra ground-contact
restriction and ESC switch have been removed. No placement-admission changes remain.
Create world now defaults to an optional native terrain profile that
broadens gentle grid-fitting ground, with continuous transitions and protected
coast/lake areas. Old saves are unchanged. New profile IDs separate baked caches
and persist through normal binary save/restore.

Native debug and release pass 43 checks each; four seeds yield close-fitting sites
at 17.21% of sampled footprints versus 11.25% before. Mean air gap falls about 9%,
not to zero. The actual-world same-site comparison reduces maximum sampled gap
from 32 cm to 9 cm and passes paid placement plus floating block-face attachment.
Ground/overview screenshots were inspected. Generation, cancellation, play, save
and return in the same window pass 12 checks. Original placement-support regression
passes. These are scoped engineering results, not final world-quality acceptance.
Exported startup and all 43 packaged native checks pass; the new-world controls
were inspected at 1920x1080. Full graphical interaction checks used source resources.

The user accepted this improvement and authorized its commit/default promotion.
The experimental label is removed; UI and direct creation commands default to
profiles 20/21, retaining opt-out and existing saves. Broader review across seeds,
slopes, edited ground and larger objects is ongoing rather than an acceptance
blocker for this improvement. Sustained travel and low-end performance still need
measurements. No new blocker for
floating builds, automatic seam filling, arbitrary-object fit guarantee or existing
settlement-quality resolution is implied. The failed raw-inland comparison fixture
did not become playable in its 50-second budget; its readiness cause remains
unresolved, with logs retained separately from the successful coastal comparison.
The accepted improvement is committed as `b31e7137`. Topsoil targeting/stacking
has a correction awaiting user review, tracked above. Roads are explicitly deferred
until that approval; require terrain-fit, access and visual evidence when resumed.
[Terrain/grid contract](PLACEMENT_STANDARD.md), [evidence and open gates](evidence/buildable_terrain/README.md).

## Terrain placement targeting preview - compact octahedron, 2026-10-24

Carried topsoil, stone and both ores now show a dedicated placement marker without
requiring the optional all-tools debug overlay. The first rounded/spherical
design was explicitly rejected. The first octahedron was also rejected for size,
opacity and blocking text. The revised marker is 0.7 m across (previously 1.5 m),
with a translucent face fill and softer edges: green for spatially clear targets,
red for obstruction, amber for unavailable collision. Invalid targets have no
caption or rejected-click notice. The actual terrain stamp and placement rules
are unchanged. User acceptance of the refined appearance is open; close this
visual requirement after in-game review of the smaller translucent marker.

Preview and click use the same snapped target and clearance query; the click
revalidates live state. One cached mesh and physics shape serve bounded 20 Hz
preview queries. UI/focus loss, tool changes, missing support and pending edits
hide the display. The marker shows the placement centre, not a prediction of the
final terrain mesh after it blends with neighbouring density.

The compact revision passes 21 integrated checks, including exact displayed-cell
payment, native topsoil readback, obstruction without payment or blocking text,
all four materials, and hiding. Ready and blocked images were inspected; the
larger marker's images remain as rejected visual evidence. Export and packaged
startup pass. Full interaction verification used source resources.
The two earlier fixture failures and rejected sphere are retained; detailed
coverage and the existing material-probe boundary limitation are recorded in
[terrain placement preview evidence](evidence/terrain_placement_preview/README.md).

## Material impact particles - preserved baseline and grounded style, 2026-10-24

The user accepted the original impact feel as a fallback, but judged its appearance
too cartoonish. Commit `b245d563` is tagged `impact-effects-baseline-v1`; its
original shaders, palette, geometry and tuning remain selectable in-game.
ESC > Session > Impact appearance now offers Grounded (default) and Original
baseline, alongside the existing master and breakup switches. All preferences
persist; changing styles retires current particles without changing gameplay.

Grounded uses small baked irregular chips with mineral surface texture, muted
colors, sparse soft dust, damped spin on contact and thin cooling spark ribbons.
Both profiles retain eight pooled GPU emitters and 384 total slots; dust shares
that budget. The module remains optional/removable, with no CPU debris bodies
or per-particle GDScript processing.

Both source profiles pass 39 integrated checks; the final grounded exported build
passes 39. GPU fixture motion, baseline/grounded in-world images and the ESC
selector were inspected. Export/startup passes. New-style visual acceptance
remains open until the user compares it in play. Local-plane bounce and fallback
material classification remain approximations; sustained/low-end performance
is unqualified. Existing world-quality/navigation gates remain open.
[Grounded revision evidence](evidence/impact_effects_grounded/README.md) and
[original baseline evidence and retained failures](evidence/impact_effects/README.md).

## Neutral hands and punch - accepted for now, 2026-10-24

Empty toolbelt slots now select a dedicated relaxed hand pose and straight right
punch, replacing the placement gesture previously used for unarmed attacks.
The first version was explicitly rejected for unnatural timing/keying and broken
hand deformation; its earlier passing checks do not override that rejection.
Rejected evidence is retained under `evidence/human_unarmed/rejected_v1/`.
The user also rejected the second punch for its instant, awkward, flat-screen
feel, and explicitly did not accept the resting hands despite calling them a
useful baseline. That delivery is preserved under `unaccepted_v2/`.

The rework repairs finger weights in both hands, corrects the inverted left palm,
wraps the thumbs and holds both fists closed through extension and withdrawal.
A new wrist path drives predominantly forward over 16 frames, contacts at 0.467
seconds and returns to neutral within a 1.133-second cycle. The shoulder advances
behind the strike with modest torso rotation/lean; rest turns inward with loose
fingers and a small wrist bend that straightens before punching. Upper-arm
orientation follows the elbow bend with a stable basis through
palm rotation. Empty
hands use a separate body mesh with the original rest geometry/materials; tool
selection restores the exact original mesh and accepted pickaxe grip. First-person
movement retains neutral hands; third-person body locomotion remains available.
The original third revision used 0.72 m reach near its visible fist surface.
The user's subsequent playtest rejected that as too close; the baseline reach is
now 1.65 m as described above. Tools keep their existing 3.5 m reach. Live
target/occlusion checks and damage permissions remain authoritative.

Twenty-two runtime checks, eighteen graphical world-contact/reach checks, 27
attack-timing checks and eleven accepted-pickaxe checks pass. Character runtime
and the targeted package check also pass. The world check measures the striking
knuckle within 7 cm of the hit point, verifies a distant air punch does no damage
and confirms tools retain their reach. Actual-world contact, preparation, return
and rest frames were inspected; the new preview shows normal and half speed.
This block fixture does not qualify zombie/terrain appearance across all target
distances and camera pitches. Earlier second-version evidence remains unaccepted.

The user subsequently said, "We accepted this for now," before requesting the
pickaxe walking fix. This accepts the current empty-hand/punch baseline including
the 1.65 m gameplay reach. Close third-person views still show coarse knuckle
creases and shirt/shoulder clipping. Further mesh/wardrobe polish remains a known
limitation; revisit when requested and inspect the affected angles before claiming
it corrected. The reach correction passes 19 real-world checks,
including comfortable-distance damage and out-of-range rejection, plus shared timing.
[Unarmed preview and checks](evidence/human_unarmed/README.md).

## Fixed-grip pickaxe - accepted default, 2026-10-24

After rejecting the weighted derivative, the user authorized a fresh motion
blockout. New body/weapon poses start from the original neutral R11 rig, with
only its static fitted finger closure reused. The new 1.7-second stroke lifts
to the shoulder, strikes downward and returns with both hands firmly fixed
on the shaft. The user rejected the initial sliding hand as annoying for the
player; its previews are retained only as rejected evidence. Both hand stations
and closed finger poses now stay constant through the swing and recovery.
No prior swing keys or rejected derivative were used as motion source.
The first-person/body preview and current-vs-new comparison preserve the new
timing instead of fitting it to the existing swing.

After playing the fixed-grip version, the user explicitly called it better and
requested making it default and committing. Ordinary runtime selection now uses
that exact hold and stroke, with contact at frame 50 (0.833 s), a 1.7 s cycle and
initially a static hold during movement. The former pullback remains an explicit alternate.
The temporary-world launcher uses ordinary runtime routing. Eleven skeleton,
mesh and selection checks and thirteen graphical input/mining checks pass,
including frame-50 excavation, single wear, recovery and cancellation. The
headless input attempt was invalid because it cannot capture the mouse; the
graphical retry's unsupported hide call was removed before the clean final run.
Acceptance applies to the motion tested in play.

Broader verification remains partial: the placement suite passes the changed
pickaxe assertions but fails two placement/fill-policy checks during concurrent
placement work. The package suite has seven bundle/dependency failures reproduced
with its unchanged HEAD test; the targeted character bundle check passes. Keep
these open for their owning placement/packaging work and require clean reruns to
close them. They are not hidden by the passing pickaxe-specific checks.

The raised head leaves the first-person frame and the low grip is partly cropped.
Further wrist/sleeve finish and framing changes are deferred until requested
after playing the accepted motion. The walking follow-up below adds dedicated
movement clips with the same fixed grip. Precise physical mesh-tip alignment with arbitrary target distances is
not established by the ray-based contact test. Keep that distinction visible
if contact alignment is revisited; it needs rendered target-impact evidence.
[Fresh pickaxe blockout evidence](evidence/pickaxe_fresh/README.md).

## Pickaxe walking motion - accepted baseline, 2026-10-24

The accepted pickaxe's runtime route returned its static idle for Walk, Run and
Jump, suppressing movement that the axe already displayed. A separate Blender
library now supplies those three clips from the accepted hold, with restrained
carriage motion and the original in-place lower-body gaits. Both hands and finger
wraps remain fixed to the shaft. The accepted idle/swing files, contact timing
and native body integration are unchanged.

Twenty-four runtime checks pass for motion, seamless loops, fixed grips including
between keys, velocity selection, stop/recovery and unchanged axe routing. Eight
native-world checks confirm walking at 5.5 m/s, sprinting at 9.9 m/s, distinct
movement selection and stopping at the accepted idle. Eleven accepted-swing and
27 shared timing checks also pass, as do character runtime and the targeted bundle
check. First/third-person runtime frames were inspected and a six-second preview
was rendered. The 0.1-second crossfades have measured grip interpolation deviations
up to 4.4 mm/one degree; within-clip grip transforms stay fixed. An initial world
attempt failed due to an invalid temporary slot name; corrected runs pass.
The user has now accepted the current work as the baseline, including these
movement clips. The measured grip-blend deviation and existing rig finish remain
documented limitations rather than new blockers for this checkpoint.
See [locomotion authoring](../addons/characters/authoring/Human.pickaxe_locomotion.README.md).
The preview and verification records are in [locomotion evidence](evidence/pickaxe_locomotion/README.md).

## Weighted pickaxe comparison - rejected and scrapped, 2026-10-24

The user rejected this derivative as unnatural, cartoonish and worse than the
current animation, and requested scrapping it completely. Its new authoring
assets, runtime library, generation/import/preview scripts and dedicated test
have been removed. Rejected preview evidence is retained only as a record.
The original rig and prior pullback remain intact as source/alternate assets.
Fifteen technical checks had passed; they did not establish visual quality.

The independent fixed-grip replacement above was subsequently accepted in play.
The rejected animation is not a motion source for that work and stays discarded.
[Rejected weighted pickaxe evidence](evidence/pickaxe_weighted/README.md).

## Three boulder fracture stages - motion revision, 2026-10-24

Mining now splits boulders into halves, quarters and eight final rubble pieces.
Native cached closed cut meshes and shared GPU animation retain the existing
240 durability, binary saved damage and single 24-stone reward. Partial fractures
keep the original solid collider; final rubble is cosmetic and retires after
2.6 seconds. Full inventory preserves the quarters for a later harvest retry.

The initial thin layers/collapsing animation and the next uniform ease-out version
were rejected by the user. Their evidence is retained. The current revision uses
upright irregular chunks, strike-side release ordering, independent timing,
an angular impulse and damped ground-contact motion. Children start in the settled
parent pose; intermediate hits react without resetting those poses. A newly
generated granite texture uses shared triplanar sampling, mipmaps and compression.

Current pickaxe contact/save/reopen checks pass in source and exported builds
(22 each), as do eleven cache/topology checks and nine motion-fixture checks.
Both native build variants and export/startup pass. Updated in-world images and
sampled motion frames were inspected. User visual acceptance remains open, pending
review of the revised animated preview or in-world mining; close it only when the
user accepts the appearance. These checks do not close existing world-quality,
navigation or sustained-performance gates.
Commands, manifests, images and retained failures:
[boulder fracture evidence](evidence/boulder_fracture/README.md).

## Blender hammer and shovel - 2026-10-24

The existing repair hammer now has Blender-authored R11 hands and a strike;
the new shovel is durable item 5 with crafting, mining, static model icons and
wear-preserving native pickups. Existing IDs, starter belts and saved contents
keep their identities. Each tool has five authored actions and one visible
gameplay contact. The original R11 body, pickaxe and hatchet remain intact.

The current heads use dense smooth geometry and brushed-steel PBR maps. The
hammer's projecting peen and the shovel's rectangular shoulder treads are
removed. The shovel's cutting end leads forward, while the inside of the scoop
is visible to the player. The earlier rounded-back interpretation was rejected.

The user requested committing this revision after the head-quality, orientation
and shoulder-tread changes. Earlier rejected variants are superseded. These
tool checks do not certify unrelated world quality or sustained performance.
Source/rebuild details, technical coverage, retained fixture failures and review history:
[hammer and shovel evidence](evidence/hammer_shovel/README.md).

## Gathering boulders, falling trees and corpse storage - 2026-10-24

Sparse native ground-cover boulders retain existing harvest identities, use shared
geometry and bounded nearby solid collision, reserve their footprint around roads
and trees, and grant 24 stone through mining (240 durability). E pickup cannot
bypass mining. Successful tree harvest now starts a native toppling/landing/fade
animation using the shared tree mesh; at most sixteen falls are active.

Dead zombies now have native persistent loot/storage, opened with E through the
standard inventory UI. Contents, stable identities, missing limbs and all fifteen
bone poses publish in the compound save with player inventory. A separate bounded
corpse body pool streams the saved records, leaving the living encounter slots
available. Menus/unknown collision freeze the corpse, and emptying a corpse never
refills it. Body residency and saved-record limits are twelve and 4,096 respectively.

Source and packaged interaction/save/reopen checks, native regressions, both native
build variants, inspected images, export logs and retained fixture/build failures:
[gathering lifecycle evidence](evidence/gathering_lifecycle/README.md).
Toppling is cosmetic and detached fragments remain transient. These feature
checks do not close the older world-quality, navigation or sustained-performance
requirements below.

## Current model inventory icons - 2026-10-24

Pickaxe and hatchet thumbnails now use the held tools' actual R11 equipment
meshes; the vehicle thumbnail uses the current car scene and its accessories.
The vehicle SVG override is removed. An offline 512px bake downsamples into the
existing transparent 128px atlas tiles, preserving every other icon and leaving
pickup meshes unchanged. Inventory and toolbelt share cached static images;
there are no live 3D icon viewports or cameras. Atlas dimensions and decoded
memory stay unchanged. Restarting reloads textures cached by an older process.

Source and exported UI checks pass all seven assertions, including exact
three-tile comparison; the images were inspected. Bake/export logs, screenshots,
provenance and the corrected initial test-setup failure are retained in
[current model icon evidence](evidence/current_model_icons/README.md).
This image-only change does not close existing world/navigation requirements.

Follow-through: Worlds.cmd, the Python development launcher and resource-pack
export now check source-content receipts and automatically import/rebake these
three icons when their transitive model/material/texture/import dependencies or
bake settings change. Unchanged inputs skip rendering and writes. This is a
source-launch/build step; packaged gameplay still uses static images. Seven
focused invalidation/rebake/restore checks and the gated export/startup pass;
see the automatic-refresh section of the same evidence. Other icon families and
live mod-asset watching are outside this follow-through.

## Optional third-person view - 2026-10-24

Escape → Session now has a Third-person camera toggle, off by default and retained
as a player preference separately from world saves. The existing R11 player model
is reused at the player's feet, with its head and body shadows restored. A native
SpringArm3D sweeps a sphere to retract the shoulder camera before solid obstacles.
Very close camera positions cull player geometry without disabling animations or
held-tool actions. The original eye camera retains all aim/reach queries; the
render camera centres the same visible target, so moving it back grants no extra
reach. Visibility, canopy substitutes and underwater effects follow the active
render camera. Vehicle cameras retain control while driving and restore the
selected on-foot view on exit. First-person transforms and materials restore
when disabled; the boom and aim update are idle in first person.

Real forest/menu, collision, aim, attack timing, preference and vehicle-transition
checks, inspected images and export evidence:
[third-person view](evidence/third_person_view/README.md).
This changes presentation only; movement ownership, saved worlds and existing
navigation/world-quality requirements below are unchanged.

## Developer vehicle spawning - 2026-10-24

Corrected after the user's failed first click: opening the Developer page does
not imply development mode, and the original check incorrectly required a mode
switch. Both the main vehicle button and the vehicle list entry now directly
request a visible frozen vehicle while gameplay stays active. Neither aim,
placement readiness, focus, footprint/slope rules nor a full live-body pool reject
this explicit request. A ground sample and simple clearance preference select a
nearby pose; tight areas have a forced fallback. The existing driving readiness
policy still controls physical movement. A full live pool parks one other body
without deleting its saved record. Model loading remains attached to the first
click without a retry deadline. Owned-item placement retains its existing rules.

One focused exported-game run checks first clicks from gameplay through both
controls, sky aim and an unavailable ordinary-placement callback. The previous
mode-rejection expectation is retained as historical evidence and explicitly
superseded in [vehicle spawn evidence](evidence/developer_vehicle_spawn/README.md).
Existing driving physics, parked stance height and world-save schemas are unchanged.

## Zombie combat, perception and passive corpses - 2026-10-24

Native zombie anatomy now evaluates the supplied rig's live skinned triangles and
blend shapes for weapon hits across fourteen regions. Movement capsules and old
limb hulls no longer decide damage. The shared-health follow-up above replaces
the original separate limb/body combat bars with one vitality total and reduced,
weapon-sensitive sever trauma. Wounded arm chains still affect attacks and crawling,
and destroyed heads remain fatal. Detached chains retain their caps, collisions and anatomical
attack restrictions; corpses remain targetable after displacement and can lose
additional limbs.

Healthy roaming is 0.72 m/s, pursuit 0.864 m/s and crawling 0.4 m/s, with existing
travel-driven gait. Native perception uses 32 m initial sight, 44 m engaged sight,
a 140-degree cone, close visibility checks and bounded footstep investigation.
Occlusion, last-seen memory, search, losing interest and unreachable-target
cooldown remain enforced. The existing native navigator owns routes; there is
still one physical integration owner and no direct-pursuit fallback.

Animation and joint drives remain off after death. Native contact-island checks
apply passive damping after support, then let quiet grounded bodies sleep.
The 2026-10-26 repair keeps joints connected rather than parking/recreating them.
Impacts, damage, support loss and nearby world edits restore ordinary simulation.
Airborne bodies keep falling. Support verification
also restores parked rigid fragments' gravity and swept collision settings;
parked sleep is committed after scene/contact synchronization.
Support verification
uses at most one short ray per island at 10 Hz, bounded by sixteen groups per
anatomy, so scattered fragments cannot starve behind a shared two-ray budget.
Health, evaluated hit queries and rest handling run in native code on the physics
thread; they introduce no GPU readback or second physics owner. Save schemas and
existing worlds are unchanged. The redundant Character Preview.cmd shortcut was
removed at the user's request; Worlds.cmd remains the normal launcher.

Source gameplay, clean release-library and exported-runtime evidence, inspected
images, retained failures and reproduction:
[zombie combat upgrade](evidence/zombie_combat_upgrade/README.md).
These bounded correctness checks do not qualify aggregate frame performance or
complete world-scale navigation. Automatic ladder/jump links, tight crawler
clearance and the other open gates in [NAVIGATION_STANDARD.md](NAVIGATION_STANDARD.md)
remain tracked there; this combat milestone does not close them. The existing
world-generation and district-quality requirements below also remain open.

## Alt-Tab input recovery - 2026-10-24

Temporary Alt access to tool controls now remembers when application focus loss
ends its cursor ownership. After application/main-window focus returns, a deferred
check restores mouse capture only if gameplay owns input. Inventory, session,
tool settings and map interfaces keep their cursor. A later root-window focus
event also handles returning through a native dialog. Focus loss still clears
held movement/strokes; fresh movement and mouse look resume without Escape.

Alt-Tab is excluded from the inventory shortcut using both the event modifier and
physical Alt state; plain Tab retains inventory behavior. Real-scene regression
checks inject input and both focus-notification orders, including a missing Alt
key-up, stale tool popup, modal preservation and delayed main-window focus.
Source, development-controls and exported-runtime evidence:
[focus recovery](evidence/focus_return/README.md).

## Ground-aware placement targeting - 2026-10-24

Single blocks and ordinary objects now fit their aimed footprint through a fixed
nine-point native support query. Grid blocks allow at most 20 cm of sampled base
overlap (25% of height for thin shapes) before choosing the next whole cell.
Authored block faces retain exact grid adjacency; surrounding soil cannot silently
move a wall up a cell. Objects use the highest sampled support with at most 3 cm
overlap (10% of height for thin objects). Excessive unevenness and unready collision
produce a red preview and reject before payment. Clicks repeat the same fit used
by previews. No save format, block-grid identity or terrain density is changed.

Source gameplay, clean release-library and exported-runtime assertions cover
real forest terrain, deep/shallow overlap, slopes, adjacency, preview/paid-placement
agreement and rejected-placement inventory conservation. The development input
regression covers stairs, removal, history and prefab capture. Retained failures,
build records, inspected images and reproduction:
[placement targeting evidence](evidence/placement_targeting/README.md).

This is a bounded initial-targeting aid, not continuous full-footprint geometry
or structural integrity. Whole-cell snapping can still leave ground gaps; automatic
gap filling/terrain enclosure remains deferred at the user's request. Revisit if
that feature is requested, requiring density/material-conservation and edited-ground
visual evidence. Existing prefab foundation surveys and explicit object-transform
controls retain their own rules. These checks do not qualify settlement terrain
fit, all terrain shapes or aggregate frame performance; world-quality requirements
below remain open.

## Resource gain HUD - 2026-10-24

The lower-right HUD now shows small shared-icon notifications such as Gained
Stone +1 for confirmed positive carried-item totals. Rapid gains of the same
item combine; five reusable rows expire/fade after three seconds and stop
processing while idle. Existing pickups, mining delivery, crafting, storage and
salvage refreshes feed the display. Load/restore/development/offscreen states are
quiet, carried-stack moves do not count, worn clothing is included in totals and
bucket fill changes are normalized to one bucket item. Inventory/storage rules
and native mutations are unchanged. Runtime checks and inspected 1080p evidence:
[resource gain feed](evidence/resource_gain_feed/README.md).

## One persistent game window - 2026-10-24

The world selector, generation/loading, gameplay and return now share one root
Window and one game process. A persistent session host changes scenes after safe
worker teardown; typed session arguments replace immutable OS flags for each
world. Generation and read-only photograph refresh run their existing task code
in a single offscreen viewport at 1920x1080 with matching antialiasing. Native
planning, baking, storage verification and publication retain their worker owners.
Cancellation joins tasks and restores session state before another world opens.
Confirmation dialogs are embedded. The legacy headless command-line coordinator
retains process isolation for diagnostics; player-facing flows create no child
renderer process. Loading data, percentage, timer and developer details remain
in the visible window, and a cover spans scene transitions.

Source and exported checks verify native window-handle/PID continuity, actual
creation/play/save/reopen/return, read-only pictures, cancellation, destination
leases and independent per-world settings. Evidence, retained failures and the
runtime packaging check are recorded in
[single-window session evidence](evidence/single_window_session/README.md).
A resource-loading-thread cleanup issue found during repeated switches was fixed
by keeping native helper-graph initialization on its owner thread. Cold setup may
still briefly occupy the main thread; this is not a total loading-time or
performance qualification. Long-run switching, all legacy developer recipes and
other hardware remain wider regression coverage, not claimed here. Existing
world-quality and navigation requirements remain unchanged below.

## Carried terrain, repair hammer and vehicle actions - 2026-10-24

Mined topsoil, stone and ores now place paid native terrain samples with right
mouse. One carried unit creates one recoverable sample; occupied stamps refund
through the saved native inbox. Neighboring solid material is preserved. Item 3
keeps its saved identity and is now the repair hammer: left mouse attacks, right
mouse repairs damaged blocks/objects/vehicles at animation contact. It no longer
selects construction controls. Session offers a saved, optional targeting outline
for every held tool/weapon. Building materials retain their own placement controls.

ESC / Developer lists searchable physical item pickups and an actual vehicle
spawn action; free spawning requires development mode. Vehicle item 501 uses the
ordinary native inventory, dropped-stack and container formats, preserving
structural damage through pickup/storage/deployment. Tap E retains entry; hold E
opens Enter / Pick up actions with live identity/range/occlusion checks. E exits
at any speed when an exit capsule fits in loaded space. Unoccupied vehicles keep
physics/momentum, remain resident while coasting and park once grounded/stopped.

Debug/release builds, native conservation/save checks, real input/UI/vehicle
integration, package runtime and grass continuity pass. Retained failures,
reproduction and inspected captures: [item integration evidence](evidence/gameplay_item_integration/README.md).
This closes the requested interaction implementation. It does not qualify total
frame cost, large-scale terraforming, vehicle cosmetic-dent persistence or final
interaction feel. Existing dents were already transient; structural durability is
preserved. Revisit balance/hold duration on play feedback and measure combined
travel/streaming/coasting costs before performance acceptance. Existing world
quality and navigation requirements below remain open.

## Grass continuity during placement and mining - 2026-10-24

The recurring edit-triggered grass blink had a separate native path from the
earlier single-pickup correction. Bulk exclusions, support-transform updates and
insertions discarded affected visible pages, then waited for budgeted uploads.
Faded ground-cover collections now compact local membership and refresh changed
resident pages within the edit call. Insertions retain old partial pages while
new payload is admitted; unchanged plants retain both transforms and fade ages.
The immediate work scales with touched resident pages/local groups and remains
separate from the background upload budget. Resident byte/page ceilings remain.

Native debug/release regressions, actual paid brick/native mining and per-rendered-
frame packet checks, retained failures and exported-runtime evidence are in
[edit continuity evidence](evidence/vegetation_edit_continuity/README.md). Explicit
restore retains its original rebuild semantics. Existing pickup/fade, streaming,
tree-support and generic-model checks pass. These checks close the reproduced
local edit path; distant travel, other shadow/shimmer causes, combined budgets
and sustained frame-cost qualification remain open below. If playtesting exposes
another blink, preserve its trigger and first failing frame against these witnesses
instead of treating post-settle membership as continuity proof.

## Zombie roaming, awareness and distant admission - 2026-10-24

The existing session spawner now waits eighteen active-play seconds after startup
or pose/world restore, admits outside the player camera at 40–64 metres, and
attempts one admission per eight-second interval. Collision, water, occupancy and
the six-controller cap still apply. Native awareness supplies randomized wandering,
sight acquisition, pursuit, last-seen investigation, a short local search and
loss of interest. Hidden movement cannot update the remembered destination.
Unreachable pursuit has a cooldown. Wandering/searching never supplies a player
attack recipient; existing authored contact and native route/motor owners remain.

Native debug/release, physical behavior, real-world distant admission and existing
navigation/combat verification are retained in [awareness evidence](evidence/zombie_awareness/README.md).
Human acceptance of pacing and encounter density remains open for play feedback;
revisit the declared ranges/timers against actual travel and surprise encounters
when that feedback arrives. Encounters are still bounded and session-local.
Saved population/loot, player health/death, automatic traversal links and sustained
population/frame-cost qualification remain the explicit requirements below.

## Held-tool impact timing - 2026-10-24

Gameplay hits now resolve at the actual held animation's contact pose, with one
live reach/occlusion query, native damage, feedback and wear per swing. Recovery
gates held-input repetition. Equipment, menus, inventory, Alt controls, focus loss
and world reload cancel pending strikes; native ownership is checked at contact.
The approved pickaxe animation keys and existing native stores/save formats are
unchanged. Empty hands use the existing relaxed hand-reach clip; a newly authored
punch is not part of this timing change.

Source and exported-runtime verification and inspected contact captures are
recorded in [attack timing evidence](evidence/attack_animation_sync/README.md).
Engineering checks cover contact/recovery/cancellation and existing damage/wear
routes. Human acceptance of strike feel remains open for play feedback; revisit
the contact profiles against the actual held meshes if that feedback identifies
a mismatch. This does not close the generator, storage, mining-latency or world
performance requirements below.

## Session menu and contextual tool controls - 2026-10-24

Escape now opens Session and Destinations consistently. Toolbelt duplication and
editor categories have moved out of that menu. Hold Alt to use the selected
tool's quick controls; detailed construction/object/road settings open their own
scrollable workspace above the belt. World tools owns diagnostics, vehicle and
water authoring, while Actors owns actor/resident controls. Closing settings
returns to aiming; another Escape opens Session. Gameplay retains owned-item and
cost checks. Existing input, save/native ownership and original tool capabilities
are retained, including both box-brush variants.

The 34-check belt/focus regression, 34-check player/save smoke, 51-check combined
interaction, 6-check object accessibility and 17-check actual water-action checks
pass. Relevant fullscreen 1920x1080 captures were inspected. Failed implementation
and outdated-fixture runs remain in [tool-menu evidence](evidence/tool_context_menu/README.md).
The controls guide and runtime hints now name Alt/tool settings and ESC/session.
Human usability acceptance remains open until reviewed; follow up on that feedback
with the same actual tool/input routes. This requested UI work does not complete
or replace the generator/storage/mining/performance requirements below.

## Optional generated world names - 2026-10-23

Blank or whitespace-only names in Create world now receive a random two-word name,
such as Misty_Grove. The assigned name appears in the field and is passed unchanged
to generation. Existing save/backup/model/lock names are avoided, including case
aliases; a numeric suffix resolves collisions. Typed names retain existing
validation. Naming uses its own RNG and does not change the terrain seed. The
short browser policy/create-action check passes; see
[automatic naming evidence](evidence/world_names/README.md).

## Default gameplay tool selection - 2026-10-23

When gameplay becomes ready after startup/reload, an unselected toolbelt equips
its first owned tool in belt order. Returning from development mode does the same
if there is no previous gameplay selection. Explicit empty-slot selections and
other existing selections remain intact. The scan checks at most ten slots at
these transitions, never each gameplay frame, and never moves or creates items.
The actual HUD interaction/pose-restore check passes; see
[default tool evidence](evidence/toolbelt_default/README.md).

## Target durability feedback - 2026-10-23

Accepted gameplay attacks now show the target's name, remaining/maximum durability
and a colored bar beside the crosshair. Repeated hits refresh a 2.2-second display;
it fades and stops processing while idle. Inventory clears it immediately, and
menu/development focus suppresses it. Existing damage results supply the values;
there are no new world queries or health polling. Character hits show the struck
region's health. Actual-world attack and character checks pass (73 and 19 checks),
with block/object screenshots inspected at 1920x1080. Earlier failed setup and UI
checks remain documented in [target durability evidence](evidence/target_durability/README.md).
This is interaction presentation, not closure of world or performance gaps below.

Follow-up: fatal hits now hide this display synchronously rather than showing a
zero bar. Shared balance definitions and the initial [durability table](DURABILITY_TABLE.md)
cover every registered model, block material, cover species, terrain/entity class
and durable tool without changing maxima or save formats. Standalone character
anatomy keeps its own authoritative definitions. The table explicitly records
unsupported damage coverage and provisional values; listing them does not complete
player health, independent paving damage or material-specific terrain hardness.
See [catalog and destruction evidence](evidence/durability_catalog/README.md).

## Loading presentation and visible generation work - 2026-10-23

Generation and gameplay loading now share a wide, shallow bottom-centered progress
bar with smaller text and an overall percentage. The percentage is a stage-weighted
completion estimate using real counters where available, not an elapsed-time or
remaining-time prediction. Generation reserves verification/publication and the
final playable load: its child finishes at 88%, publication hands off at 94%, and
only the existing terrain/collision/object/water readiness gates unlock play at
100%. Ordinary saved-world loading starts at 0%. Cancel/error states stay explicit.

The follow-up adds centered gold/green TerraForest lettering and a default-on,
scrollable developer panel covering available native progress, raw queues/cache,
addon readiness, stage timings, world paths and coordinator results. Landscape
loading now exposes the actual required coverage fraction and worker/queue/cache
counters directly in the bottom bar; nearby-first coverage counts only its existing
384 m admission region. Diagnostics stop polling when gameplay starts. Targeted
rendered and actual generation/fresh-process reopening checks pass; see
[developer loading evidence](evidence/loading_developer_details/README.md). This
improves visibility; it does not close the loading latency or world-quality gaps.

The loading bar now shows elapsed time and an approximate remaining-time estimate.
Elapsed time carries from browser creation through the generator/coordinator to
the first playable load; later reloads start fresh. The estimate uses recent
measured progress, initially says estimating, and withdraws a stale prediction
while work is stalled. Completion freezes the total. This is a rough prediction
from weighted work, not a measured guarantee for every upcoming stage. See
[loading timer evidence](evidence/loading_timers/README.md).

Compact loading remains the default: a centered 1120-pixel progress panel at
1920x1080. The inline Compact switch has been removed at the user's request;
the optional width preference remains in loading_presentation.cfg. Timers and
technical details remain available. Earlier width verification is retained in
[compact loading evidence](evidence/loading_compact/README.md).

Generation and gameplay loading now share the same 50% dim overlay behind their
UI. Captures preserve the full rendered 1920x1080 lossless PNG, replacing the
previous forced 1280x720 reduction followed by upscaling. Display uses explicit
linear filtering at native size. Existing lower-resolution sidecars need the
read-only Refresh photographs action; they are not sharpened by upscaling. Actual
refresh, fresh generation/publication and reopening evidence is retained in
[loading photograph quality](evidence/loading_photo_quality/README.md). This is
presentation fidelity, not approval of the existing world art or a performance
qualification. World data and gameplay rendering settings remain unchanged.

Each photograph now names its viewpoint and exposes destination terrain/collision,
water, nearby vegetation readiness, then capture/save. Map preparation reports
pending layers, saved-world identity verification and cache writes. The first
instrumented three-view check spent 10.543 s loading destinations, 18.349 s waiting
for vegetation and 1.194 s capturing/saving images. These are finite observations,
not performance qualification. Photograph latency remains to improve alongside
streaming/vegetation admission: compare per-view timings and equal visual readiness
before closing it; hiding incomplete vegetation or dropping views is not a fix.

Evidence and final visual review: [loading progress](evidence/loading_progress/README.md).
This completes the requested UI presentation scope, not the larger generator,
storage, mining or generated-world quality requirements below.

## Bounded unpublished terrain generation integrated - 2026-10-23

Production generation now checkpoints its native earthworks inside the isolated
staging world before a compound root exists, then continues through bounded
residency. It no longer depends on keeping every authored sample resident until
the first complete-world save. Captures retain the exact private checkpoint
lineage; only verified outer publication selects the complete world. Existing
storage and nonpristine worlds reject before staging changes. Cancellation and
failed first outer publication retain safe retry/no-publication behavior.

Evidence: [generation staging](evidence/terrain_generation_staging/README.md).
The actual coastal plans for seeds 0/42/1703 serialize exactly like ordinary edits
under a 512-page bound. One native job authors 16,896 pages with 1,024 resident
pages and reopens with 32. The actual connected-world Generate → Load → Play
workflow and fresh full-game/cache reopen pass. These are separate finite scopes:
the rendered world has 479 authored pages, not the synthetic capacity workload.

This closes the previously missing unpublished-checkpoint generation mechanism.
It does not close populated travel beyond the former cap, long unsaved gameplay
pressure, mining arrival, retention/compaction, POI/options coverage, compute
benefit, visual world acceptance or thermal qualification. Private cancelled and
superseded products remain retained until ownership-aware collection exists.
Live command/checkpoint UI progress and finite mid-bake interruption cases now
have [generation lifecycle evidence](evidence/generation_lifecycle/README.md).
Planning runs on a worker while the loading screen remains active; native baking
starts after that screen is ready and publishes coherent counters without the
terrain lock. A native product-publication interruption and termination of the
actual Windows generator child retain valid private prefixes, publish no partial
world and permit verified regeneration under the same public name with a fresh
staging owner. Source and exported generation/reopen pass, with all four map
layers hitting cache and canonical bytes unchanged on read-only reopen.
These cases close the missing live progress and safe-regeneration evidence,
not physical power-loss/disk-full coverage or partial-bake resume. Retained
private products still need ownership-aware collection; broader storage failure,
capacity/runtime and world-quality gates remain open.
Keep every remaining requirement in WORLD_WORKFLOW_REDESIGN.md active.

## Selective native terrain residency integrated - 2026-10-23

Ordinary regional world loading now mounts the checkpoint directly instead of
expanding every edited sample. Exact saved pages fault through the native terrain
worker into a bounded LRU; unsaved pages and atomic edit footprints stay pinned.
The 16,384 resident-page ceiling is unchanged while the authored catalog can exceed
it. The capacity check reaches 16,896 pages with 1,024 resident pages, then cold
reopens with 32. Exact meshes, density/normal queries, incremental publication,
newer-edit pinning, damaged dependency rejection and allocation rollback pass.
Actual generated-world playback uses paging and hits all four baked map layers.
See [evidence/terrain_residency](evidence/terrain_residency/README.md) and
[the remaining storage contract](TERRAIN_REGIONAL_STORAGE.md).

This supersedes older statements below that ordinary loading still fully expands
regional terrain. It does not close mining response, whole-world memory or runtime
qualification. Demand faults run synchronously on the worker; targeted prefetch,
rendered populated travel beyond the old history cap, unsaved-edit pressure,
retention-safe collection/compaction and the failed first-visible mining gate
remain required. Finish those with explicit reader/checkpoint ownership, crash and
corruption recovery, exact distant representations, rendered travel and latency
evidence. Generator options/POI coverage, world visual quality and compute/thermal
qualification remain open; do not return to water flow or unrelated gameplay work.

The generated-checkpoint held-mining rerun explicitly still fails: first burst
capture-to-draw p95 about 272 ms, second about 73 ms, and both visible-gap gates
fail despite frame p99 below 20 ms. The older generator-1 fixture is a different
world, so this is not a controlled regression comparison. The follow-through
worker trace identifies repeated reconstruction of the still-visible 256 m owner;
native replay has no page faults during those expensive builds. Timestamped native
simplifier scratch removes nested neighbor/dedup searches with 60 byte-identical
pre-change mesh cases, but the new actual-world first-burst p95 is still 211 ms
and its maximum visible gap 284 ms. Both gap gates remain failed. See
[terrain_simplifier_links](evidence/terrain_simplifier_links/README.md).
Arrival needs bounded local owner replacement, preserving distant representation,
joins and collision, then the unchanged 150 ms response/gap gates. Prefetch remains
required for cold-storage admission; it cannot resolve the measured whole-parent
rebuild. The optional regional renderer is not automatically production-qualified.
The 2026-10-26 readiness follow-up fixes absent-root publication. Its retained
generator-23 failure (243.948 ms first response / 320.786 ms maximum gap) led to
the production coarse-column fix above. Explicit existing-parent arrivals now
pass without hiding coverage; unchanged attributes/joins/collision are checked
against fresh native geometry. Broader checkpoint/paging and populated-travel
qualification remain required. See `evidence/terrain_editing/README.md`.

## Block placement forest exclusion corrected - 2026-10-23

The reported Character Preview / slot-5 brick disappearance was reproduced in the
main scene: one brick outside all solid trunks removed three trees and their
shadows because construction used wind-expanded canopy boxes. Structure exclusion
now shares the native trunk proxy's solid bounds; rendering bounds stay independent.
The actual paid/right-click route retains all 2,724 trees and 3,179 tree/shadow
MultiMesh records, with no canopy revision or forest rebuild. True trunk overlap
and frontage undo/redo/restore checks pass. Images were inspected; the failing
reproduction and initial diagnostic timeout remain recorded in
[evidence/block_forest_exclusion](evidence/block_forest_exclusion/README.md).
This closes the reproduced canopy-exclusion defect, not the broader unfinished
generator, terrain residency, mining latency or populated-runtime requirements below.

## User-directed generation workflow correction - 2026-10-23

The ordinary Generate → Load → Play path now uses one generation child, native
binary verification and root-last publication. It previously booted a rendered
developer review twice. Production now builds field/prefab data before rendering,
captures actual loading photographs, bakes the map and opens the published save.
The old developer qualification remains available separately. Source creation,
fresh full-game reopen with all four map cache hits, cancellation, native damaged
section rejection, and explicit-PCK generation/reopen pass. Selector, creation,
generation and restored map images were inspected. See
[evidence/unified_generation_flow](evidence/unified_generation_flow/README.md).

The generation-only native lake job now replaces frame-paced lake authoring. It
preserves the accepted volume/contact algorithm and exact saved bytes. Native
authoring measured about 0.9–2.2 seconds, versus the earlier 15–29-second paced
stage. In-flight cancellation, time budgets, protected existing saves and actual
source/PCK creation/reopen pass. It also exposed two map bookkeeping defects:
exact block paging advanced an unsaved content stamp, and water serialization
advanced a logical map revision. Both now preserve unchanged content; cursors
still invalidate on residency changes and authoring still invalidates maps.
The saved-water alias also uses the exact snapshot identity and raster size.
See [offline_generation_bake](evidence/offline_generation_bake/README.md).

This closes that duplicated review workflow and generation-authoring handoff, not
the complete rewrite. Latest source runs observed 29–42 seconds; the explicit-PCK
connected run took 60 seconds, including 36 seconds for photo residency. These are
different warmed/cold seeds/layouts, not controlled speedup ratios or universal
instant generation. First rendered photographs, scene finalization/handoff and
whole startup cost remain required generator/loading work. Do not reopen water
flow or art direction. The later selective-residency section above supersedes the
full-expansion/history-cap limitation; prefetch and rendered pressure remain open.
Full options/POI coverage, compute equivalence and
benefit, world visual quality, populated runtime/thermal proof, and clean-machine
release installation also remain open. Unused Blender source import was disabled;
the updated resource pack starts and reopens with 14 external native DLLs.

## Native dirty-page saves integrated - 2026-10-23

Compound saves now freeze changed native terrain pages and merge touched regions
against their bound checkpoint. Full-history sample copying and recompression are
removed from subsequent unchanged/local saves. The 2,048-excavation production
fixture captured zero unchanged sample bytes and 12 KiB for one local edit, with
exact reopen, backup, root-failure retry and asynchronous edit/save ordering checks.
See [evidence](evidence/terrain_dirty_capture/README.md). This is not completion of
terrain storage: key scans, legacy block copies, compressed-history verification,
prefetch/admission, retention-aware cleanup and the rendered mining arrival gate
remain open. Selective residency and native beyond-cap capacity now have the
separate evidence above; populated rendered pressure still needs qualification.

## Terrain edit rejection is transactional - 2026-10-23

An allocator probe confirmed partial brush edits after a returned failure.
Staged native edits, allocation rollback, safe map allocation and preallocated edit
replies now pass 512 fault combinations / 224 forced failures with zero tracked
allocation leaks. Successful fields, receipts and three generated earthworks
archives retain their earlier exact hashes. See [evidence](evidence/terrain_edit_atomicity/README.md).
This establishes a prerequisite for incremental captures; it does not close full
capture/recompression, paging, cleanup or the failed rendered mining-arrival gate.
Continue the native dirty-page/checkpoint work in TERRAIN_REGIONAL_STORAGE.md.

## Character integration checkpoint — 2026-10-23

Original Human R11 and Zombie Lab packages are preserved in asset-only baseline
`e63a36d8`. Character work uses an isolated `codex/character-integration` checkout.
The 2026-10-23 pause synchronization combines the latest world checkpoint
`3e568575` with character/navigation checkpoint `f9e4b4ad`, preserving both histories.
The original world branch can advance to this combined checkpoint without a
rebase. Shared structures DLLs were rebuilt from the combined sources in both
variants; source merges had no conflicts. Integration checks and their exact
binary identities are retained in [sync evidence](evidence/character_world_sync/README.md).
R11 replaces first-person box hands/pickaxe/axe, and bounded R4 zombie encounters
now use loaded collision and existing melee/tool-wear adapters. See
[contract and remaining requirements](../addons/characters/README.md) and
[evidence](evidence/character_integration/README.md). Scoped runtime/world checks
pass; the old combat and packaging suites still fail identically on the baseline.
Those failures remain open and are not overridden by the new fixture passes.

User playtesting then exposed cancelled autonomous windups and overlapping zombie
movement capsules. The initial contact fixture had omitted per-tick manager
refreshes. Idempotent behavior changes, solid peer/player collision, bounded local
steering and reachable prone/standing clearances now have new crowd and live-host
checks. See [failure reproduction and fix evidence](evidence/zombie_encounters/README.md).
This corrects the earlier autonomous-attack claim; that earlier fixture alone did
not establish working encounters in the actual host loop.

The navigation follow-up connects zombies to the existing native `ActorRoute`
core through an external-body service, retaining one character body/motor owner.
The shared [navigation standard](NAVIGATION_STANDARD.md) now declares profiles,
collision layers, readiness, blocked/unavailable states, budgets and interaction
permissions. Local wall/stair traversal, moving goals, water avoidance, geometry
invalidation and closed wooden-door attacks have dedicated checks; retained
failures and final evidence are recorded in [navigation evidence](evidence/zombie_navigation/README.md).
Door attacks use authored contact timing and existing world durability/removal,
with no player salvage or tool wear. This updates the earlier obstacle-navigation
requirement only for the checked local cases.

Regional walking navigation now has a derived height-aware graph and bounded
collision interests. Checkpoint `adf6c72f` records the implementation; world
checkpoint `6e3575fc` is merged as `8ae421d8`, with combined native libraries rebuilt.
The later native-lake/map-identity checkpoint is included by the synchronization
above. Selected actual saved-world tower and cave journeys pass in both directions. The tower
pursuer breaks the intact wooden door and reaches the second upper floor; the
cave pursuer reaches the player beneath its terrain roof and returns outside.
All210 tower and37 cave source files, including regional sidecars, remain unchanged.
Debug/regional/release fixtures and inspected images are retained in
[evidence](evidence/regional_navigation/README.md); earlier failures remain visible.
The detailed bounds and policy are in [REGIONAL_NAVIGATION.md](REGIONAL_NAVIGATION.md).

This closes the earlier wholly-unimplemented regional graph, tile/floor walking
connections and selected cave-journey requirements. It does not close arbitrary
world reachability: the host admits at most six residents within96m, and distant
80m residency evidence is component-level. Required continuation: faster cold
planning (selected outbound queries still9.8-21.8s across rendered/headless checks), actual full-domain pressure and
travel, current owned-mine and broader seed/building journeys, continuous moving
targets and heterogeneous crowds. Resume these now that the shared graph exists;
close them with autonomous live-host travel, explicit unavailable/recovery and
measured workloads. Automatic authorized ladder/jump links and tighter crawler
clearance need their own capability/interaction checks. Door destruction still
needs fresh-process compound save/reopen beyond its provider snapshot round trip.
A rendered773ms interval and cooperative planning overruns remain recorded; total
CPU/frame, large populations, foot planting and world/art acceptance remain open.
Do not expand population or claim whole-world navigation from the selected passes.
Further world integration must merge sources and rebuild libraries together.

This is a first integration milestone, not completed survival gameplay. Required
continuation: player health/death/respawn, saved encounter identity/state and loot,
broader traversal/link coverage, third-person/outfit presentation,
authored empty-hand punches and construction grips, draw/stow transitions and
camera/tool wall clipping, plus sustained population/frame-cost qualification.
These are deferred because this milestone preserves native movement and existing
world save schemas while admitting the source rigs. Resume after the rig/spawn
contract is accepted; close each with actual gameplay, save/reopen or rendered
animation evidence as appropriate. The original source reports do not certify
this host integration or close the wider world visual/performance gates.

The relaxed placement follow-up supplies one Blender-authored empty-hand gesture:
the whole hand is low with a neutral wrist, a slightly extended index and natural
thumb. Empty hands keep the original idle between actions, including while moving;
the one-shot automatically lowers the hand back to rest. It is presentation for accepted single-block/terrain-fill submissions,
not a construction-tool grip or general interaction system. Editable source,
runtime animation, review images and targeted host checks are linked in
[placement evidence](evidence/human_placement/README.md). The other presentation
requirements above remain open.

The zombie dragging-walk follow-up adds an in-place Blender-authored right-leg
drag with a weight-bearing left step and a continuous two-second loop. Standing
pursuit defaults to 0.45 m/s with matched playback; original R4 actions and
severed-leg crawling remain available. Flat-floor evaluated-skin checks and real
controller transitions for that original draft are in
[gait evidence](evidence/zombie_drag_walk/README.md). The user rejected its stiff,
floaty presentation on 2026-10-24. The current **revision 2** rebuilds
support/recovery timing, heel/toe roll, weak-side collapse,
spinal follow-through and uneven hanging arms. Playback now follows measured
body travel, including holding the gait when collision stops the body. Its 24
gait checks, 17 encounter checks, nine rendered actual-world combat checks and
two slope cases pass. Normal/half-speed review media, sampled sole-contact
measurements and initial failed runs are in
[revision 2 evidence](evidence/zombie_weighted_limp/README.md). Visual acceptance
remains open for user review of that preview; passing checks do not establish
realistic presentation on uneven terrain.
The previous selected tower/door/upper-floor round trip also passes at this slower speed
with all 210 source files unchanged. Cold paths in that uncontrolled run take
20.3/40.2s and cooperative planning overruns remain; the animation does not close
the existing navigation timing requirement.
This is animation presentation and a deliberate speed change, not new traversal
capabilities. Terrain foot planting, larger populations and the broader regional
navigation/performance requirements remain open.

The diagonal pickaxe follow-up is an **uncommitted review draft in the character
worktree**. It adds a diagonal ready grip with the left hand below the right and
a forward strike from the right with a small left/down diagonal, plus matching
tool locomotion holds. The initial sideways sweep was rejected; the first forward
revision was too centered. The current revision keeps hands/handle on the right
and only 6–8 degrees of left shaft roll through contact and a short follow-through.
The 20–24 degree revision was rejected for excessive left twist; torso turn is
also reduced to one degree. The working point stays right of center. Engineering
and rendered review evidence are in [pickaxe draft evidence](evidence/pickaxe_diagonal/README.md).
Visual acceptance remains open: the user explicitly requires approval before
any commit. Return when the user has reviewed the video and approved the grip,
hand deformation, camera crop and swing timing; otherwise revise the draft.
Do not merge it into the ongoing terrain branch before that approval.

The user asked to keep the reduced-twist v4 candidate and try a separate full
right-to-left sweep. That experimental copy was rejected as a complete visual
regression on 2026-10-23. It never replaced the game's v4 selection. Its source,
tools and review stills are archived in
[rejected full-sweep evidence](evidence/pickaxe_full_sweep/README.md), outside the
character addon. All eleven preserved v4 source/runtime/tool/test/video hashes
still match. The requested broader swing without leftward twist remains
unresolved; the rejected copy is not an accepted implementation. Any future
attempt must start from the kept v4 candidate and receive visual review before
replacement or commit. No further variation is being authored during this
rollback; animation approval and terrain synchronization remain pending.

A second copy preserved v4 through contact and added a left follow-through.
The user also rejected that result; its passing engineering checks do not qualify
the appearance. Source and review evidence are archived in
[rejected left-follow evidence](evidence/pickaxe_left_follow/README.md).
The current request is a fresh copy of preserved v4 with a strike from the right
side rather than from above. Both rejected continuations are excluded as motion
sources. Visual approval, committing and terrain synchronization remain pending.

The separate side-strike draft is now authored from the exact preserved v4 blend.
It retains the ready grip, draws back lower to the right, drives forward
diagonally, keeps the shaft leaning right and torso neutral, and recovers from a
short follow-through. It is available only in the review preview; v4 remains the
normal gameplay selection. Twelve scoped runtime/animation checks pass, and an
eight-second studio video plus stills are retained in
[side-strike review evidence](evidence/pickaxe_side_strike/README.md).
The widest wind-up partially crops at the right/bottom screen edges. The user
reviewed this as a good alternate and requested a separate copy with more
pullback toward the player before launch. The liked side-strike assets remain
unchanged and uncommitted. The newer
[deeper-pullback copy](evidence/pickaxe_side_pullback/README.md) adds 8 cm toward
the player during wind-up and rejoins the liked action at frame 28; contact,
follow-through, recovery and ready poses are preserved. Nine scoped comparison
checks pass. The user reviewed that deeper pullback as better and requested a
test copy with a small rightward tool twist and a swinging motion throughout,
replacing the straight pushing quality. The liked deeper-pullback assets remain
unchanged. The new [arc-swing test copy](evidence/pickaxe_arc_swing/README.md)
adds a five-degree rightward tilt during the stroke, uses an elliptical lower-hand
path with more tool rotation, and curves the wind-up and recovery. Forward contact
is preserved; lower-hand forward extension falls from about 22 cm to 10 cm.
Twelve scoped animation checks pass. Its normal/half-speed studio video awaits
user visual review, including the widened right-edge wind-up crop and recovery.
The user then explicitly authorized committing and syncing the work. The liked
deeper-pullback side strike is now selected for gameplay, with diagonal holds;
the latest arc-swing copy remains an unselected visual test. Earlier no-commit
statements are historical. Character runtime, packaging, pullback/arc comparison
and diagonal-world checks pass. The actual-world placement test verifies the new
default action and idle return. The terrain-fill-feedback failure was traced to
the test retaining gameplay's excavation-only admission policy after switching
building inventory to editor costs: its sample was queued, not accepted by the
terrain worker. The fixture now checks rejection without mutation/animation,
then explicitly selects editor admission for cube and brush fills. Actual native
publication, gesture activation and idle return pass in headless and rendered
42-check world runs. This closes that specific reported failure without changing
gameplay edit permissions. See [fill-feedback correction](evidence/terrain_fill_feedback/README.md)
and the earlier [integration evidence](evidence/pickaxe_integration/README.md).

## Regional terrain checkpoint integration - 2026-10-23

The character worktree was fast-forwarded to the latest committed terrain
checkpoint `17f949a9` on 2026-10-23. All animation drafts remain uncommitted and
unchanged; only this shared status document required a clean three-way merge.
Character runtime, the arc-swing copy, zombie dragging walk, temporary-world
pickaxe playback and rendered loading-UI checks pass on the combined state.
See [synchronization evidence](evidence/animation_terrain_sync/README.md), including
the retained incomplete headless UI attempt and successful rendered rerun.
This synchronization does not resolve animation visual acceptance or authorize
committing the animation work. Later terrain commits still require another sync.

Actual compound saves now select native compressed, immutable terrain packs;
source generation, fresh reopen, exact prior-world equivalence, corruption/failure
protection, cloning and recovery have scoped checks. See
[TERRAIN_REGIONAL_STORAGE.md](TERRAIN_REGIONAL_STORAGE.md) for formats, evidence
and required continuation. This is not yet native selective residency: full
capture/recompression and full expansion still occur, and the resident cap is
unchanged. Dirty-page capture, paging and retention-aware cleanup/compaction remain
immediate requirements before storage/long-run readiness can be accepted.
Explicit --main-pack child propagation now passes actual bundled creation/reopen
and publication (d4340f6f90ce21f9e3b5a0f5abc1542c), with identical complete-world
signature. Earlier failed launcher checks are retained; startup alone was insufficient.

## Terrain history storage evidence - 2026-10-23

The broader persistence rerun still fails pending lake shutdown capture and
deleted lake ID retention (20261023T075205102867Z). These are reproduced current
defects, not historical assumptions. Investigate provider drain/cursor persistence
before comprehensive persistence acceptance; ordinary save/reopen passes.

Native edit arithmetic remained bounded through 2,048 distributed excavations;
archive capture grew with history. One output reservation plus format 3 CRC32C
reduced capture cost in the scoped check, with exact restore and legacy backup
migration verified. See [evidence](evidence/terrain_history_storage/README.md).
This does not close the monolithic terrain store, resident page capacity,
selective loading, combined save latency or the failed rendered arrival gate.
These remain active next requirements, with capacity/travel/recovery/save-reopen
and visible-latency evidence required before closure.

## Rewrite checkpoint — 2026-10-23 (work remains active)

Native road/lot planning, shared preview/bake plans, layout options, engine-owned
creation and verification, generated lake initialization, loading photographs,
root-last publication and interrupted-publication recovery are implemented and
have scoped evidence in WORLD_WORKFLOW_REDESIGN.md. Source and bundled generation
have passed; the latest exported pack starts, but clean-machine release installation
and current full bundled integration still require verification.

Vegetation now scatters detail without repeated four-metre rows. Stable harvest
identities and base stones remain; procedural detail positions change. Normal-view
circular prefetch passes a66m walking check with zero missing visible owner-frames,
no rejected publications and no deferred renderer pages. The repeat endpoint was
inspected. Distant terrain canopy shadows use a bounded native worker mask, while
nearby real shadows remain. These do not prove zoom/high-speed/teleport continuity
or sustained populated-world cost. See evidence/vegetation_rewrite/.

Still required in this same rewrite: complete options and map layers; bounded
native parallel generation/compute integration with equivalence and benefit evidence;
canonical regional storage capacity/recovery; large-edit/mining scaling; remaining
vegetation streaming cases; clean standalone export; populated travel/frame-cost
checks and world visual acceptance. These remain active, not optional. Preserve
0BSD, existing saves and accepted static water. The 2026-10-26 readiness follow-up
and subsequent coarse-column fix close the reproduced generator-1 and generator-23
150 ms arrival fixtures, including a read-only saved-world copy. Native fallback
applies to the ordinary renderer; broader travel and large-edit scaling remain
open. See the follow-up above
and WORLD_WORKFLOW_REDESIGN.md.

## Native world-generation rewrite in progress — 2026-10-22

Regional road search/surveys, street grading, building lot searches and entrance
fit now use production C++ APIs. The generator UI and actual bake share a cached
placement plan. Full creation and fresh-process restoration pass for
`native_world_rewrite_42_20261022`; cached loading photos were inspected.
[Evidence, measured timings and remaining requirements](evidence/native_world_generation/README.md).

This closes the scripted road/lot computation and disconnected placement-preview
steps, not the entire rewrite. Native job orchestration/compute, standalone
creation, complete map layers/settings, canonical storage/capacity qualification
and sustained performance remain active requirements of WORLD_WORKFLOW_REDESIGN.
Visual settlement quality remains unaccepted; this implementation preserves the
current recipes. No water or gameplay-detail milestone replaces this priority.

## Active priority changed — 2026-10-22

The user stopped mine/POI detail work. The active deliverable is the unified world
generator, selector, loading presentation, map, native/compute generation pipeline,
baking, caching and storage described in [WORLD_WORKFLOW_REDESIGN.md](WORLD_WORKFLOW_REDESIGN.md).
Earlier next-step instructions for mine integration are superseded. Open defects
remain tracked; UI improvements do not close native generation or capacity work.

## Current unfinished-work handoff — 2026-10-22

This is the current priority index, not an exhaustive replacement for the open
requirements and evidence in the chronological entries below. Moving to another
milestone does not close those requirements. Each deferred item must retain a
reason, prerequisite/return trigger and closure evidence.

| Work | Status and reason | Prerequisite / return trigger | Required closure evidence |
| --- | --- | --- | --- |
| Generated market cellar storage | Scoped interaction/persistence checks complete; see `evidence/market_cellar_storage/` and `evidence/market_cellar_persistence/` | Recheck if storage, prefab placement or loading changes | Actual route, exact inventory roundtrip, gameplay-mode deposit/save/fresh-process reopen and reached chest identity/protection all pass; this does not close room art or broader persistence failures |
| Cellar room presentation | Unreviewed; prior room capture was obstructed by the ladder | After storage interaction, before calling the location accepted | Clear interior capture and review of usable circulation and furnishings; human acceptance remains distinct |
| Connected regional destinations and owned mine | Incomplete; current default world has only two public places | Main world-generation milestone after the cellar check | Actually generated accessible locations, connected roads, intentional underground access, map agreement and fresh-process reopen |
| Regional landscaping and travel quality | Incomplete; exposed banks and route quality cannot be accepted from planning checks alone | Alongside regional content integration | Inspect road/terrain transitions and junctions; complete ground/vehicle travel on the actual generated routes |
| Edited-ocean streaming | Deferred so world-content work can proceed; resident capacity failure remains open | Before large-world readiness qualification, or immediately if ordinary play reaches capacity or threatens saved edits | Complete runtime ownership/selective loading, retained far/map edits, quantity accounting and retention; pass edited travel/capacity and save/reopen checks. See [storage contract](OCEAN_EDITED_STORAGE.md) |
| Integrated world performance | Not qualified by isolated passes or a 60 FPS screenshot | Once representative connected content is available, and whenever an ordinary-play regression appears | Short diagnostic checks first, then representative 1920x1080/60 FPS travel and sustained measurements with recorded hardware/settings and CPU/GPU/memory evidence |
| Legacy world persistence regression | Last recorded broader check failed lake shutdown-drain and ID reuse assertions; later narrow water checks do not establish closure | Before comprehensive persistence acceptance; sooner if the ordinary save path shows a related failure | Reproduce or disprove the exact failing assertions on the current build, retain logs, and verify combined save/reopen without weakening the assertions |
| Model paging and arrival | Historical checks do not qualify detailed populated-world residency or all arrivals | Before promoting paging/defaults or claiming large populated-world support | Inspect current runtime defaults, then test the same populated route with edits/save/reopen, visible/collision readiness and bounded residency |
| Save/reload latency and storage growth | Historical measured hitches and capacity/recovery gates need explicit current-build closure | During integrated loading/storage qualification; immediately for an ordinary-play regression | Measure actual dispatch/restoration, verify failure recovery and authoritative/cache bounds, and attach evidence for each previously failing stage |
| Map cost and edited-world coverage | Regional coverage has progressed beyond the older register; cold work and full edited-world qualification remain open | Alongside additional destinations and edited-world travel | Verify current terrain/water/block/model layers against the saved world, with cache invalidation, reopening, useful zoom and bounded work; do not reimplement already completed layers |
| Vegetation continuity | Near gameplay exists; distant/bulk-change continuity and combined budgets are unqualified | Inspect along the connected regional routes | Ground/elevated travel and harvesting checks with the accepted sparse distribution, no area flicker or unsupported vegetation, and recorded resource costs |
| Entities and authority boundaries | Stores and limited residents are not representative simulation or multiplayer proof | Before expanding population-dependent world content | Representative activation/navigation/animation workload and ownership/command audit; networking implementation remains deferred by user direction |
| Standalone delivery | Local tooling and launchers do not prove a clean installation | After coherent world integration, before distributable/release acceptance | Create/open/export on a clean installation without the development Python/toolchain; verify supported configuration and recovery |

Water remains static: flow and spillage are deliberately excluded, not pending
requirements. Preserve existing saves. Review earlier open entries when their
prerequisites become available, and explicitly record closure evidence rather than
assuming a later successful test covers them.

The older "Playable world foundation - current contract" coverage register below
remains the broader scope checklist. Its dated implementation descriptions are
historical: reconcile them against later evidence and current code before scheduling
work. In particular, later ocean-map evidence establishes regional map coverage;
the older row saying the live water layer is absent is not a current implementation
claim. A new narrow pass cannot silently close a broader historical failure.

## First baked regional connection — 2026-10-20

The terrain-fitting seed42 neighborhood now has an approximately 413 m forest
road toward the central site, baked as ordinary native terrain edits and persisted
with the neighborhood. Play Terrain-Fitting Neighborhood.cmd defaults to a separate
v3 editable copy of terrain_connected_clear_20261020. --review-version 1 or2 keeps
previous sources/copies accessible. Existing saves were not overwritten.

The bounded offline planner surveys a16m grid within a256m corridor margin, uses
native AStar3D over grade-limited adjacent nodes, excludes lake/POI/other-site areas,
and verifies actual candidate corridors at2m stations including lateral support.
Invalid edges are removed and search retries at most32 times; no relaxed grade or
cut/fill fallback. Shortcut removal also requires full corridor survey and native
128m segment limits. Terrain and native path search own heavy queries; GDScript
coordinates offline planning. No route search runs during normal play. Seed42
uses2,474 graph nodes and six route points. Other seeds/routes are not yet qualified.

Native application verifies1,290 road surface probes with zero mismatches. The
35.49-second integrated creation check prepares the arterial before local streets,
places all12 buildings, walks the existing sidewalk and durably saves. The14.92-
second fresh-process check restores two public destinations and277 map segments.
The central marker explicitly says construction is unfinished; no nonexistent town
is advertised. Evidence: evidence/terrain_regional_connection.

Initial rendering exposed trees on new roads. Saved native region metadata now
builds a64m spatial index for vegetation clearance queries; tree and procedural
ground-cover publication filter against it, including subsequent stream-in/reload.
It uses a2m tree-root margin and0.3m ground-cover margin beyond road width, with
vertical separation to avoid suppressing unrelated levels. Native tests cover mask,
invalid margin and index rebuild on snapshot restore. Reopened runtime found zero
road-root overlaps among3,370 rendered trees. Hand-authored ground-cover objects
are not automatically removed. Root exclusion is not canopy or all-prop clearance.

Inspected ground/overview images show the forest road exists and is clear at the
reviewed position. Exposed scalloped banks still need landscape treatment. This is
not full visual acceptance: junction, complete vehicle traversal, turning comfort,
central-site construction and remaining roads/lakes/POIs remain mandatory next work.
Screenshots at60FPS do not establish sustained performance or thermal headroom.
The earlier legacy lake-persistence failures remain recorded and unresolved.

## Regional exclusion planning — 2026-10-20

Terrain-lot selection now reserves native lake catalog bounds plus 12 m shore
margins, the mine underground footprint plus 12 m, its entrance approach, and the
other four settlement planning footprints plus their transition margins. Descriptors
come from the same native world being surveyed. Missing metadata rejects planning;
these reservations do not publish nonexistent destinations or alter water behavior.
A conservative candidate envelope rejects overlaps before street solving; the final
actual earthworks AABB is checked again before acceptance. Existing generated saves
are unchanged. All seven seeds retain 12 lots. Six retain their prior offsets, including the
reviewed seed42; seed0 is relocated to avoid a reserved footprint.

The profile17 regression checks final earthworks against all ten reserved areas
and tests that probes inside each reservation are rejected. Native seed42 earthworks
still pass support, road, pavement and exact terrain persistence checks. Evidence:
evidence/terrain_region_reservations. This step adds no new visible world content;
the prior reviewed images still describe the unchanged chosen neighborhood.

These are reservations for existing native hints, not a finished regional planner.
When multiple settlements move, their actual occupied footprints must be reserved
transactionally, replacing the planning hints, before regional roads and POIs bake.
Route crossings/bridges and owned mine access need explicit planning. Continue full-
region integration; do not equate exclusions alone with a complete connected world.

## Lower-disturbance settlement siting — 2026-10-20

The offline planner now ranks feasible street locations before fitting buildings,
rather than returning the first passing location. Search stays bounded to625
candidates within288m of the original district hint, clipped to world bounds. The
score uses mean absolute road cut/fill, maximum cut/fill and a small displacement
penalty. All12 buildings, 2m fill/3m cut limits, frontage checks, pedestrian
clearances and existing native road grades remain mandatory. No runtime search.

For seed42, selected road mean cut/fill falls0.747m ->0.496m, maximum fill1.334m
->0.754m and maximum cut2.146m ->1.889m. The district moves168m east/288m south
of its original hint. Seven seeds pass; the regression explicitly compares42
against its previous passing site. Native application still uses210 edits and
checks2,608 foundation points plus road/pavement probes with no mismatches.
Terrain snapshot roundtrip is exact (1,733,208 bytes). Other seeds are checked for
validity, not claimed to improve over their previous locations without comparison.

The real-world33.33-second creation/walk/save check and7.27-second fresh-process
reopen passed without diagnostics. Inspected street/overview images show gentler
banks and reduced exposed cuts at the reviewed street. This is scoped visual
improvement, not acceptance of every roadside or the complete world. The launcher
now opens a distinct v2 copy of terrain_ranked_neighborhood_20261020. Its
--previous-review option retains the prior source/copy; no existing save was moved.
Evidence: evidence/terrain_ranked_neighborhood.

A tested retaining-wall approach was rejected after image inspection: large
concrete segments made the neighborhood look heavier. That implementation was
removed and never published as a review save. Its local trial images remain in
reports/retaining_wall_rejected. Prefer suitable terrain before adding structures
whose only purpose is hiding an unnecessarily poor site.

Next required integration: connect this terrain-fitting layout to the full region,
account for lake/mine/other-site exclusion footprints, generate the other settlements
and owned POIs, and finish public-space/entrance/vehicle review. Current generator17
still has only one developed neighborhood and no baked regional water/roads. Building
variety and middle-distance vegetation continuity remain visibly incomplete.

## Saved terrain-fitting neighborhood — 2026-10-20

A loadable development save now exists: terrain_fitted_neighborhood_20261020.
Play Terrain-Fitting Neighborhood.cmd opens a separate editable copy at the new
neighborhood; the prior full-region review and existing saves remain unchanged.
This is ONE developed neighborhood in profile17, not a completed replacement region.
Regional connections, other settlements, authored lake filling, landscaping/public
spaces, road-cut treatment, facade variety and broad traversal remain required.

NativeGeneratedRegion stores the actual baked public locations and sampled road
lines. Map/destinations use these persisted coordinates for17; they no longer infer
built streets or lakes from planning descriptors. Publication follows successful
terrain/building/paving completion. Old saves use an empty default component and
retain their existing legacy directory. The native format is bounded and validates
coordinates, labels, identity, duplicate IDs, truncation and exact payload length.

Integration exposed the existing63-provider archive ceiling. The bounded ceiling
is now127 providers plus terrain (128 sections), with unchanged total byte limits.
Old archives remain readable; new >64-section saves require this updated runtime.
Tests cover exact128-section roundtrip and129-section rejection, invalid metadata
transactionality, and full-world save/fresh-process restoration. The integrated
34.64-second check completed12 buildings and210 edits, walked the player on a
sloping sidewalk, and durably saved. Fresh-process reopen took9.13 seconds, with
one baked destination and272 road segments restored exactly. Both were diagnostic-
free. Street screenshot shows54 FPS: sustained60/headroom is NOT established.

Evidence: evidence/terrain_fitted_saved. Images inspected: sidewalks follow grade,
but exposed raw cuts and repeated facades still prevent world-quality acceptance.
A broader legacy world_persistence check also failed lake shutdown-drain and ID
reuse assertions (retained log). Its failure is unresolved; do not claim the whole
persistence suite passed. It is outside this no-water-work milestone and must be
triaged before comprehensive persistence acceptance. No water behavior was changed.

## Terrain-supported pedestrian paving — 2026-10-20

The new terrain-fitting neighborhood now reserves pedestrian corridors before
placing buildings. Residential carriageways are 6m wide, with1.5m walkways on each
side and an additional surveyed1m terrain support margin. Native soil beds precede
asphalt so the final surface keeps its road material. Paving uses one registered
shared concrete box mesh, existing concrete texture and NativeStaticBatch storage/
rendering. Terrain supplies collision; there are no added per-slab collision bodies
or runtime GDScript placement loop. The visual layer sits15mm above its support.

Planning considers49 local positions per plot and169 bounded district candidates,
with four permutations of the same12 building assets. It never silently drops an
unfitting building or increases cut/fill allowances. All seven seeds locate12 plots
and entrances with pedestrian clearance. Seed42 now moves120m south. Planning-only
checks take about10 seconds; they are offline and not runtime performance evidence.

The native seed42 check applies210 sections, verifies2,608 building support points,
checks road interiors and pavement surface probes, and roundtrips terrain bytes.
Pavement originally intersected terrain at the grading edge; the corrected road/
walkway widths and support margin remove those mismatches. The31.54-second real-world
visual check passes without diagnostics, restores exact paving model snapshots, and
walks the actual player about5m along a sloping pavement without jumping/flying.
This short walk is not coverage of every sidewalk/crossing/entrance.

Inspected street/overview evidence: docs/evidence/terrain_lot_paving. Paving follows
the street grade, but road cuts remain visually exposed, the repeated building layout
is not accepted, junction-crossing continuity needs more walking, and vegetation
residency/coverage varies between captures and remains unqualified. This is still a
temporary neighborhood check, not the new full-region review save. Public areas,
parking, regional road connections, baked map/destination metadata, exclusions and
fresh-process full-world restore remain mandatory before promotion. Continue these
integration tasks; do not call the world foundation complete.

## Native earthworks and rendered neighborhood — 2026-10-20

Generator17 is an immutable ungraded regional landscape: the natural mountain/lake
field remains, but automatic regional road/settlement grading and asphalt are absent.
It is for baking terrain-fitting development as ordinary saved edits. IDs1–16 are
unchanged. It is NOT selected by the public review launcher or preparation default.
Its legacy site/road descriptors are planning hints, not built roads or accepted
settlement locations; map/destination integration must use the eventual baked plan.

Terrain-lot earthworks now run through the normal asynchronous site-preparation
path. Curved sections preserve selected material/shoulder values. Seed42 prepares
136 sections and places all 12 furnished buildings in the real world scene. Native
checks cover 2,608 foundation support samples, road surfaces within +/-0.5m of their
planned height, and an exact native terrain snapshot roundtrip. The street test
initially found ten bad samples from overlapping sloped end caps. Continuous cubic
profiles, shared level junction footprints and painting roads after entrances fix
those failures. Cubic sections reserve their 1.5x peak derivative within 12% grade.
All seven seed planning checks still pass; native edited-surface checks cover seed42.
Existing no-op preparation and graded-bed persistence checks also pass.

The clean 1920x1080 world capture took26.33 seconds, with no engine diagnostics.
Inspected overview/street images in docs/evidence/terrain_lot_native show actual
buildings and sloped streets on preserved natural ground. The first capture caught
a duplicate resource registration in the test harness; registration was corrected
and the check rerun cleanly. The final images are NOT final-quality acceptance:
road cuts remain exposed, layouts repeat, sidewalks/common areas/parking are absent,
and surrounding vegetation/far-field transitions still need review. Captured60FPS
is not sustained-performance evidence. No human review save was replaced.

Required next: integrate this plan into full region preparation with regional road
connections, mapped baked geometry/destinations, water/mine/site exclusions,
terrain-fitted sidewalks/common areas/parking and saved attachments; assess shoulders
and all edited footprint displacement; walk and drive entrances/junctions; verify
full-world fresh-process restore, then promote a new review copy. The current raw
profile is not a drop-in replacement for existing level district recipes.

## Terrain-fitted planning implementation — 2026-10-20

Added offline terrain_lot_planner.gd, not yet wired into world preparation. It
surveys all occupied foundation cells against native undeveloped terrain, searches
25 placements per frontage, chooses integer grades within 2 m fill / 3 m cut,
reserves building/street clearance, and rejects missing plots explicitly. Streets
have shared elevation vertices and a bounded interval propagation solve for 12%
grade. Width and interior probes reject cut/fill violations. Entrance paths connect
each building to its actual street grade, with 25% maximum slope and raw-terrain
cut/fill checks. A bounded 81-location search relocates the whole neighborhood when
its original site cannot fit; it never increases the terrain-change allowances.

Seven seeds now find all 12 plots with street/entrance plans, in 2–24 candidate
locations. Seed42 requires a 96 m southward relocation. The independent check uses
additional street sampling locations and rechecks all final foundation elevations.
The complete check takes under five seconds headless. Evidence is in
 docs/evidence/terrain_lot_planner. This is engineering evidence of prospective
plans, not visual, collision, earthworks-edit or integrated world acceptance.

Still required before replacing the current world: versioned native unflattened
settlement field; regenerate regional road endpoint/grade at the chosen site;
lake/mine/existing-site clearance; terrain-fitting sidewalks, common furniture and
parking; complete foundation and shoulder edit bounds; avoid entrance-road overlap
with neighboring buildings; apply/validate plans with native terrain edits; save/reopen,
render and walk the real generated location. Do not publish this helper as a finished
world or switch the launcher until those dependencies have been integrated.
Keep current generator IDs and player saves unchanged. Continue settlement work.

## Raw terrain earthworks rejection — 2026-10-20

The previous lot checks sampled already-flattened generator terrain. They verify
local authoring correctness, NOT the world-building cut/fill standard. Native
command 37 now reports paired undeveloped/developed heights in bounded batches of
256, without changing world state. Undeveloped retains natural mountains and basins
but omits regional settlement/road grading. Runtime height calls default to their
existing behavior; generator IDs and saves are unchanged.

A 4 m grid inside all five site radii across seven seeds rejects all 35 generated
pads against 2 m fill / 3 m cut limits. Seed 42 north: 10.413 m fill, 2.719 m cut;
central: 12.417 m fill, 10.956 m cut. Sampling is a lower bound on worst displacement,
not an exhaustive surface proof. This is enough to reject these layouts. Source
surveys in docs/evidence/regional_earthworks/survey.json preserve every result.
The --enforce-quality check intentionally exits 1 (35 violations, zero protocol
failures). Do not interpret the default audit's exit 0 as world-quality acceptance.
Existing generator-15 corridor checks still pass after the read-only height API change.

Required next implementation: a new immutable generator profile that retains raw
land between individual building/street footprints; site planning must choose
per-lot grades against raw terrain, route streets between those grades, and relocate
or omit unsuitable lots before any edits. Existing level sidewalk/common-area/
parking recipes must follow the same grades. Do not simply disable broad pads while
leaving those dependent plans level, enlarge plateaus, or relax the earthwork limits.
Then regenerate and inspect integrated ground/overview views and walk entrances.
Current v18 remains a development review; no visual fix is claimed for this audit.

## Surveyed regional locations — 2026-10-20

Generator 16 surveys 45 candidate locations for each outer settlement against raw
terrain relief and lake clearance. Roads retain cardinal approaches into authored
streets while following terrain-cost corridors through the countryside. Existing
generator IDs and saves remain unchanged. This does not enforce a complete cut/fill
budget: generated settlement plateaus and regular internal layouts remain rejected
for final world quality.

Seven-seed route and lot checks pass. All 28 roads bend; maximum grade is 0.120001,
and maximum centerline surface error is 0.091 m. Full seed-42 generation and fresh
process restoration passed (reports/combined_preparation/20261020T171213014996Z).
The 26.85-second integrated visual capture passed without engine diagnostics.
Inspected ground and neighborhood views show forested road travel and the shifted
northern settlement, but also repeated buildings and overly smooth surroundings.
The ground capture reads 46 FPS: these images do not establish sustained 60 FPS.
All-route vehicle traversal, shoulder earthworks, streaming cutoffs and thermal
headroom remain unqualified.

Play Regional World Review.cmd now opens a separate editable v18 copy of
sited_region_42_20261020, generator 16. Preparation uses --layout districts --natural
--seed 42. Next content priority: settlement layout/terrain integration and purposeful
location variety, not another cache or reload optimization pass.

## Generated terrain-cost road corridors — 2026-10-20

Generator15 replaces straight regional road centerlines with bounded offline corridor
searches (25 stations, nine lateral choices per station). Terrain-height and grade
costs choose routes; smoothing reduces abrupt bends, and vertical grades are limited
to12%. Existing settlement transition bands have fixed level approaches. Native
surface/material evaluation and the map share the exact route points through command36.
Height queries reject distant corridors and examine at most five local segments per
road; no runtime pathfinding or per-road scene nodes. Generator IDs1–14 remain intact.

Seven-seed native checks pass: exact route reconstruction after save/reload, fixed
junction endpoints, maximum measured grade0.120001, centerline terrain deviation
0.0711m or less.26 of28 tested roads deviate meaningfully from their straight chords.
The initial check caught settlement blending lifting sloping approaches (up to8.74m);
fixed transition bands corrected it. An exact endpoint rounding discrepancy was also
corrected before publishing. Seven-seed lot-fit checks pass.

Full seed42 district generation and fresh-process reopen passed, publishing the
separate slot `routed_region_42_20261020`. Inspected1920x1080 overview, ground and map
images show a woodland road bend and matching map line. The map capture occurred while
water/block/object overlays were still surveying; it only verifies road depiction.
A continuous on-foot walk through three northern road segments passes with actual
player movement and collision. No teleport occurs between those route waypoints.

World quality remains incomplete: overall topology is still a five-site hub with
four spokes; settlement clusters are regular, shoulders require broader visual review,
and all-route vehicle travel/turning plus sustained performance remain unqualified.
Terrain-cost selection is not an enforcement of the ordinary-site2m fill/3m cut budget
for every road shoulder. These limits must be measured/reviewed before road acceptance.
The next world-design task is the regional location/settlement arrangement; do not
mistake this bend correction for complete natural-world generation. Evidence:
`evidence/routed_region`.

## Natural-region generation 14 — 2026-10-20

A separate immutable generator profile changes mountains from four smooth bumps to
warped, ridged landforms and introduces irregular lake boundaries inside existing
water catalog limits. It retains the accepted static water implementation. Native
woodland distribution now uses a coherent multi-scale field across all quadrants
for generator14, instead of the legacy southwest-only mask. The 36 candidates per
owner, stable IDs, resident limits and existing tree assets/LOD remain. Earlier
generators retain their original terrain and tree distribution.

The first rendered review exposed submerged trees: rendered roots sit 20 cm below
ground, while the water probe reached only 8 cm above them. Tree exclusion now probes
the supported ground surface; final lake views no longer show those submerged roots.
Ground-cover shelter queries use the same new tree field.

Full district generation and fresh-process restoration passed for seed42, slot
`natural_region_42_20261020`. Seven-seed northern lot fits pass. Native woodland
checks show deterministic candidates in all four quadrants, clearings and wooded
owners, bounded to36 candidates each. Legacy scatter byte-compatibility checks pass
(576 byte checks, 72 legacy cases). Native debug/release addons built using pinned
Zig/prebuilt godot-cpp. Final graphical inspection completed at1920x1080 fullscreen.

Inspected lake, shoreline and mountain images show broader woodland coverage and
less regular landforms. This is NOT full natural-world acceptance. Lake terrain still
has a basin-like rim, roads remain four straight spokes, settlement ground/layouts
remain too regular, and distant forest cutoff is visible from elevated views. Those
are required subsequent generation/representation work. Captures use a short settling
period; they do not qualify full residency, travel stability, sustained60FPS or older
laptop thermals. Next priority: terrain-following road corridors with shared map
geometry, followed by settlement clusters fitted to those corridors. Do not return
to loading micro-optimization as the main milestone.

## Generated village shop — 2026-10-20

The northern lot-four recipe now generates a village general store instead of a
second mine workshop. Its pitched timber roof changes the skyline; customer counters,
rear shelving and two storage chests use existing native block/model collections.
The other workshop remains. This is offline recipe work, with no new runtime processor.

Full seed-42 district generation and fresh-process reopening passed and published
`foundation_village_shop_42_20261020`. Existing saves remain intact. Lot-fit tests pass
seven seeds; the new prefab preserves its entrance, central aisle, rear-store passage
and exact resource save/reload. One initial fixture incorrectly sent attached models
to the blocks-only placement API; corrected fixture separates geometry validation
from attachment persistence, while the full-world test uses compound publication.

Inspected integrated exterior/interior screenshots at 1920x1080 show the new roof,
connected neighborhood streets, counters and open rear passage. Interior remains
sparsely furnished and needs stronger shop identity; no trade system is implied.
World quality remains unaccepted: repeated tower facades, broader landscape/arrival
quality, full connected exploration and multi-seed visual review remain unfinished.
Screenshots are visual evidence, not a frame-time or thermal qualification. Evidence:
`evidence/village_shop_world`. Next work stays on generated place quality and connected
exploration, not additional reload optimization.

## Native collection retirement; optimization stopping point — 2026-10-20

Native transient vegetation collections now detach once and retire in bounded record
steps, including members of large nested groups. New rendering waits for old pages;
reused placement IDs remain independent. Native and ground-cover regressions pass.
The integrated readonly 1920x1080 reload passed: initiation 5.903 ms, 33 preparation
frames, largest preparation slice 2.530 ms, largest restoration slice 3.289 ms.
These are scoped observations, not hard timing or long-run thermal guarantees.
Evidence: `evidence/transient_collection_retirement`.

**Direction correction:** this work did not generate new world content. Stop further
reload optimization now. The next deliverable is visible improvement to the integrated
generated region, reviewed against WORLD_BUILDING_STANDARD.md: terrain-fitting varied
settlements, connected roads and purposeful explorable locations. Existing outstanding
performance, storage and endurance requirements remain open; test them alongside world
changes rather than making further micro-optimization the next content milestone.

## Reload preparation barrier for ground cover — 2026-10-20

The terrain facade now supports ordered cooperative reload-preparation jobs. The
existing reload signal starts lightweight preparation; its frame steps run while the
world is unavailable. Component restoration cannot start until preparation finishes,
and begins on a subsequent frame to avoid combining two preparation/restoration slices.
A repeated reload cannot interrupt either phase. Failed preparation blocks save
publication and world readiness; shutdown during preparation also protects the save.

Ground cover uses this path: old batches hide immediately, native species collections
are cleared incrementally, and resident interaction-cell records are retired between
budget checks. Reply callbacks ignore stale responses while reset is active. Generator
work is suspended until completion. The synchronous reset API remains for direct use
and compatibility. Saved vegetation edits, assets, density and LOD settings are unchanged.

Tests verify ordered preparation before restoration, failure termination with writes
blocked, immediate vegetation hiding, staged completion and exact vegetation regeneration.
The integrated readonly regional reload at 1920x1080 fullscreen passed with **6.171 ms**
initiation, **8 preparation frames** and **5 component-restoration frames**. Largest
preparation slice was **12.056 ms**; largest restoration slice was **3.217 ms**. Water
interaction/quantities, retirement drainage and map-cache reuse passed. Canonical save
SHA-256 unchanged. Evidence: `evidence/reload_preparation_budget`.

**Not a hard timing guarantee:** an individual native collection clear is still atomic,
so preparation can exceed the configured 1 ms cooperative budget. The 12.056 ms maximum
needs further investigation before claiming ample headroom on older hardware. The
world remains gated during these operations; no partial runtime state is exposed.
Repeated reload/backlog limits and the broader generator/design/storage/travel/gameplay
qualification remain open.

## Component restoration now yields between providers — 2026-10-20

Startup and reload no longer execute all addon restoration in one uninterrupted
scene-thread call. The terrain facade holds the loaded result, and the persistence
coordinator restores providers in registration order with a configurable 1000-us
cooperative budget. World readiness, initialization and snapshot-restored notification
are published only after every provider finishes. Prepared native data remains owned
through the barrier. Legacy synchronous restoration remains available.

Captures during partial or failed restoration return an invalid epoch with no sections.
A second reload is rejected while restoration is pending. Shutdown during this phase
blocks snapshot writes before the backend captures shutdown state, preserving the
previous canonical save. Missing/failed provider callbacks mark restoration failed.

Targeted tests cover ordered yielding, no repeated provider calls, failure handling,
partial/failed capture rejection, publication gating, repeat-reload rejection and
shutdown protection. The integrated readonly regional reload restored components over
**8 frames**, with largest restoration slice **8.307 ms** (structures alone: 8.215 ms).
Water targeting/quantities, retirement cleanup and map-cache reuse passed. A separate
fresh-process full checkpoint comparison matched settlement blocks, all furnishings,
roads, residents and player position. Canonical save SHA-256 unchanged. Evidence:
`evidence/component_restore_budget`.

**Still open:** provider calls are atomic; this budget cannot preempt a slow provider.
Reload initiation remains synchronous and variable: this run measured 30.649 ms, with
23.510 ms in ground-cover reset. Do not present the component barrier as proof of
hitch-free world loading or sustained 60 FPS. Further lifecycle qualification must
include reset handlers, individual heavy providers and repeated loading/backlog limits,
alongside the broader generation, settlement, storage and gameplay gates below.

## Terrain reload payload retirement is budgeted — 2026-10-20

Profiling separated immediate terrain deactivation from releasing retained CPU mesh
arrays/collision dictionaries. In the baseline, record release took **7.386 ms** of
**8.124 ms** terrain retirement. Reload now retains the detached tile, staging and
preparation payloads in the existing retirement queue before clearing active ownership.
Old nodes are still hidden and collision-disabled immediately. Detached dictionaries
are released between entries under the same per-frame budget as old scene nodes;
shutdown also clears any outstanding payloads.

The readonly integrated regional-world check at 1920x1080 fullscreen passed: old
terrain roots were hidden immediately, populated reload completed, all retired nodes
and payloads drained, water quantities/targeting survived, and map cache reuse remained
correct. Terrain retirement measured **1.509 ms**, down from 8.124 ms. Largest observed
retirement slice was **2.939 ms**: this is cooperative scheduling, not a preemptive
hard bound on freeing an individual entry. Evidence: `evidence/reload_terrain_payloads`.

**Remaining qualification:** total reload initiation was 19.829 ms and result processing
25.840 ms in this run; other stages varied upward (including ground-cover cleanup and
component restoration). Do not claim an overall 60 FPS reload guarantee from the
terrain improvement. Larger payloads, accumulated retirement backlog, repeated travel
and variable component-restoration costs remain relevant to the wider loading budget.
No save format, terrain generation, density, vegetation amount or gameplay rules changed.

## Native whole-collection vegetation reset — 2026-10-20

Reload initiation is now instrumented separately for handlers, ground cover, trees,
terrain retirement and backend submission. The initial check measured 11.060 ms in
ground-cover reset: it removed each cell/species separately, repeatedly rebuilding
the same native render groups. Ground cover now clears each species collection once
through `NativeStaticBatch.clear_instances`, then clears interaction cells and
coordinator metadata. Meshes, materials, LOD/shadow settings and saved removal edits
are retained. No vegetation density reduction is involved.

Native clearing releases complete pages without repairing per-item indices that are
all being discarded, clears collision/render indices and appearance records, and
publishes one mutation. It refuses protected objects, paging ownership and active
region transfers. Empty clearing is idempotent. Native tests verify protected-state
rejection without partial changes, complete render accounting, no leftover page nodes,
exact revision behavior and repopulation using the original asset/IDs. Existing
ground-cover streaming tests pass, including deterministic regeneration, reverse
responses, failed-wave recovery and reset cleanup.

At 1920x1080 fullscreen, final integrated reload passed with ground cover at
**6.475 ms**, down from **11.060 ms**. Reload initiation measured **21.328 ms**;
an intermediate run was 17.352 ms, illustrating that total reload remains variable.
Final terrain retirement was **9.940 ms**, tree cleanup 2.433 ms and result restoration
13.033 ms. Water interaction/quantities, component restoration, retirement cleanup and
map cache reuse still pass. Debug/release structures binaries rebuilt; canonical save
SHA-256 unchanged. Evidence: `evidence/reload_bulk_cover`.

**Not closed:** the whole reload path is not yet within a 16.67 ms frame budget.
Terrain retirement and remaining ground-cover metadata/native destruction are
synchronous; they need bounded lifecycle work if larger worlds grow those costs.
These measurements do not qualify city-scale population or sustained travel. The
wider generator/design/storage/streaming gates below remain active.

## Populated-world reload retirement — 2026-10-20

A new integrated `world_reload_foundation.gd` check loads the saved regional world,
reloads it in the same process, and checks component restoration, water quantity and
identity, worker cleanup, republished water interaction targets, and cached map reuse.
It runs readonly at 1920x1080 fullscreen with vegetation, actors and vehicle fleet.

The initial populated reload exposed 25.441 ms in water restoration (34.997 ms total
reload-result processing). Installing the prepared store still discarded old native
regions and mesh/query buffers on the scene thread. The handoff now transfers those
retired containers, including frozen snapshot buffers, to its private store. A pool
worker destroys that state; the addon retains the handoff until task completion and
joins outstanding retirement tasks at shutdown. Live state remains on the scene
thread. Consumed/retired handoffs cannot be installed again.

Final measured water restoration: **3.649 ms**, including 3.555 ms clearing scene
references and **12 microseconds** native installation. Total reload-result processing:
**14.149 ms**. Water surface targeting republishes at the same location within 1 mm;
water quantities and content identity remain equal. All component maps complete and
the water map reuses its certified cache without source scans. Native ownership tests
pass; debug/release binaries rebuilt. Canonical save SHA-256 unchanged. Evidence:
`evidence/world_reload_retirement`.

**Next unresolved measured gate:** initiating reload itself still takes **23.582 ms**
(29.847 ms in the initial run), before the worker loads the snapshot. Terrain retirement
and vegetation reload handlers must be profiled separately before changing them. Scene
water-reference retirement is still synchronous (~3.6 ms here); larger saves and longer
runs are not qualified. This is not evidence of hitch-free reloads or sustained 60 FPS.
The wider generator, settlement, storage-capacity and streaming gates remain open.

## Water startup decoding moved off the scene thread — 2026-10-20

The existing loading worker now validates and decodes the complete native water
store, constructs its pending mesh/request queues, and extracts the validated lake
catalog. A single-use prepared object transfers those containers into the live store;
the scene no longer parses the full water packet twice. Serialized formats and static
bucket gameplay are unchanged. Synchronous restore remains supported. Prepared state
cannot be consumed twice; invalid input cannot replace live state.

The same saved regional world at 1920x1080 fullscreen reopened successfully. Startup
receive measured **12.561 ms**, including **0.069 ms** for the water component, compared
with the preceding 215–248 ms startup receive measurements. SHA-256 preparation remained
on the worker (126400 microseconds, zero scene-thread hash time). This is a measured
startup improvement on the current laptop, not a sustained frame-rate guarantee.
All four map layers reused their caches without initial source/visibility scans.
The integrated water test removed and restored the full world water store through a
worker-prepared handoff: all serialized water/contact bytes and map pixels matched.
The canonical world file SHA-256 remained unchanged. Debug/release DLLs rebuilt using
the existing prebuilt SDK. Evidence: `evidence/water_worker_restore`.

Still open: destruction of an already-populated old store and retirement of existing
render resources on an in-session reload have not been separately bounded. Decoding
still consumes worker time and temporarily retains the incoming decoded state alongside
any existing state. This work does not qualify large-world capacity, streaming tails,
city gameplay or terrain-fitting world design. Those wider gates below remain active.

## Block and water map caches now skip initial source scans — 2026-10-20

Both layers now use certified loaded-state identities before collecting geometry.
Block identities survive exact paging and are cleared by authored cell replacement,
resident-region replacement, combined prefab placement and unverified index changes.
Snapshot/storage/bootstrap validation installs identities before publication. Exact
collection transforms remain part of the cache key. Region metadata is captured only
after an early-cache miss. Publishing any overlay now releases its source resources,
including a checkpoint lease if a shortcut bypasses normal source completion.

Water snapshot restoration installs a content identity. Any existing snapshot
invalidation clears it conservatively, including water/contact changes. World load
prepares the content hash on the existing terrain loading worker. An immutable native
packet binds the hash to its exact bytes; main-thread restoration still validates
and decodes that packet before using its identity. The component persistence layer
supports optional native preparation without changing serialized save sections or
introducing an extra worker. Other providers keep their existing restore path.

An initial implementation added approximately 108 ms of hashing on the scene thread.
This regression was measured and corrected before committing: the final integrated
prepared-world check recorded 133845 microseconds on the worker and **zero scene-thread
hash time**. Native tests cover immutable packet ownership, invalid payload rejection
and identical prepared/ordinary identities. Direct synchronous restore remains a
synchronous compatibility API; world startup/reload use the prepared path.

At 1920x1080 fullscreen, fresh-process block cache lookup required zero source queries,
zero archived reads and zero visibility calls. Water likewise required zero initial
source queries and visibility calls. Temporary block placement/restoration and water
removal/restoration still changed/reproduced the expected pixels; stale certified
caches were not reused after edits. Completed block maps retain no source request or
checkpoint lease. Preparation reopened all four layers from caches with no block/model
archive reads, no water source calls and no visibility calls. Model identity shortcut
continues to apply. Canonical world SHA-256 remains unchanged. Structures and water
debug/release DLLs rebuilt. Evidence: `evidence/map_early_identity`.

**Still unfinished:** edited states can trigger a full overlay resurvey; these tests
still read 44 block regions across two edited states and scan water after removal.
Certificates are not yet refreshed on live saves, and equivalent snapshot/bootstrap
encodings can produce separate valid caches. Fine-detail maps, cross-layer height
ordering and large-world capacity/endurance remain open. Startup receive still took
about 215–248 ms in final checks, largely in water restoration; removing the hashing
regression does not resolve that existing loading cost. Do not treat the current
map milestones as whole-world performance or game-ready acceptance. Continue from
these measured loading/update limits while preserving the wider foundation gates.

## Certified model-map cache skips archive scanning — 2026-10-20

Validated full model snapshots and bootstrap metadata now install a native map
identity derived from their verified checksum. Exact unload/readmission, including
incremental transfer and cancelled transfer rollback, preserve it. Authoring changes,
asset reconfiguration and combined prefab transactions clear it. The certificate is
installed before publication, so synchronous authoring observers cannot leave an
incorrect certificate behind. No caller-facing certification setter was added.

The model overlay checks this identity before surveying any source geometry. Cache
identity includes exact binary collection transforms and prototype bounds alongside
the certified terrain identity and existing renderer version. Unchanged logical
content also preserves its runtime stamp across paging, avoiding unnecessary map
clears and cache reads. In-place mesh-bound changes invalidate the key even without
a collection edit signal. Edited/uncertified content uses the existing full survey
and content-hash path; it cannot use the saved-world shortcut.

Verification: snapshot and metadata certification, direct/incremental paging,
rollback, authoring removal/placement, prefab transactions, prototype mutation and
exact transform invalidation pass. In a fresh process opening the actual world at
1920x1080 fullscreen, the initial cached model map required **zero source calls,
zero archived model reads and zero visibility queries**. The subsequent temporary
placement and removal still refreshed/restored the correct pixels, and unsaved
changes could not reuse the old certificate. Those two edited states still read
324 archived regions in total; this is not an incremental-edit optimization.
The preparation/reopen gate passed with the canonical world checksum unchanged.
Debug/release structures DLLs rebuilt. Evidence: `evidence/model_map_identity`.

**Remaining:** block and water map caches still scan their sources (preparation
recorded 22 block archive reads and 506 water source calls). Apply safe early identity
lookup there next. Model certificates currently distinguish full-snapshot and
metadata bootstrap encodings, so different loading representations can create
separate valid caches. A save after authoring does not yet recertify the live model
collections; reopening a verified snapshot does. Local edits still trigger full
uncertified surveys. Fine map detail, cross-layer height ordering, capacity and
large-world/endurance qualification remain unfinished. These cache checks do not
resolve the separately recorded startup hitches or prove sustained 60 FPS.

## Model coverage integrated into the playable map — 2026-10-20

The M-map now draws a lilac model-object layer, using the same sparse native raster,
terrain-visibility worker, checksum cache and publication controller as block/water
cartography. This completes the source-to-live-map integration described below.
The region archive worker decodes model packets into survey objects; gameplay
paging cannot consume their dedicated completion channel. Pending, active and
completed cancellation release the correct model byte reservation and asset-specific
checkpoint reference. One archive request/decoded region is held per survey.

Native projection emits at most 256 samples per step, with continuation even for a
large model. It applies the captured collection transform and clips to map bounds.
Footprints under 4 square metres are omitted at this regional scale; larger objects
use conservative transformed bounding rectangles, not exact silhouettes. Terrain
above suppresses coverage. The 512-square layer is drawn below the block layer so
furnishings do not paint over buildings. These are regional navigation marks, not
an indoor map. Shared mesh bounds and collection transforms participate in runtime
invalidation. The content cache has its own namespace/folder, with 16 entries.

Verification: native projection continuation, transformed height, clipping and small
prop filtering pass. Archive checks cover model survey isolation from both gameplay
channels, worker decode and full reservation release on cancellation. In the actual
1920x1080 fullscreen saved world, model placement changed pixels, removal restored
identical pixels, unchanged reopening reused the layer, and closing an outstanding
survey released its request and lease. All model collections retained their original
storage/residency. The three-state run read 486 archived regions, made four visibility
calls (maximum 0.8163 ms), and wrote two caches. Fresh-process repeat hit all three
states with zero visibility calls. Before/edited images were inspected; the large
placed model appears as a readable lilac mark. Current small furnishings mostly fall
below the regional footprint threshold.

Preparation now requires the model map cached before publication; the saved-world
reopen gate passed with all four map layers cached. The canonical world root SHA-256
remains 872531c6141123460ec06132ffbf1ba2c75de5d0089d420f75220d625602717a.
Debug/release structures and world-runtime DLLs rebuilt using the pinned SDK.
Evidence: `evidence/model_map_integration`.

**Remaining map efficiency work:** content-key computation still scans source records
and reads archived model regions before a cache hit. Replace that repeated work with
validated region/asset identities, retaining exact invalidation for unsaved edits,
prototype changes and collection transforms. Local overlay updates, fine-detail
coverage, ordering by surface height across layers, capacity and large-world
qualification remain open. Current visibility tests concern terrain occlusion, not
exact mutual model/block occlusion. The integrated run also logged a startup receive
hitch around 258 ms; screenshots at 60 FPS are not sustained-performance proof.
The broader world foundation and world-art acceptance remain incomplete.

## Model cartography source verified against the generated world — 2026-10-20

NativeStaticBatch now exposes a revision-guarded survey index for resident and
archived model regions, captured collection transform and mesh bounds. A query
returns at most 32 transformed model bounds, using stable ID continuation rather
than rescanning records. In-flight region transfers explicitly report not ready;
unloaded regions and stale revisions are explicit. Unconfigured collections are
not ready. Metadata capture remains bounded by existing collection limits, not a
per-frame operation.

NativeModelMapRegion verifies the existing packet checksum, internal format and
asset identity, and produces identical bounds without admitting models to gameplay.
It is worker-owned and uses the existing model archive format. Bounds are local to
the collection and conservative axis-aligned extents after placement rotation and
scale, not exact mesh silhouettes. Consumers must also invalidate on prototype
bounds/collection-transform changes; edits to a shared mesh resource in place do
not necessarily advance the collection revision.

Native tests cover 70 rotated/scaled records, bounded continuation, resident/archive
equivalence, unloading, stale revisions, corruption, wrong asset identity and
retirement-in-progress. The actual generated world at 1920x1080 fullscreen yielded
995 models across 162 archived and 64 resident regions, with a maximum measured
batch query of 80 microseconds. Collection storage/residency and revisions remained
unchanged. Test reads used checkpoint leases and exact model tickets; archived
packet decoding ran on a worker. Debug and release DLLs rebuilt with pinned SDK.
Evidence: `evidence/model_map_source`.

**Next required work, not complete:** integrate model bounds with the live map's
native reduction, terrain occlusion and derived cache. Include transformed footprint
coverage and a sensible minimum map size so tiny furnishings do not swamp buildings.
Use the existing archive worker rather than one new thread per region in production.
Then verify actual placement/removal, distant archived coverage, cache reopening,
map closure/cancellation and visual readability. The test currently verifies the
source only; models are not yet drawn by the playable M-map. This is continuation
of the same map task, not acceptance or deferral of its unfinished integration.

## Building coverage integrated into the playable world map — 2026-10-20

This supersedes the source-only limitation below. The M-map now draws constructed
block coverage from both resident and archived regions. A dedicated archive worker
completion channel decodes one checksum-bound region at a time without admitting
it to gameplay residency or constructing meshes/collision. Closing an incomplete
map cancels its request and releases its checkpoint lease; normal paging cannot
consume its replies. Archive cancellation accounting now includes queued requests
cancelled before worker execution.

Water and blocks share a native sparse regional raster and bounded survey
orchestration. Blocks use 512-square coverage (approximately 3.9 metres per pixel),
with terrain occlusion in batches of 16 samples. The raster admits up to 262144
subcell samples and fails explicitly at capacity. Source calls yield cooperatively
after about 1 ms; allocation growth and full pixel publication are not yet qualified
at the maximum capacity. Runtime drawing adds one building texture draw.

Derived block caches are checksum validated, keyed by certified terrain identity
and deterministic block-source content, and limited to 16 entries (about 16 MiB).
Cache hits avoid visibility jobs but still scan/read source data to establish its
identity. Preparation now requires the building layer to be ready and cached.
No authoritative world format changed; tests used a read-only snapshot.

Verification: native archive isolation/cancellation, sparse raster and 256/512 cache
checks passed. In the actual 1920x1080 fullscreen world, archived coverage did not
change block residency; a temporary 144-block platform changed map pixels and
restoring the original region reproduced the original pixels. Fresh-process tests
hit all three block state caches with zero visibility queries. Water regression
also passed with zero visibility queries. The prepared-world reopen passed with
22 archived block reads, a cache hit and zero block visibility queries. Before,
edited and distant-neighborhood screenshots were inspected: useful regional
coverage, not exact building outlines. Evidence: `evidence/building_map_integration`.

**Still open:** model-only structures, finer detail, local incremental overlay
updates, avoiding full source traversal on cache hits, and large-city/capacity
qualification. A startup receive hitch reached about 197 ms in this run; the edited
map capture showed 37 FPS. These checks do not certify steady 60 FPS, old-laptop
thermal behavior, world-art acceptance or a game-ready foundation. The generator,
location variety, complete travel/interior coverage, storage endurance and broader
runtime limits listed in this document remain required work.

## Building-map source includes unloaded world regions — 2026-10-20

Native block cartography now exposes a metadata index covering both resident
chunks and checksum-only unloaded regions. The index carries a mutation revision
and world transform; a live region query rejects a stale revision or explicitly
reports unloaded data instead of treating it as empty. The index is a bounded
metadata capture (existing resident/unloaded store limits), intended for survey
start/invalidation, not every frame.

Each column query visits at most one occupied 16-cube chunk and returns no more
than 256 local-space samples; empty chunk positions are skipped within the
64-chunk region bound. Samples use the highest occupied cell in each chunk column
and the actual shape height at its centre, including slabs, stairs and slopes.
These are cartographic samples, not exact silhouettes or already occlusion-tested
building footprints.

NativeBlockMapRegion decodes one existing checksum-bound archive packet off the
scene thread and exposes the same bounded queries. It neither admits the region
to gameplay storage nor builds rendering/collision. No new authoritative save
format is introduced. Existing archive checkpoint leases retain the requested
versions while a worker reads them.

Verification: signed coordinates, highest columns, cube/slab/stair/slope heights,
resident/archive equivalence, stale revisions, explicit unloaded state and corrupt
packets pass. The actual saved world survey included 22 unloaded and 6 resident
regions, yielding 11096 column samples; maximum measured query was 49 microseconds.
Block storage/residency statistics and mutation revision remained unchanged.
Debug/release structures DLLs rebuilt against the pinned SDK. Evidence:
`evidence/building_map_source`.

**Not yet complete:** this source is not yet drawn on the M-map. Native reduction,
terrain occlusion, cached publication and map invalidation still need integration.
Free-standing model-only structures are not covered by block columns. Existing
building-footprint/finer-map and broader foundation gates remain open. No final
visual or large-city performance acceptance follows from the source checks.

## Actual water integrated into the M-map — 2026-10-20

The playable map now draws a separate native-reduced live-water overlay instead
of painting generated basin circles into terrain. Base survey version 3 invalidates
old blue terrain caches. Actual water removal clears blue coverage; snapshot
restoration reproduces identical coverage. Native reduction keeps the highest
sample per 3.90625 m subcell and filters it against actual terrain above, then
reduces 2x2 coverage to the 256-square map. This is approximate regional coverage,
not exact shoreline geometry. Rendering uses one additional texture draw.

Source orchestration admits at most four four-region calls per frame and yields
after approximately 1 ms. Each visibility job has at most 16 points on the ordered
terrain worker. World epoch, terrain revision, water revision and store identity
invalidate work; stale replies cannot publish. Native raster working storage is
bounded (under 5 MiB excluding Godot images/textures). Completed runtime maps are
reused while these identities remain unchanged; closed maps submit no new work.

The water layer has its own checksum-validated, content-keyed derived cache,
limited to 64 entries (about 16 MiB). Its identity combines certified terrain state
and native compatibility, a water-map version, and the deterministic source-point
hash. Unsaved water cannot overwrite the terrain map cache. Unsaved terrain is
surveyed but does not acquire a certified water-cache entry. Disk I/O runs on a
low-priority worker; corrupt/mismatched data uses the normal recomputation path.
Preparation now requires the actual water map to be cached before publication.

Verification in the saved v14 world at 1920x1080 fullscreen: original water,
complete removal, restoration and unchanged reopen pass. Approximately 103000
source samples reduce to 1199 visibility candidates. The uncached integrated run
recorded a maximum 0.268 ms source call and 3.753 ms visibility job. Fresh-process
cache reuse passed for original/empty/restored states with three cache hits and
zero visibility queries. Preparation reopen passed with both map caches reused
and exact settlement blocks, furnishing, roads, resident and spawn signatures.
Base cache corruption/identity tests and native raster validation pass. Debug and
release DLLs rebuilt with the pinned prebuilt SDK.

Inspected before/after overview images confirm blue lake coverage is removed;
public named basin/destination markers intentionally remain. A first script-name
collision and an empty-buffer hashing diagnostic were caught and corrected;
retained failed run summaries and subsequent clean evidence are in
`evidence/live_water_map`. Original authoritative saved-world bytes are preserved.

**Still open:** finer zoom, building footprints, large-population/world limits and
the broader foundation gates below. Cold water maps still incrementally traverse
stored water once; disk hits avoid terrain visibility queries, not that source
scan. Water edits currently invalidate the whole small map layer rather than only
local map tiles. Highest-sample subcells can miss smaller lower exposed water
beside covered water; this approximation must not be called an exact shoreline
survey. This work does not establish ocean-scale or older-laptop performance,
steady 60 FPS, or final world-art acceptance. Water gameplay remains unchanged.

## Water-map height and terrain occlusion established — 2026-10-20

Native water cartography now has a separate bounded surface-sampling query. It
uses cached contact profiles and stored amounts to locate wet column centres;
occupied voxel upper bounds are not treated as water height. Each call visits
at most four regions (256 samples), with the existing cooperative 500 microsecond
stop after a region. Unready contacts are reported explicitly and mutations
invalidate continuation. This changes neither bucket behavior nor save bytes.

The ordered terrain worker now accepts at most 16 water points per visibility
request, yielding a mask from actual edited density above those points. It checks
roofs/overhangs rather than relying on generated terrain height. It has the same
queue admission guards as terrain-map patches, and returns epoch/revision for
stale-result rejection by the eventual map consumer.

Actual saved-world check: 102728 surface samples; sampled points touch stored
water; maximum native source call 204 microseconds; one integrated 16-point
visibility request 1.1339 ms. Mutation rejection, removal accounting and existing
storage restoration checks pass. Native occlusion test rejects covered/solid
points, admits them after roof excavation, preserves the result through storage
restoration, and rejects invalid/oversized input. Debug/release DLLs rebuilt using
the pinned prebuilt SDK. Evidence: evidence/water_map_visibility.

The first occlusion fixture incorrectly expected a sphere brush to excavate a
segment; the retained failure was corrected by explicitly excavating overlapping
spheres through the roof. No production algorithm was changed to satisfy it.

**Still open:** M-map live-water raster accumulation, live-water cache identity,
removing obsolete generated-water colours, building footprints and finer zoom.
The current visible map remains explicitly labelled as a base-water survey. The
new source samples are cartographic point samples, not an exact mesh silhouette;
thin shore fragments between samples need a deliberate raster coverage policy.
No graphical water-layer quality or whole-world performance acceptance is claimed.

## Native water-map source established - 2026-10-20

The existing native regional water store now exposes a bounded cartographic
column survey independent of visible mesh residency. Each call visits at most
16 regions, with a cooperative 500 microsecond stop checked after each region.
At most 1024 occupied-column records are returned per call. A monotonic store
revision rejects continuation after any authoritative/cache mutation; restart is
explicit rather than silently combining old and new water. This introduces no
water flow, changes to bucket rules or changes to snapshot bytes.

Actual saved v14 world verification traversed all stored regions in 506 calls
at a four-region budget, returning 104588 occupied column records. The maximum
observed native call was 13 microseconds on this machine. Summed quantities exactly
match the stored total. Removing real water invalidates an in-progress cursor;
a fresh survey reports exactly the reduced amount. Saving/restoring reproduces
identical columns and amounts. Invalid budgets/cursors are rejected. Evidence:
evidence/water_map_source. The existing connectivity check also passes.

This is the native source dependency, NOT completed live water on the M map.
Columns describe conservative occupied 0.5 m voxel upper bounds, not exact rendered
surface height or terrain visibility. Next accumulate them into a bounded map
layer, combine with terrain surface visibility, invalidate on water mutations,
and qualify cache identity/reload before removing the base-water disclaimer.
Do not render the raw columns as final lake shapes or reveal underground volumes.
The test intentionally collects columns for equality checking; production must
consume incremental batches rather than rebuilding a full record list per frame.
Building map coverage and existing world-foundation gates remain open.

## Prepared cartography reaches gameplay copies - 2026-10-20

The ordinary complete-world workflow now warms edited terrain cartography during
its fresh-process verification phase, after terrain publication establishes the
exact content identity. It uses the same bounded map pipeline as gameplay and
requires a completed cache hit/write before publishing the playable world. This
moves initial modified-terrain surveying out of the first gameplay map open.

World cloning opportunistically carries the derived map cache to the new slot.
It validates magic, exact length and checksum before copying; runtime still checks
the exact terrain/code identity. Missing/corrupt cache never blocks a valid world
clone. Existing destinations remain untouched, and clone-side retention uses the
same 64-entry dedicated cache bound. Tests cover valid copying, existing-save
preservation, corrupt-cache fallback, retention and unrelated-file preservation;
all three pass. All fifteen preparation/cancellation tests also pass.

Fresh seed42/generator13 preparation of foundation_map_42_20261020 passes creation,
reopen and cache publication (150 patches, one write). A further independent review
copy starts a fresh gameplay process and opens its map with one cache hit, zero
writes and zero native terrain patches. Its pixel digest matches the prepared
terrain survey. Evidence: evidence/prepared_map_cache. Play Regional World
Review.cmd now creates v14 from this prepared source; versions1-13 remain intact.
This changes cache preparation, not world layout, assets or save format.

The remaining map layers are still required: live water coverage and building
footprints, with explicit scale/zoom limits. The world-quality, storage-growth and
sustained-performance gates elsewhere in this document remain open. A cache hit
is not proof of overall runtime performance; world startup still shows loading
hitches. Continue the remaining representation scope before unrelated feature work.

## Persistent edited-map cache - 2026-10-20

Edited terrain map pixels now persist in a disposable checked cache. The ordered
terrain worker supplies the exact certified terrain snapshot digest plus native
compatibility fingerprint; the UI does not guess identity from seed/revision or
read mutable terrain on another thread. Unsaved mutations invalidate certification.
Reads/writes/checksums run on a low-priority file worker, outside the terrain worker.
One in-flight IO job and one entry per slot; the dedicated cache keeps at most 64
completed entries (about 16 MiB), with temporary-file rename publication. Existing
world files are never cleanup targets. Header identity, exact size and SHA256 are
validated; a miss/corruption falls back to the bounded native patch queue.

Checks cover wrong identity, corrupted bytes, truncation, atomic replacement,
invalid input and bounded eviction. Actual combined-world checks use an isolated
copy of v13: cold open surveys 150 patches and writes once; a fresh process reuses
exactly identical pixels with zero native patches. Unsaved excavation changes six
patches but preserves the saved cache; a fresh process recovers the original map.
Then ordinary durable save gives the edited map a new identity, replaces its cache,
and another fresh process recovers exactly those new pixels with zero resurvey.
Pixel hashes are compared in evidence/edited_map_cache/pixel_identity.json.

The first unsaved-edit check exposed a missing in-memory identity reset. Revision
checks already prevented a disk overwrite; the stale identity state is now cleared
on invalidation, and the rerun passes. Failed and successful evidence are retained.
Warm full test process duration is about 19 s including world loading; this is not
map-cache IO latency, a speedup claim or thermal proof. No world-generation, save
format or native terrain algorithm was changed in this pass.

The cache currently warms on first map use, not during offline world preparation.
Continue this map scope with preparation-time warming/clone reuse, live water-field
coverage and useful building footprints. The water overlay remains explicitly the
base survey, and 7.8 m raster resolution still limits visible small changes. Native
surveys for a cache miss remain bounded rather than synchronously surveying the
whole world. Overall world generation/design, storage scale, sustained travel and
remaining gameplay qualification gaps are still open.

## Edited terrain on the player map - 2026-10-20

The M map now overlays native surface surveys of modified terrain on its cached
base landscape. Saved modified-column metadata seeds a bounded 4096-tile dirty
set; published terrain bounds invalidate only intersecting tiles plus a shading
halo. Each worker request covers at most 4x4 pixels (36 columns including halo),
one request in flight. It waits behind existing terrain work and is admitted only
without active edits/brushes and with a small queue. Closing the map stops new
requests. Epoch/revision checks reject obsolete replies; reopening retains the
current image instead of surveying the whole world again. All density sampling
runs in C++; GDScript manages the bounded presentation queue and image upload.

Native tests cover excavation changing pixels, exact reproduction after terrain
serialization/restoration and rejected out-of-bounds/oversized patches. The actual
v13 world initialized 150 patches and updated six after one 24 m excavation, with
no base-map rebuild or streaming-focus movement. The complete check passed in
22.1 seconds including world loading. Native patch microcheck was about 3.1 ms;
maximum observed integrated patch was 7.39 ms on the current laptop. This cost is
bounded work, not a hard millisecond guarantee on older hardware.

Existing map control checks pass: M/Escape, pan/zoom, equipment/input isolation,
public-only destination labels, exact saved road widths and reopen reuse. Short
120-frame samples: map-open p95 16.894 ms/max 17.030 ms, closed-after p95 16.860 ms/
max 17.044 ms at 1920x1080 fullscreen cap60. These are not endurance or thermal
proof. Initial world restoration still has loading hitches. Evidence and inspected
map images: `evidence/edited_world_map`. The excavation is a subtle topographic
change at regional scale, not a detailed excavation diagram.

Still required in this same representation work: persistent edited-patch cache
keyed to authoritative saved content, live water-field coverage, and representation
of constructed building footprints/placed objects where useful at map scale.
Water remains explicitly labelled as the base survey, not current bucket state.
The 256x256 raster resolves roughly 7.8 m per pixel, so subpixel edits cannot be
promised visible; zoom magnifies the survey rather than resampling detail. This
closes the missing terrain-edit update path, not the complete world-map requirement.
Next continue cache identity/persistence and remaining layers before changing scope.

## Connected cellar access and durable-close correctness - 2026-10-20

The combined-world player now has an authored 1.5 m footpath from the western
arterial around the cellar cottage to its entrance. It is prepared in the same
protected plan as the cellar, before building placement, then stored with the
road/path catalog. Seven generator seeds pass connected path geometry and base
terrain height samples at one-metre intervals across centre and edges; native
anchor serialization also passes. This is a fixed location recipe, not a claim
of arbitrary-lot path planning.

The first complete bake exposed a storage mismatch: terrain editing permits narrow
paths but native road-anchor storage only accepted widths >=4 m. The resulting
addon capture failed and fresh-process verification rejected the staged world;
no review world was published. Native anchor validation now accepts widths >=1 m,
matching the existing minimum terrain half-width of 0.5 m. Binary layout is unchanged;
existing road persistence and catalog limits still pass. Debug and release DLLs
were rebuilt against the pinned prebuilt SDK. Invalid/nonfinite/out-of-range widths
remain rejected.

That failure also exposed misleading graceful-close success: shutdown_after_edits
reported settled edits even when its final save failed. It now requires successful
persistent publication as well as settled edits. Disposable/read-only worlds still
close without writing. A 17-check shutdown regression includes deliberately invalid
addon bytes and proves both failure reporting and unchanged canonical file hash.

New foundation_cellar_42_20261020 passes full creation and fresh-process reopen.
Its saved path entries restore exactly. The real player walks from the arterial,
climbs the cottage stairs, opens the door, descends into the cellar, climbs back,
and returns to the street without intermediate teleports. The full route takes
about 58 seconds including loading at 1920x1080/fullscreen capped60. This is not a
frame-time benchmark: initial water restoration still reports a >200 ms loading
hitch and the existing sustained-performance requirements remain open.

Inspected overview, approach and ladder images show the connecting path and intact
entrance/interior surfaces. Cottage repetition, simple materials, sparse interiors
and broader landscape quality remain unfinished; these images are not world art
acceptance. Evidence, including the rejected bake, is in
`evidence/cellar_connected_access`. Play Regional World Review.cmd now creates a
separate v13 copy. Versions1-12 and original player saves are preserved; original
southern_mixed_42_20261018 SHA256 remains 3a76b6fa3e86aecf6c529263d22cf59174d73644dcb67d21b8332c4048ed4995.

Next foundation work remains the edited-world map representation and the broader
world qualification gaps (other road/junction and entrance topologies, multiple
complete seeds, storage growth/failure recovery and sustained populated travel).
Connected mine and cellar circulation now have direct integrated evidence; they
must not be relabelled as finished location design or full gameplay coverage.

## Connected mine route and parking correction - 2026-10-20

A full route from the eastern arterial exposed a real generator defect missed by
entrance-only tests: the parked vehicle overlapped the six-metre mine approach.
Collision diagnostics identified the Car body. The mine recipe now places it ten
metres farther into a widened parking apron, outside the access corridor. No
runtime hot path, storage format or native meshing change was needed.

Seven seed layouts pass transformed-chassis corridor clearance checks. Newly
prepared seed42/generator13 world foundation_access_42_20261020 passes creation
and fresh-process restoration. In that world, the native player walks from the
arterial through the mine entrance, both underground branches, and back to the
arterial: all twelve waypoints pass, with 3796 grounded ticks out of 3801. The
short stall check reports the blocking collider instead of waiting a full minute.
Evidence: `evidence/mine_connected_access`. Raw runner metadata retains a mistaken
completion-token failure; the separate assessment verifies the actual test token,
zero exit, clean diagnostics and complete trace without hiding that mistake.

Play Regional World Review.cmd now opens a separate v12 editable copy. Older
review worlds and original saves remain intact. This fixes newly generated worlds;
existing player vehicle positions are intentionally not overwritten.

Images inspected: entrance overview and underground workings. They establish
neither art acceptance nor an interesting finished mine: the entrance remains a
plain large frame and underground branches need authored purpose/detail. This
walk is a connectivity check at 1920x1080 fullscreen capped60, not a performance
benchmark or sustained-60 claim. Connected cellar access, remaining building and
junction topology, multi-seed integrated qualification, map edit representation,
world storage growth and sustained populated travel remain required foundation
work. Do not replace those with unrelated item or vegetation polish.

## Connected access and tower ground-floor correction - 2026-10-20

New actual-world checks start at the regional arterial, follow saved street
connections, climb entrance steps, open the door and enter a building without
intermediate teleports. Representative western, eastern, northern and southern
routes pass with default model paging. The test splits street segments at joining
points; its initial endpoint-only northern graph failure is retained as a test
limitation, not a generator defect. Old southern/northern entrance tests now wait
for destination residency before discovering doors. All four southern approaches
and entry/exit checks pass with paging.

Inspection exposed a real tower defect: the reusable upper-floor opening also
existed at ground level, exposing terrain and grass inside. Furnished towers now
fill those twelve ground cells with the existing slab material. Upper openings
remain unchanged. Native prefab checks cover 2/3/4/16 storeys. New seed42 world
foundation_42_20261020 was fully prepared and reopened through the ordinary
workflow. Its tower ascent/descent passes, and matching interior imagery confirms
the ground opening is closed. Runtime batching and terrain formats are unchanged.

Play Regional World Review.cmd now uses a separate v11 copy of that new world.
Versions1-10 and source/player saves are preserved; the launcher dry run was checked.
No automatic retrofit of existing edited buildings is attempted. Evidence:
`evidence/connected_world_access` (including pre-fix hole and regenerated interior).

Coverage remains limited: one connected representative entrance per outer location,
all four southern door approaches, and one tower's upper-floor route. This does not
qualify every building, basement/mine circulation, all junctions or multiple seeds.
Location design still needs meaningful interiors/variety and landscape transitions;
the plain tower interior is not art acceptance. Next address those remaining
connected-world and generator requirements, retaining the world-quality standard.

## Continuous vehicle travel with default paging - 2026-10-20

The real native car drove the saved seed42/generator13 central-west arterial at
1920x1080/fullscreen capped60, with default model paging, vegetation, actors and
fleet enabled. No pose corrections after initial staging/entry. A disposable
read-only clone preserves the source save. No collision streaming holds occurred.
Exact distance, speed, frame intervals and final stopping position are recorded
in `evidence/vehicle_default_travel/vehicle_paved_stop`.

The original travel test falsely accepted a stop beyond the road: 104 m braking
from approximately160 km/h overran its 85 m stopping allowance, ending20 m beyond
the arterial endpoint on grass. Retained diagnostic image/data expose the error.
The test now begins braking150 m before the endpoint and requires final corridor
containment plus native saved-surface support validation. Slow frames and collision
hold runs are recorded. Separate saved-terrain sampling passes228 points across
three lanes on each of the four arterials. That root-support check is not a mesh,
road-shoulder or navigability proof for those other three roads.

The corrected final image was inspected: vehicle on asphalt, buildings and vegetation
present. Western location remains visually unfinished: repeated cottage massing,
sparse landscaping and unresolved arrival/road-end design. Do not accept that as
world quality. The drive is one straight arterial, not junctions, turning, all-site
collision coverage, save-during-driving or endurance. Those gaps remain explicit.
Next finish the connected-world approach/entrance checks and generator design
requirements, retaining performance sampling on those actual routes.

## Regional model loading is now the normal world path - 2026-10-20

Native transfer preparation now advances directly into bounded transfer work in
the same tick. Previously it forced another frame even with budget remaining.
The shared operation, 500 us, 256-record and 64 KiB budgets still apply; the new
fall-through explicitly rechecks the operation guard. Both native variants built.
Scheduler (42), focus (24) and real paging lifecycle (23) checks pass. The focus
test's stale 8-operation assertion now matches the existing 16-operation adapter.

On the same 995-model populated world, northern arrival improved from 961 ms to
660 ms, south 684 to 483 ms, return 535 to 401 ms. Subsequent real edit/save and
fresh-process reopen pass, with northern arrivals 694/692 ms. All nearby saved
transforms, 128 m render readiness and local collision remain required at release.
Normal launch now enables paging; --no-model-region-paging remains a diagnostic
fallback. Offline preparation already explicitly uses full residency for complete
signature validation. The default-path four-stop route also passes. Evidence:
`evidence/model_default_arrival`. The source save SHA-256 is unchanged; only the
named disposable clone contains the intentional stairrail edit.

This closes opt-in-only model residency and the short-route arrival blocker. It
does NOT close strict frame-time, high-speed predictive arrival, full resident-memory
bounds, storage growth, or sustained performance gates. Measured post-arrival
frame maxima across the edit/reopen checks were 16.7-20.4 ms; earlier larger spikes
remain in evidence. Selection scans and native work caps still apply. Models pinned
by edit history and retirement in progress can remain resident beyond the radius.

Next: qualify continuous world travel with production player/vehicle collision and
attribute frame outliers, then connected generated-location/multi-seed acceptance.
No world-quality approval follows from this engineering check. Earlier opt-in
statements below describe historical state and are superseded here. To regenerate
the test manifest with full residency, explicitly pass --no-model-region-paging;
normal runs now validate paged data against that manifest.

## Durable saves no longer occupy the terrain worker - 2026-10-20

Compound saves freeze their sections on the ordered terrain worker, then publish
on one bounded background job. New saves receive backpressure while it is pending.
Reload/reset and shutdown join publication before replacing state or releasing the
archive lease. Completion certifies derived caches only if the captured terrain
revision and component epoch still match. Native validation, checkpoint retention,
checksums, verified root publication and backups remain in place.

In the populated-world 360 m flight/save check at 1920x1080/60 FPS, height queries
completed in 17-51 ms and mining published in about 116 ms while disk publication
was still pending. Save-window frame maxima were 16.9/17.0 ms. Controlled publication
barriers pass 15 checks; native model paging's real manual/autosave/reload/reset/
shutdown lifecycle passes 23; combined bucket/mining/building save/reopen passes.
Evidence: `evidence/publication_async`. No player save was modified.

Limits remain explicit: component materialization/validation takes 109-176 ms on
the terrain worker before publication; cold main-thread capture is still around
8-9 ms. Baseline flight had a 33.5 ms frame outlier. These short checks do not prove
sustained 60 FPS, walking/vehicle collision readiness, old-laptop thermals or world
capacity. Publication overlap is verified; all save latency is NOT resolved.

Next foundation gate: populated regional model arrival and repeated travel with
editing/saving, then connected generated-world routes and multi-seed landscape
acceptance. Model paging remains opt-in until its arrival/frame bounds pass. Do
not let optional cosmetic work displace the coverage table below. Historical
sections record previous limitations; this section supersedes the synchronous
publication blocker described immediately below.

## Direct section publication removes temporary archive round-trip - 2026-10-20

The terrain save worker passes sections directly to the regional archive adapter.
The base archive exposes the SAME name/type/count/size validation used by encoding;
validation happens before any region-store changes. The adapter copies the input
mapping, commits checkpoints, and encodes/checksums only the final root. Existing
packed-archive publication remains supported. Final checksum validation, flushed
readback verification, backup retention and atomic root replacement are unchanged.

Cold/warm write phases measured 0.84/1.00 seconds versus 1.14/1.28 seconds before;
the temporary encode (~140 ms) and decode (~137 ms) are removed. Native archive,
87-check regional archive, 34-check retention and actual gameplay compound
save/reopen checks pass. An old catalog test now checks current v2 bytes and explicit
v1 compatibility. Both native variants updated. Evidence:
`evidence/publication_direct_sections`.

Blocking remains OPEN: serialization/validation plus durable publication still
occupy the terrain worker for roughly 0.95/1.09 seconds in this short check. Next
isolate durable publication on a bounded worker with explicit ordering/barriers
for repeated saves, reload and shutdown; verify mining/streaming can progress
while a save is pending. Do not remove integrity work to claim a latency pass.

## Checkpoint retention scans unified - 2026-10-20

Native publication profiling identified pre/post-publication checkpoint cleanup
as 0.94-1.27 seconds of repeated root validation. Block and model checkpoint
references now come from one validated read of each canonical/backup root per
sweep, retaining lease protection, missing-checkpoint and corruption rejection.
Cold/warm archive publication fell from 1.44/1.77 s to 0.97/1.11 s on fresh clones
of the same populated world. Full write stages remain 1.14/1.28 s. Native archive
and checkpoint-retention tests pass, including corrupted backups and partial
resident state. Both native builds updated. Evidence: `evidence/publication_root_scans`.

Publication blocking remains OPEN. Next remove redundant intermediate archive
encoding/decoding or isolate publication while retaining the ordered durable
commit contract. Remaining profile: ~140 ms intermediate encode, ~137 ms decode,
~134 ms final encode, ~200 ms durable root publication and ~620 ms retention scans
on a warm save. Do not treat these short smooth save windows as complete streaming
or mining latency qualification. Baseline frame outlier remains ~35 ms.

## Actual flight-and-save attribution - 2026-10-20

A disposable clone of the populated world travelled 360 m using native player
flight at 1920x1080/60 FPS, with cold and warm normal disk saves. Production
full-resident model settings were used (paging still opt-in). Main dispatch was
7.6/2.1 ms; save-window frame maxima were 16.9/17.0 ms after routine console writes
were made opt-in (`--verbose-world-events`). Errors still log and all status text
still displays. Test callbacks no longer print inside measured frames. The initial
38 ms completion sample included both game and test synchronous logging.

Do not declare global frame stability: baseline maximum was 34.2 ms. More
importantly, archive publication occupies the terrain worker for 1.38/1.79 s;
packing adds ~130 ms and component serialization/validation 84-103 ms. This can
stall streaming or edits even while rendered frames remain smooth. Next inspect
regional/archive publication stages and eliminate unnecessary repeated work or
isolate durable publication from terrain work, preserving atomic roots, backups,
checksums and save ordering. Flight does not qualify walking/high-speed collision
or long-run performance. Evidence: `evidence/world_travel_save`.

## Cold water serialization moved to ordered world worker - 2026-10-20

Normal world capture now freezes native water records and shares immutable
terrain/building contact geometry. The existing terrain worker materializes the
payload before component validation and archive publication; no live water object
is read by that worker. Unchanged captures share the same frozen payload. Copied
records are released on the worker after serialization, retaining immutable bytes.

Actual populated-world main-thread capture is 8.5-9.0 ms cold, 0.46-0.56 ms repeated
(previous cold 19-21 ms). Worker serialization preserves the prior SHA-256. Later
live edits cannot change a queued snapshot. The 128 MiB conservative staging
reservation is finite, fails closed and recovers on release. Existing 64 MiB byte
cache bound remains. Actual compound bucket/mining/building save/reopen and manual
save ordering pass. Both native builds updated; format/gameplay unchanged.
Evidence: `evidence/world_capture_worker`.

This is not a sustained frame-rate guarantee: cold capture still consumes about
half a 60 FPS frame, worker serialization may delay queued work, and world size
scaling remains to qualify. Next measure actual save dispatch while travelling
and address the measured limiting stage. Full foundation coverage remains open.

## Unchanged world captures reuse immutable native snapshots - 2026-10-20

Water snapshot reuse now retains at most 64 MiB including catalog bytes, with
copy-on-write ownership for worker saves. Water quantity edits, mutable-region
access/creation, terrain/building invalidation, accepted occupancy patches and
successful restore invalidate it. Catalog identity must also match. No frame
polling or background simulation was added. The populated-world repeated capture
fell from ~21 ms to 0.46-0.49 ms; first captures remained 19-21 ms. Actual compound
save/reopen with bucket edits, terrain mining and partial buildings passes.

Cold/edited capture is still synchronous and remains unfinished. Next implement
bounded preparation or immutable worker serialization for those captures, then
measure real save dispatch while travelling. This cache alone is not proof of
sustained 60 FPS. Memory retention is explicit in native statistics. No gameplay
or archive format change; paging promotion and other foundation gates stay open.
Evidence: `evidence/world_capture_cache`.

## Save capture attribution and native serialization - 2026-10-20

Actual populated-world captures identified water serialization as the dominant
main-thread cost (59-77 ms for 36.9 MB). Replacing per-field extension API calls
with one writable buffer and explicit little-endian encoding reduces complete
capture from 61-78 ms to 21-22 ms in the paired check. SHA-256 remains identical.
Edited and unchanged snapshots roundtrip exactly; truncated restore is rejected
without changing live data. Both native builds updated. Evidence:
`evidence/world_capture_serialization/summary.json`.

This does NOT close the save-frame budget: 21 ms still exceeds a 60 FPS frame.
Next address bounded capture / unchanged section reuse with explicit mutation
invalidation, and measure actual save dispatch during travel. No water gameplay
or archive format change. Paging stays opt-in; arrival tail latency, the earlier
43.523 ms travel spike, storage growth, world-quality acceptance and sustained
whole-world performance remain open under the foundation register below.

## Startup autosave corrected; paging promotion withheld - 2026-10-20

Default-on compatibility checks passed model edit/save/fresh reopen and browser
create/reopen. Writable startup exposed autosave consuming loading time and then
blocking first travel (1932 ms). Controller now pauses automatic-save timing and
submission during loading; manual/shutdown saves remain. Offline generation
explicitly keeps full model residency for complete signature verification.
Fresh reopen still took 1103 ms north, so the one-second gate is not reliable:
production model paging remains opt-in. Evidence: `evidence/model_default_compatibility`.
Prior frame spike and main-thread save capture remain open. Next assess real
travel/loading and save stalls before promotion; do not weaken readiness.

## Short-route arrival gate passes - 2026-10-20

Native completed reads now advance through local stages within each tick. The
scene permits 16 operations while retaining 500 us/256 records/64 KiB budgets.
Two populated routes reach north in 972/966 ms, south 549/484 ms and return
633/667 ms, with exact nearby data, published pages, collision and retirement.
Evidence: `evidence/model_admission_stages`. This closes the recorded one-second
short-route gate, not a general latency guarantee. Prior 43.523 ms spike remains
open. Next normal-launch/default-paging compatibility and final save/reopen, then
combined travel frame attribution. Keep full world-foundation scope unchanged.

## Model admission scheduling improved - 2026-10-20

Automatic background retirement now occupies at most two of the eight native
transfer slots, preserving foreground admission capacity without larger budgets.
Actual north/south arrivals improved 1.782/1.195 s to 1.215/0.467 s in the first
comparison. Both modified routes preserve readiness/correctness; the repeated
route verifies eventual far-record retirement. Slower background retirement and
its temporary residency increase are recorded in `evidence/model_admission_priority`.
North still fails the one-second gate. Paging stays opt-in; next finish arrival
latency qualification and travel frame timing rather than weakening readiness.

## Nearby visual readiness implemented - 2026-10-20

Loading now waits for native model metadata admission AND published render pages
within the 128 m arrival extent. Actual four-stop populated route has zero missing
nearby models at release and local collision ready. Native edge cases, capture
replay and normal startup pass; both native builds updated. Evidence:
`evidence/model_visual_readiness`. Northern/southern arrivals take 1.745/1.249 s,
exceeding the earlier 1 s gate. Keep paging opt-in; next attribute and reduce native
admission latency without weakening readiness. Sustained performance remains open.

## Arrival collision gap corrected - 2026-10-20

Populated-world paging released the northern loading screen before nearby model
collision existed. Production now waits for native structure and vegetation
collision in a small departure box. Four arrivals pass. Evidence and retained
failure: `evidence/model_arrival_readiness`. Visual admission remains open: some
nearby records are still absent at release even when pending render uploads is
zero. Next add bounded native visual readiness over unloaded metadata and actual
published pages; keep model paging opt-in until that and arrival budgets pass.

# Playable world foundation - current contract

Updated 2026-10-20. This is the current priority and coverage register. Historical
PROJECT_PLAN entries are evidence, not a sequence of remaining instructions.
The objective is a coherent generated, persistent, efficiently represented world
that can be played and explored. No subsystem is accepted solely because its
isolated test passes. Unknown is not complete.

## Delivery order

1. **Generation and prepared loading:** one normal create/open path, seed and
   generator identity, prepared terrain/water/map caches, recoverable publication,
   cancellation and useful progress. Existing saves must remain unchanged.
2. **World representation and storage:** bound resident data as travel distance,
   edits, buildings and props grow. Verify normal default paths, distant edited
   representation, cache invalidation, quotas, disk reserve and recovery. Native
   model paging is still opt-in in demo/world.gd; block paging runs normally.
   Next substantive representation gate: the same populated saved-world route
   with model paging enabled, editing/save/reopen, and resident/arrival bounds.
   Do not enable it by default just because isolated pager tests pass.
3. **Connected world quality and gameplay:** finish regional roads/shoulders,
   entrances, interiors, stairs, basements/mine approaches and lake access in the
   generated world. Rare underground locations belong to POIs. Validate routes
   across multiple seeds, on foot and by vehicle, with real production collision.
4. **Scale and release:** mixed content with stated population/detail/distance;
   1920x1080 fullscreen 60 FPS, bounded CPU/GPU/memory/disk, recovery and endurance,
   followed by a clean-machine distributable build. Tests start short; endurance
   is for resource growth and thermal questions, not basic correctness bugs.

These stages overlap only when a dependency requires it. A visible defect stays
open with evidence; it cannot disappear by renaming the milestone. Stop isolated
visual tuning after unsuccessful bounded cycles and return to the world blocker.

## Current coverage and required completion evidence

| Area | Present in the actual project | Still required |
|---|---|---|
| Generator | Native terrain profiles; offline five-site composition with roads, buildings, POI undergrounds and lakes | Mostly fixed topology/palette; broader seed coverage and coherent landscape/design acceptance |
| Preparation | Staged creation, fresh-process verification, no-overwrite publication, progress and cancellation | Whole-route cache coverage; standalone workflow without local Python/toolchain |
| Player map | M map, content-checked persistent edited-terrain cache, bounded native patch updates, saved roads, destinations, pan/zoom/tracking | Live water, building footprints and finer zoom detail remain incomplete; see latest evidence above |
| Terrain and distant world | Native streaming and derived caches, local edits | Distant edits must remain visible; mining/travel tails and cache/resource growth are not fully qualified |
| Buildings and static props | Native blocks, batched props, furniture, doors/windows, storage, regional block paging | Detailed populated-world residency capacity; mixed interiors/approach acceptance |
| Roads and travel | Regional routes, local streets, normal collision loading, parked/drivable vehicles | All shoulders/junctions and high-speed arrival at declared speed; bounded repeated cross-world travel |
| Underground resources | POI mine/cellar, chambers, ore materials and gathering | Rare authored-location quality, circulation, excavation correctness and persistence on a combined route |
| Vegetation | Native sparse clustered distribution, species, harvesting, near shadows, distant LODs | Distant speckling/continuity, bulk-change continuity and combined resource budgets; density increase superseded by user's sparse direction |
| Water | Static volumetric fixed-unit bucket editing and persistence | Keep existing accepted scope; include in combined saves/travel/recovery checks, no new flow/spillage work |
| Player interaction | Inventory/toolbelt, crafting/storage, tools/durability and building | Connected gather/build/store/explore route, UI/input correctness across modes |
| Entities | Native stores, activation, two prepared residents and local behavior | Representative populations, navigation, animations, effects and bounded activation; stored count is not simulated capacity |
| Storage | Versioned snapshots, regional references, validation, backups and lifecycle barriers | Explicit authoritative/cache limits, disk failure/recovery, growth/compaction and large edited-world capacity |
| Multiplayer readiness | Stable identities and some command/storage boundaries | Authority/ownership audit before expanding systems; actual networking remains later work by user direction |
| Release/performance | Pinned native toolchain, local launchers, published 0BSD project | Clean installation/export, declared support, sustained 60 FPS and older-laptop thermal evidence |

## Explicit scope decisions

- No water flow or spillage; food/vitals remain deferred by user request.
- Networking implementation is later; authoritative ownership and replayable edits
  must still be considered now. No multiplayer capacity claim.
- Preserve sparse vegetation and existing models. Distant visual defects remain
  recorded, but AA experiments no longer displace world-foundation delivery.
- Hardware changes invalidate utilization comparisons. Use time/resource measures;
  unavailable older-laptop thermal testing stays unqualified.

## Evidence required to close a gate

Record the production entry point, world/seed, build, changes, shortest meaningful
check, inspected captures where relevant, save/reopen result, workload counts and
limits. A headless correctness pass is not rendered performance acceptance.
Retain failures. Keep the current human review launcher usable. Never overwrite a
player save to make it match a new generator recipe.

## Current change

Map preparation now uses the same native cartography/cache code as the M map.
New-world preparation requires persistence and readback before proceeding; existing
world cache preparation does the same without changing the canonical save. Cache
headers bind version, seed, generator and resolution to the checksum, so a valid
other-world cache cannot be accepted under a renamed file. This closes a small
prepared-loading gap, not whole-world baking or foundation completion.

## Populated model paging correction - 2026-10-20

Actual-world travel exposed missing prefab-only stair rails: the native history
registry omitted non-UI collections. All world model collections now participate.
995-model baseline, central/north/south/return exact nearby records, native journal
edit, normal save and fresh-process return pass. Original failures retained in
`evidence/populated_model_paging`. No source save changed. Next: destination model
collision/render readiness and measured arrival/frame bounds before default enable.

## Two connected settlements — 2026-10-20

Seed 42, generator 17, saved slot `two_settlements_paved_20261020`.
The terrain-fitting review launcher now defaults to version 4; versions 1–3 and
existing player saves remain intact. Twelve northern buildings connect by a
surveyed forest road to eight central cottages, shops and workshops with sidewalks.
The central recipe selects raw terrain within the same 2 m fill / 3 m cut limits.
Actual neighboring lot bounds and regional reservations constrain its placement.

Engineering: 352 combined terrain edits, 20 buildings; native foundation and road
probes passed. Seven northern seed plans still pass after the shared planner change.
Full bake/save passed in 84.43 s; separate-process reopen passed in 21.42 s with
2 places, 437 map road segments and zero road/tree-root overlaps among 3300 residents.
These durations include review orchestration; they are not production load benchmarks.
Evidence: `evidence/two_settlements/`.

World quality remains a draft. Inspected overview and street captures show the
low-rise settlement integrated with forest and individually fitted lots, but repeated
facades, regular street geometry and exposed banks still need design work. Only the
northern sidewalk traversal is checked; all market entrances, vehicle access and
common spaces remain unverified. A street screenshot showed 33 FPS; sustained 60 FPS
and laptop thermal headroom are not established. No performance acceptance is claimed.

Next required world work: move the combined bake out of the review harness into a
reusable production generator entry point; connect the remaining regional locations,
accepted static lakes and POI-owned underground; improve settlement variety and
landscape transitions. The broader legacy water persistence failures remain open.

## Vegetation roots after shallow grading — 2026-10-20

Native surface query 17 previously accepted support within +/-0.35 m of the
original generator height but returned that original height and slope. Shallow
road cuts could therefore leave accepted grass hovering. It now solves the local
edited lattice zero crossing and evaluates its slope. The existing bounded
support window remains: deeper excavation rejects roots instead of regrowing
plants in a pit. Sampling uses the same quantization as meshing, preserving exact
neighbor transforms when an edit merely allocates their shared terrain page.

Both native DLL variants rebuilt. Shallow-cut support, deeper mining, snapshot
restore, asphalt rejection, exact untouched tree transform/transition preservation,
terrain native and ground-cover streaming tests pass. Fresh graphical reopen of
the two-settlement save passes; road capture inspected. Evidence in
`evidence/vegetation_edited_roots/` includes the rejected intermediate neighbor
regression and initial test revision error. No save format or vegetation IDs change.

Scope: bounded placement-time native work, no added per-frame global scan. This
fix does not prove exact contact against every simplified rendered triangle, or
reproduce the user's exact camera location. The reported 15 FPS remains unexplained
and is not claimed resolved by this placement correction.

## First coastal inlet — 2026-10-20

`Play Coastal World.cmd` opens a new version-5 copy of
`coastal_settlements_20261020`, seed 42 / generator 18. Existing generator fields
and review saves are preserved; the usual neighborhood launcher still defaults
to version 4. The same world contains 20 buildings, the connecting forest road
and a new western beach location on the M map. First bake: 93.72 s.

Generator 18 adds one bounded western inlet (x < 72, z 968–1048), shallow shelf,
sand shading and a bare beach below 44.5 m. Inland terrain at the checked old
settlement/edge points is unchanged. The water is the existing NativeRegionalWater
store: fixed-unit bucket transactions, terrain clipping and compound saves.
The outer map edge has a sea-level meshing halo instead of an artificial air wall.
Its presentation configuration is derived from generator 18 before publication,
not a new serialized water format. Interior quantities remain authoritative.

Offshore is currently a two-triangle horizon outside the editable map, sharing
water lighting and world-space ripples, without scene-color/depth transmission
samples or cast shadows. An 8 m shallow-to-deep appearance blend meets that horizon.
This is a bounded coastal milestone, NOT dynamic ocean volume streaming or a
whole-world ocean LOD system. Offshore swimming/boats, distant edited ocean tiles,
all-side coast generation and moving near/far streaming remain unfinished.
Do not expand the existing 4096-region store limit to fill an entire ocean.

Targeted actual-world review passed: saved terrain + 3 places load, all 80 water
regions reuse cached terrain contacts with zero rebuilds, normal gameplay scoop
and return transfer exactly one unit, edited water snapshot restores, and native
ray intersection at x=0.01 meets the horizon at y=40 within 1 mm.
Cached water occupancy: 2,615,664 bytes; query mesh cache: 3,308,928 bytes;
no active simulation cells. Inspected near and overview images after removing the
initial beach vegetation and correcting the visible edge seam. Shoreline silhouette
variety and exposed headland ends remain draft quality.

1080p capped-60 short fixed-view horizon on/off sample (90 frames each): GPU median
5.623 ms hidden / 5.556 ms visible; p95 6.629 / 6.460 ms. The negative difference is
noise/warm-up, not a speedup or zero-cost proof. This measures only horizon toggle,
not total water cost, long-run thermals or an older laptop. Functional checks plus
the short images do not establish complete world-quality acceptance.
Evidence: `evidence/coastal_inlet/`.

## Coast direction and beach vegetation correction - 2026-10-20

The user requires ocean and beaches enabled by default for newly generated worlds,
with a disable option; existing saves retain their generation settings. This policy
is recorded in WORLD_BUILDING_STANDARD.md. The browser toggle and surrounding
coast are NOT implemented. The first inlet does not satisfy all-edge continuity.
Offshore travel is separately optional and remains unsupported: both movement and
native pose validation constrain walking positions to [2,1998].

Removed the blanket bare-beach root rejection from generator 18. Dry-beach roots
now have a deterministic grouped transition between 40.15 and 44.5 m. Wet roots
remain rejected. Terrain heights and saved authoritative state are unchanged.
Both native variants rebuilt with the pinned SDK. The native coastal check passes
(inland height preservation, deterministic dry roots/openings, wet-root rejection,
snapshot roundtrip). Initial test fixture exceeded the 64-point surface-query
limit; corrected to 60 points. Actual saved-world graphical check passed in 15.62 s,
including full-unit bucket return and water snapshot restoration. Near and overview
captures inspected: dry-beach vegetation is visible again. Evidence:
`evidence/coastal_vegetation_restore/`.

Overall coast quality remains unfinished: the overview still exposes artificial
ends of the limited inlet. The all-edge solution needs bounded detailed-water
residency and persistent edits with a continuous far representation. Filling the
whole boundary into the current 4096-region resident store is not an acceptable
implementation. No whole-ocean, offshore gameplay or sustained-performance claim.

## Continuous coastal terrain prerequisite - 2026-10-21

Native generator 19 adds a continuous coastal band to all four edges and corners.
The coast uses shared world-space noise, a rounded corner distance and a smooth
join to the original interior at 240 m. Sea datum remains 40 m. Sand and gradual
root placement now support this profile. Generator IDs 1-18 retain their fields;
no existing save is migrated. Profile 19 is deliberately not in the creation UI
until its water residency and interaction paths are implemented.

A targeted native test exposed an ordering error in the first implementation:
coastal heights changed derived lake levels and lake basins interrupted the dry
coastal rim. Fixed by preparing inland site/lake/underground parameters with the
original generator-17 field, then applying the coast after the complete inland
height calculation. Tests across seeds 0, 42, 1703 and 2147483647 pass: all perimeter
samples including corners are submerged, a continuous dry inner rim encloses the
land, inland samples outside 240 m are unchanged, the inner join is continuous,
and exact snapshot roundtrip retains profile identity. Legacy coast and native
terrain regression checks pass. Both DLL variants rebuilt with the pinned SDK.
Evidence: `evidence/surrounding_coast_field/`, including the rejected first field.

This is engineering evidence for the land field only, not in-world visual or ocean
acceptance. Remaining required work: bounded native ocean detail residency, durable
edited-region retention, a far representation joined to published detail, actual
four-side/corner visual and bucket/travel checks, default-on opt-out generation
settings and integrated fresh-save/reopen. Offshore travel remains separate and
unsupported. The existing 4096-region water store must not be expanded into an eager
whole-ocean allocation. Keep working on these dependencies before promoting the
coastal generator or moving to an unrelated feature.

## Native ocean residency prerequisite - 2026-10-21

Added bounded `NativeRegionalWater.update_ocean_residency(center,budget)` admission
and retirement using the existing half-metre cells, terrain occupancy patches and
surface publication path. The call admits/retires at most 32 regions, prioritizes
nearby regions and retains a wider hysteresis band. It is not called by the live
world yet: near/far publication must be integrated before showing streamed ocean.

Regions now distinguish ordinary water, pristine generated ocean, and ocean touched
by gameplay/terrain. Only pristine regions may retire. Initial occupancy acceptance
fills sea-level water once; invalidation makes it durable before asynchronous
replacement. Material mutation also makes it durable. Snapshot version 10 retains
ownership, including worker-frozen snapshots; ordinary lake saves still emit their
existing version 8/9 layout. The reader continues accepting older versions. No
flow/spillage or new mesher was added; the 4096-region limit was not increased.

Targeted native test passes initial occupancy/fill, material removal, exact edited
quantity and ownership through worker snapshot/restore, terrain invalidation,
retirement of pristine detail, and retention of edited detail after restore.
An 80-stop admission/retirement sweep peaks at 480 regions. That sweep does NOT
sample terrain or render every admitted region and is not a travel FPS benchmark.
Existing bucket/single-runtime checks pass. Actual saved inlet gameplay check at
1080p/cap60 passes in 16.81 s; near image inspected. Evidence: `evidence/ocean_residency/`.

Remaining: connect async worker cancellation/admission to the live world; publish
complete local detail with an ocean halo and far-surface mask (never expose partial
fill or reset edits); unload edited regions into durable cache instead of keeping
all touched regions resident; ensure map representation describes the implicit sea,
not just resident detail; actual all-side/corner bucket/travel and save/reopen
checks; default-on opt-out world creation. Current `water_ml` counts resident
explicit quantities, not total implicit ocean volume. Offshore travel remains
unsupported. These dependencies remain part of this work; do not promote the new
generator or treat this test as a playable surrounding ocean.

## Surrounding ocean integrated publication - 2026-10-21

Generator 19 now connects the existing lake runtime to bounded native ocean
residency. Eight presentation quads surround the map: the inner ring uses normal
water transmission and the outer horizon uses the existing cheap opaque variant.
World-space ripples and lighting are shared. The sea is static; no new simulation
or independent local water mesher was introduced. Existing generator 18 keeps its
inlet behavior. The new profile remains absent from the creation UI for now.

Native publication tracks completed regions, including empty owners. A 500x500
R8 coverage mask switches presentation only after the entire vertical column plus
its neighbor halo is published. Picking uses that same publication condition.
An initial visible rectangular boundary failed image review; retaining a full
published halo outside the visible switch removed it in inspected captures.
Missing procedural sea halo samples continue at sea level. Edited cells remain
authoritative. Retired scene meshes are freed rather than accumulated as empty
nodes. Unchanged mask images are not reuploaded. The native store pins a two-column
neighborhood of edits until durable edited-region caching is available.

Actual 1080p/cap60 world check passes: coastal surface ray matches y=40, normal
player bucket scoops/returns exactly one cubic metre, and the edited water snapshot
restores exact quantity and durable ownership. Optional travel check now covers
west, east, north, south, northwest corner and return to the edited west. It waits
for the full 11x11 visible footprint, not only its already-pinned center. An earlier
4 ms return number was misleading because it checked only that center; it is NOT
cache/load evidence. Corrected return takes 11.8 seconds. Fresh destinations take
about 12-15 seconds; initial preparation about 20 seconds. These delays are not
acceptable travel performance. The full targeted run took 99.13 s. Resident regions
stayed 676-776; scene mesh count also retired. Tests use teleport destinations,
not continuous swimming, fast vehicles, long-run or old-laptop benchmarks.
Native residency and legacy bucket/single-runtime checks still pass. Inspected
west/east/north/south/corner captures; no rectangular seam in reviewed final views.
Evidence: `evidence/surrounding_ocean_integration/`.

Remaining required work: cached/baked ocean occupancy and fast loading; durable
nonresident edited data rather than pinned regions; full-world save/reopen with
coastal settings; map representation of the implicit ocean; default-on opt-out
creation controls; continuous travel/underwater and repeated-edit validation.
Far water is presentation until local detail is ready, and offshore gameplay is
still unsupported. Do not claim complete gameplay or performance acceptance from
these functional tests or the capped FPS in screenshots. The main outstanding
work is still this ocean integration, not an unrelated feature.

## Bounded pristine ocean occupancy cache - 2026-10-21

Untouched terrain-only ocean regions now retire into a native LRU cache capped at
32 MiB / 1024 entries, with combined live+cached record admission bounded by the
existing region limit. Structure-bearing regions are not cached, avoiding a second
unaccounted structure-contact budget. Cache entries retain exact amounts, vacancies
and terrain contacts. Restoring a cached region bypasses sampling and republishes
through the usual mesh batch. Terrain/building invalidation against a cached region
first restores its prior amount and then makes it authoritative before invalidation.
Edits are never evicted as pristine cache entries. Restore clears the old cache.
This is an in-memory derived cache, not the outstanding durable edited-region cache
or an offline world bake; pristine cache entries may be regenerated after eviction.

Native checks pass exact no-resampling restore, distant invalidation, worker
snapshot ownership, and pressure eviction with 1200 valid pristine region records.
The pressure check verifies both entry and byte ceilings. Existing bucket check
passes. The first graphical cache-only run reused 576 regions but still took
10.876 s to return. This exposed repeated publication of small admission batches.
The runtime now defers publication while admitting the next coastal footprint,
without blocking bucket/development edits. Corrected 1080p/cap60 check: initial
coastal preparation 11.470 s, fresh opposite edge 11.778 s, cached full-footprint
return 5.318 s with 576 cache hits (roughly 10.8 MB cached). Total run 38.80 s.
Normal bucket scoop/return and snapshot checks pass; inspected return image has
no rectangular detail seam. Evidence: `evidence/ocean_occupancy_cache/`.

This is a measured improvement, NOT acceptable seamless travel performance. Fresh
sampling is still serialized one region per main-thread handoff; cached return
still rebuilds/publishes geometry. Remaining work stays active: bounded worker
batching or reusable mesh/cache publication, persistent edited-region storage,
baked cold loading, map coverage, creation options and complete save/reopen.
No default-on creation control or offshore gameplay is claimed implemented.


## Bounded ocean occupancy worker batches - 2026-10-21

Pristine ocean admission now hands up to eight occupancy patches to the existing
terrain worker per main-thread dispatch. Each worker invocation still samples only
one bounded patch slice; status-zero work returns to the existing cooperative queue.
Revision/cancellation and scene structure revisions still invalidate stale results.
Ordinary lake/bucket edits and cached building-only occupancy keep their existing
single-patch paths. This changes scheduling, not water geometry or representation.

Native regression compares batch and serial snapshots byte-for-byte and checks
revision/epoch rejection and the request cap. The existing bucket regression passes.
Actual-world 1920x1080/cap60 west/east/return test passes normal bucket transfer,
snapshot restoration, full-footprint publication, cache reuse and resident bounds.
Initial coastal readiness: 6.019 s (previous 11.470 s); fresh east: 6.433 s
(previous 11.778 s); cached return: 5.375 s (previous 5.318 s), 576 cache hits.
Total test: 34.71 s. Inspected both destination captures without a new rectangular
seam. Evidence: `evidence/ocean_worker_batch/`. These are one-run measurements,
not sustained frame-time or thermal proof, and still NOT seamless loading acceptance.

The comparable cold and warm delays now point toward geometry rebuilding/publication
and admission as the next measurement target, rather than increasing sampling batch
sizes. Reusable mesh publication, durable nonresident edited regions, baked cold
loading, implicit-ocean map coverage, default-on opt-out world creation controls,
and complete world save/reopen remain unfinished. Existing saves are unchanged;
outside-world gameplay remains unsupported and must stay separately optional.


## Terrain-fitted world creation with optional coast - 2026-10-21

Worlds now defaults to the terrain-fitted regional recipe (preset 10019), with a
checked Surrounding ocean and beaches option. Enabled selects immutable terrain
profile 19; disabled selects 17 with the same two-settlement recipe. Saved-world
launches never apply these creation settings. Earlier five-site preset 10012 stays
available with its existing preparation recipe. No saved world was migrated.

Moved the existing terrain-lot/central-market review generation into the shared
production `tools/prepare_terrain_world.gd`; its review test now uses that same
implementation. It accepts the selected seed, prepares 12 northern buildings and
8 central-market buildings, their terrain-fitted streets and connecting road,
bakes cartography, performs the ordinary compound save, and compares exact block,
model/furnishing/paving and navigation signatures in a separate read-only process.
The launcher publishes only after both phases succeed. Failure/cancellation and
existing-save preservation remain enforced. The native navigation archive now
accepts profile 19 as well as 17/18, with storage roundtrip coverage.

Both full creation paths passed using browser-default seed 1703 at 1920x1080/cap60:
coast_creation_check_20261021 and inland_creation_check_20261021. Each has 20
buildings, 364 terrain preparation edits, two public locations and 443 sampled road
segments in its map metadata. Coast creation took 80.98 s and reopen 18.89 s.
The route check found zero trees overlapping the sampled road corridor. The
published coastal world then passed a separate 21.74 s actual-world ocean bucket
scoop/return and native snapshot check; initial local coast readiness took 5.4 s,
so the known loading delay is not resolved. The final bucket check was read-only;
it does not establish durable player ocean edits across process restarts.
Browser policy/layout and native navigation tests pass; Python preparation suite
passes 16 tests, including both coast choices and failure-before-publication.
Inspected browser, neighborhood overview, central street and coastal images.
Evidence: `evidence/coastal_world_creation/`.

Known gaps remain explicit: the newer recipe has not yet received all authored
mines/cellars, inland lake fills, meadow paths, parked vehicles and residents from
the older five-site recipe. Do not confuse the available coast choice with complete
world-content coverage. Building variety, exterior landscaping and broad world
quality are still drafts; one-seed creation does not qualify every seed or prove
sustained performance. Next coastal dependencies remain fast detail loading,
durable nonresident edited-region storage, full implicit ocean map coverage and
save/reopen of actual coastal edits. Outside-border gameplay is still unsupported
and must remain independently optional when implemented.


## Whole-coast map coverage and preparation - 2026-10-22

The M map now surveys the complete profile-19 ocean perimeter without allocating
water regions. A bounded native procedural source offers 68,544 map subsamples;
edited top-layer regions suppress the implicit sea and contribute their actual
stored surface instead. Lower pristine water beneath an edited top layer remains
represented. Terrain visibility still handles excavation and roofs. The fast
pristine-sea path uses the shared inclusive terrain page stride; an added-roof
regression caught and corrected an initially wrong stride before publication.

Visibility jobs accept up to 256 samples, but retain at most 16 full density scans
per slice; responses may be prefixes, with explicit raster prefix validation.
Unedited ocean samples use the generator shortcut. Ordinary 16-sample callers and
the strict raster accept API remain supported. Water cartographic revisions now
exclude pristine admission, sampling, retirement and cache restoration, while real
edits invalidate continuations. Raw quantity surveys retain their separate full
resident-data revision. Map cache namespace v2 avoids incompatible old rasters.

Native tests cover all sides/corners, zero water allocation, bounded sample batches,
stale edits, stable streaming revisions, removed top-water suppression, retained
lower water, bulk-vs-density visibility and terrain roof/removal. Legacy saved-lake
survey, exact amount accounting, restoration, visibility and raster checks pass.
Corrected a test-only double-submit predicate in the legacy visibility harness;
the request had succeeded but its second invocation incorrectly reported failure.

Actual-world 1080p/cap60 map: first cold water layer 17.211 s, fresh-process cached
layer 1.644 s with zero visibility queries; both use zero resident water regions.
Streaming admission did not rebuild the completed layer. Inspected the whole-world
map: ocean surrounds all edges, with the two settlements and connecting road intact.
The production preparation reopen phase now waits for terrain/water/block/model
map completion and successful cache write/read before publication. Its saved-world
check passed in 39.72 s with a water cache hit and no visibility scan. This validates
the new preparation gate against the existing staged world; it is not a second
complete terrain/building generation run. Evidence: `evidence/ocean_map/`.

Cold map work remains expensive after relevant edits/cache eviction and cached
opening still scans procedural source points. Incremental map updates or a stable
native procedural identity can improve that without weakening edit correctness.
Coastal detail loading, durable nonresident edited water, full player-edit process
save/reopen, older authored-content integration and optional offshore gameplay
remain open. This change establishes regional map coverage, not world completion
or sustained laptop performance acceptance.


## Ocean player-edit persistence — 2026-10-22

The previously open basic fresh-process ocean-edit save/reopen check now passes.
`tools/check_ocean_persistence.py` clones the prepared coastal world to a unique
`ocean_persist_*` slot, never overwrites its source, and runs two sequential
1080p fullscreen/cap60 game processes. The first uses normal gameplay mouse input
to scoop exactly 1 m³, verifies local occupancy changed, saves the compound world
and completes durable shutdown. The second opens that slot and verifies the full
bucket, edited-region ownership and all 48 surrounding depth samples after coastal
residency has republished. Durable shutdown succeeds again. Evidence is in
`evidence/ocean_edit_reopen/`; runs took 16.28 s and 7.84 s respectively. These are
whole harness durations, not frame-time or loading benchmarks.

This is persistent gameplay evidence, not merely a native snapshot roundtrip. It
covers one coastal scoop and inventory conservation across restart; it does not
establish exhaustive bucket, terrain/building replacement, save-failure or large
edited-coast coverage. No runtime fix was required for this case. Durable eviction
of edited water remains unimplemented, coastal loading remains slow, and authored
world-content coverage and outside-border gameplay remain open. The reproducible
check defaults to the existing prepared coastal fixture and accepts --source for
another compatible prepared coastal slot.


## Edited-coast capacity failure — 2026-10-22

A short native residency-policy probe now reproduces the previously unmeasured
edited-water scaling limit. `tests/ocean_edited_scaling.gd` intentionally exits 1
while the requirement fails; this is not a passing regression or accepted baseline.
It admits near-coast regions, invalidates one tiny AABB per separated site through
the production API, then moves focus inland and drains bounded retirement calls.
The invalidation halo touches eight regions per site; each site pins 144 regions
including pristine neighbors. At site 26, admission hits the 4096-region limit;
3744 remain after retirement, occupying 34,265,088 native cell bytes. The pristine
control performs all 80 stops and returns to zero resident regions without a
capacity failure. Evidence: `evidence/ocean_edited_scaling/`.

This is a storage-policy test, intentionally without terrain sampling, contacts,
meshing or rendering. It does not establish real-game memory usage or FPS, nor
claim that 26 bucket clicks reproduce it (terrain invalidation has a larger halo).
It isolates retained edited ownership as the cause rather than terrain-generation
or GPU cost. The 1200-region post-travel diagnostic budget also fails at site 9;
capacity exhaustion is independent of that chosen diagnostic budget.

Required next implementation: durable edited-water region paging, integrated with
compound world-save checkpoints. Raising MAX_REGIONS, evicting edits into the
pristine cache, or keeping an unbounded second map in RAM are not fixes. Follow
`OCEAN_EDITED_STORAGE.md` for the exact consistency and acceptance requirements.


## Native water region transfers — 2026-10-22

Implemented the first required paging primitive in NativeRegionalWater:
`capture_region_snapshot` exports one edited ocean region using the existing strict
v10 water codec; `restore_region_snapshot` installs an absent region only after
coordinate, size/count, empty catalog, quantity, ownership and revision validation.
The importer refuses occupied/cached keys and active publication/fill, validates
before mutation, preserves quantities and vacancies, and queues a reconstruction
halo. The caller explicitly chooses whether cached occupancy has a matching terrain
identity; otherwise it queues resampling without changing authoritative quantities.
Empty edited regions remain real records, never absence/regeneration.

Native checks pass for actual sampled-and-edited sea, exact packet and quantity
roundtrip, duplicate/stale/wrong-coordinate/truncated/inconsistent-quantity rejection,
unchanged live state on failure, vacancy preservation and empty overrides. Existing
ocean residency and full-coast map checks also pass. Debug and release extensions
were rebuilt with pinned Zig and prebuilt godot-cpp (no SDK recompilation).
Evidence: `evidence/water_region_transfer/`.

This is a native prerequisite, not completed paging: no live eviction is enabled
and the edited-coast scaling failure remains. Durable blob/checkpoint storage,
compound-save integration, bounded asynchronous transfer coordination, unloaded
map and far-view representation remain required before safely enabling retirement.


## Durable water blob/checkpoint store — 2026-10-22

Implemented NativeWaterRegionStore as a serialized native I/O owner. It validates
edited-region packets, writes immutable SHA-256-addressed blobs, and publishes an
immutable sorted coordinate/digest checkpoint only after validating its referenced
blobs. Windows writes flush, read back for verification, then rename without
replacement. An exclusive directory handle prevents competing writers. No mutable
current-world pointer is stored here: selecting a water checkpoint must belong to
the compound world archive, preserving older saves when newer unsaved blobs exist.

Tests pass for publishing original and empty-override versions, reopening the store,
reading both checkpoints byte-exactly, exclusive-writer rejection, malformed and
mismatched region rejection, duplicate catalog rejection, missing checkpoint and
corrupt blob failure, refusal to overwrite corrupted content-addressed identity,
and continued readability of the prior checkpoint after newer data fails. Native
region-transfer and ocean-map regressions also pass. Both water DLL targets rebuilt
against prebuilt godot-cpp. Evidence: `evidence/water_region_store/`.

This is not runtime paging yet. No live world eviction or new save format is enabled.
The store is synchronous and must run on the planned I/O worker, never gameplay's
main thread. It bounds packets to 8 MiB and checkpoint metadata to 65,536 entries;
currently each checkpoint publication validates all references and each read parses
the selected manifest. Runtime integration needs bounded/incremental coordination
and retained manifest indexing. Checkpoint reference retention and garbage collection
are not implemented, so unreachable blobs currently remain on disk. Compound-save
integration, stale transfer guards, map/far presentation of unloaded edits and the
edited-coast scaling gate remain open and required.


## Bounded native water I/O worker — 2026-10-22

Added NativeWaterRegionIO around the immutable region store. One native worker
per coordinator accepts bounded writes and checkpoint reads, returns ticket/epoch/
coordinate-tagged acknowledgements, and retains reservations until results are
consumed. Read jobs reserve the maximum 8 MiB packet; configuration caps outstanding
requests at 32 and payload reservations at 64 MiB. Reservations cover queued/result
payloads, not total decoder/OS process memory. Stale epochs clear pending/completed
work and discard active completions; an already executing immutable write may leave
an unreachable blob but cannot change any selected checkpoint. Close joins the
worker and clears reservations. No scene or live-water pointers cross threads.

Native test passes for durable asynchronous write/read, exact packet restoration,
backpressure including unconsumed completions, cancellation, old-epoch rejection,
new-epoch success, explicit missing-checkpoint failure, reservation high-water bound
and joined shutdown. Evidence: `evidence/water_region_io/native.log`. Debug/release
DLLs rebuilt with prebuilt godot-cpp. No runtime eviction is enabled yet.

Save-path inspection confirms `terrain_backend._apply_components` already resolves
`serialize_snapshot` on its ordered worker, while `NativeRegionWorldArchive` wraps
compound publication for block/model stores. Water checkpoint selection must join
that compound archive transaction; it must not be stored as a separate mutable
current pointer. Remaining work: checkpoint metadata/index and retention, provider/
archive integration with legacy snapshot migration, acknowledgement-guarded region
eviction and restoration, unloaded map/far surfaces, and the failing edited-coast
scaling/actual-world travel gates. This worker is a prerequisite, not a claim that
those gates now pass.


## Bounded water checkpoint index — 2026-10-22

Region reads now retain one verified packed checkpoint manifest and binary-search
its sorted keys, instead of reading/parsing the full manifest for every region.
The retained index is bounded to 2,621,484 bytes including its identity (65,536
entries); switching checkpoint replaces it and closing releases it. Blob reads
still verify SHA-256 and region payload validation on every read. Once verified,
immutable checkpoint metadata stays trusted for the lifetime of its cached index;
external manifest modification is detected on reloading the index, not on each hit.

Added checkpoint_page with at most 256 coordinate/digest entries per call and strict
cursor bounds, for future bounded streaming/map admission. Tests verify exact
membership, repeated-read reuse without additional index loads, cursor/size limits,
index bound, corrupt-blob rejection despite cached membership, and existing worker
behavior. Evidence: `evidence/water_checkpoint_index/`. Both native DLL targets
rebuilt. Initial index loading still validates the complete bounded manifest on the
I/O owner; this is not a main-thread runtime API. Checkpoint publication still
validates all references. Live world checkpoint/provider integration, retention/GC,
eviction, unloaded edited-water rendering and scaling gates remain unfinished.


## Worker checkpoint publication and compound archive proof — 2026-10-22

NativeWaterRegionIO now accepts immutable packed coordinate/digest submissions for
checkpoint publication on its existing bounded worker. Checkpoint jobs share queue
limits and cancellation with region transfers, reserve submission bytes plus 8 MiB
for validation work, and return a ticket/epoch-tagged checkpoint acknowledgement.
Caller packed-array mutation after submission cannot modify the job. Reservation
accounting is a payload/work allowance, not a total-process memory cap.

`water_checkpoint_archive.gd` passes using the actual NativeWorldArchive codec and
durable publisher with synthetic terrain/inventory sections and real water packets.
It verifies region acknowledgement before checkpoint publication, queue backpressure,
immutable submissions, old canonical preservation while newer blobs exist, missing
blob rejection leaving the canonical unchanged, and canonical/backup selection of
matching old/new water and inventory markers. Existing region-I/O tests pass.
Evidence: `evidence/water_checkpoint_archive/`. Both DLL targets rebuilt.

This proves the native transaction composition, not gameplay provider integration:
synthetic terrain/inventory markers are not full gameplay snapshots. The actual
lake provider still saves its monolithic v10 snapshot and cannot evict edits. Next
required integration remains a checkpoint-bearing water component format with
legacy migration, archive/provider and clone-tool support, safe acknowledged
unloading, unloaded map/far representation, retention/GC and actual-world travel
and save/reopen checks. The edited-coast capacity regression remains failing.


## Checkpoint-bearing water component adapter — 2026-10-22

NativeWaterRegionStore now publishes a TFWS v1 component: a 48-byte header holds
its immutable checkpoint identity and the length of an embedded water snapshot.
Edited ocean records are published to that checkpoint; ordinary/pristine records
and the lake catalog remain embedded. Source partitioning is native and preserves
all exact quantities, vacancies and contacts. No save selects this component until
all referenced blobs and checkpoint publication succeed. Expansion verifies the
checkpoint and packets, rejects resident/archive ownership overlaps, and rebuilds
the original validated snapshot; ordinary legacy snapshots and catalogs remain
readable. Both methods operate on private copies, not live gameplay stores.

Tests pass for exact original/empty versions across reopen, malformed lengths,
missing checkpoint failure, overlap rejection, ordinary legacy passthrough and
actual terrain-sampled/edited ocean byte-exact restoration (not just synthetic flat
records). Evidence: `evidence/water_storage_snapshot/`. Debug/release DLLs rebuilt.

The adapter is not enabled in the gameplay provider yet. Its eager expansion is a
compatibility bridge bounded by the existing 4096 resident region limit, not the
final large-world load algorithm. Publication and expansion belong on a worker;
load must subsequently become metadata-first before enabling live eviction. The
component header relies on the enclosing world archive checksum for integrity.
Required next work: hook component codec/validator/preparer and storage path into
world persistence, copy .water dependencies in clone/backup tools, durable-reference
retention/GC, metadata-first loading, guarded retirement, unloaded map/far visuals,
and the edited-coast capacity plus actual-world travel/save gates.


## Gameplay checkpoint-backed save/load enabled — 2026-10-22

Connected the native TFWS adapter to both terrain backend compound-save paths
(frozen publication worker and ordered synchronous shutdown save), before outer
archive publication. Loads expand checkpoint components on the loading worker
before existing addon validation/preparation. Missing/invalid sidecars fail loading
with writes disabled; failed checkpoint conversion prevents canonical publication.
Legacy non-checkpoint loads remain unchanged. Actual edits use the existing native
runtime and bucket path; this changes persistence only, not water behavior.

The .trw.water sidecar now follows clone_world's staged dependency copying before
canonical publication. Four clone-cache/dependency tests pass, including preserving
an existing destination's edited water. An isolated prepared-world copy passes the
actual 1080p/cap60 gameplay scoop/save/restart test: exact 1 m³ bucket quantity,
48 local depth samples and edited ownership restore, and the canonical component
is explicitly asserted to contain TFWS. Whole harness times: save 19.06 s, reopen
8.29 s. Cloning that checkpoint-backed save and reopening it also passes in 7.99 s.
Evidence: `evidence/water_checkpoint_gameplay/`. Source player worlds were untouched.

This closes real provider/save-path integration and dependency cloning. Eager load
still expands all water into the existing resident store; therefore capacity
exhaustion is NOT fixed and live eviction remains disabled. Next: metadata-first
restore, resident/unloaded ownership and acknowledgements, far/map representation,
reference-aware garbage collection, failure injection at the gameplay load/save
boundary, and the previously failing edited-coast scaling plus travel regression.
New checkpoint-backed saves require this updated build and their .water directory;
backups must preserve that directory alongside .trw/.bak and other dependencies.


## Production water persistence failure guards — 2026-10-22

Added a short headless failure-injection check invoking the actual terrain backend
_load, _save and _publish_frozen paths against an isolated compound archive with
real native terrain and checkpoint water. An exclusive sidecar lease, corrupt blob
and missing checkpoint each prevent loading and disable writes; attempting save
after failed load preserves canonical bytes. Repairing the dependency restores
successful loading. Injected save-time sidecar lock failure reports unsuccessful
frozen publication and leaves the canonical archive unchanged. This validates the
production backend boundary, without claiming OS power-loss testing or a graphical
error-screen review. Evidence: `evidence/water_storage_failure/`.

Also corrected the checkpoint writer to preserve valid legacy lake-catalog payloads
already accepted by the reader/validator. Invalid payloads still fail. Legacy
catalog read/write and snapshot roundtrips pass after debug/release DLL rebuild.
Live edited-water eviction and metadata-first restoration remain the next required
capacity fix; these failure checks do not change current resident-region limits.


## Selective archived-water metadata admission — 2026-10-22

Added native describe_water_snapshot and checkpoint_window APIs. Description
validates the TFWS/base/checkpoint metadata and disjoint base/archive ownership,
returns the embedded base and explicit deferred checkpoint identity, and explicitly
reports blobs_verified=false. It does not silently equate metadata membership with
verified blob availability. Window queries binary-seek the x range, inspect at most
1024 records and return at most 256 coordinate/digest references per invocation;
continuations are indices into the immutable checkpoint. Blob read validation is
unchanged and unavailable blobs still fail rather than becoming empty water.

A 6000-entry synthetic manifest (deliberately without blobs) proves metadata can be
queried beyond the 4096 resident-region capacity without allocating those regions.
The exact selected window has 606 entries; 3000 records are inspected across bounded
calls and no duplicates occur. Real single-region checkpoint metadata also passes.
Synthetic metadata is not evidence of 6000 durable water edits or render performance.
Existing snapshot compatibility and production failure-guard checks pass. Evidence:
`evidence/water_metadata_window/`; debug/release native DLLs rebuilt.

Gameplay still eagerly expands checkpoint water. Required next step is native live
resident/deferred ownership and acknowledgement guards, then load-provider switching,
streamed blob admission, map/far-view handling and save capture of deferred references.
The metadata API alone must not be enabled as a partial load that omits unknown edits.
Live eviction, capacity exhaustion, reference retention/GC and travel verification
remain unfinished.


## Save merge preserves deferred edited-water references — 2026-10-22

Added native merge_water_snapshot(resident, inherited_checkpoint). It starts from
an immutable inherited manifest, replaces only resident edited-region entries,
retains unloaded references including explicit empty overrides, and publishes a new
checkpoint without mutating the inherited one. Pristine/ordinary resident overlap
with inherited edited ownership is rejected. Missing inherited metadata or blobs
aborts publication. No inherited region is reconstructed into the resident water
store during merge, though publication still validates referenced blobs sequentially
on the worker. Existing publish_water_snapshot now uses this same merge path with
no inherited checkpoint.

Tests pass for distant reference preservation, a new local edit, exact empty-region
replacement, no duplication, no-resident-edit save identity, old-checkpoint
preservation, overlap/missing-checkpoint failure and exact totals after compatibility
expansion/reopen. Production failure guards and the actual 1080p/cap60 gameplay
scoop/save/restart also pass (whole runs 16.95 s / 8.14 s). Evidence:
`evidence/water_deferred_save/`; both native DLL targets rebuilt.

This supplies the save operation needed by future selective residency; live gameplay
still expands all archived edits and passes no inherited deferred index. Next required
work remains native resident/deferred ownership, acknowledgement-guarded retirement,
selective runtime admission, map/far visuals and reference-aware storage cleanup.
The edited-coast exhaustion test is still not resolved. Publication's full-reference
validation is also an explicit scaling cost to address without weakening integrity.


## Native deferred-water identity guards — 2026-10-22

NativeRegionalWater can now register bounded batches (256) of deferred region keys
and exact blob digests, up to 65,536 references, atomically rejecting resident/cache
overlap, duplicate input and identity conflicts. Repeated identical batches are
idempotent. Deferred keys block procedural ocean admission and generic region
allocation. Region restoration hashes the packet against its deferred identity
before mutation, then atomically replaces that reference with resident ownership.
A bounded metadata export exposes deferred references for the save merge path.
Whole-world restoration clears/swaps this state correctly. Legacy whole snapshots
and frozen captures fail closed while deferred references exist, preventing a
partial resident-only save from silently losing distant edits.

Tests verify exact procedural footprint exclusion (415 allocated rather than 416),
registration atomicity/conflicts, failed capture, wrong-blob rejection, exact single
admission, metadata export and deferred clearing during world replacement. Existing
residency and deferred-save checks pass. Evidence: `evidence/water_deferred_ownership/`.
Debug/release DLLs rebuilt. An initial test queried a nonexistent request status key;
that ineffective assertion was replaced with exact resident/pending counts before
recording final passing evidence.

This state is not installed by gameplay yet. No automatic eviction is enabled.
Before switching: add unavailable-overlap edit admission, guarded durable retirement,
selective provider restore/save handoff, map and far/near visuals for unloaded edits,
and actual-world travel/capacity checks. Existing query/depth paths do not yet expose
complete pending semantics for unloaded regions, so treating this primitive alone
as a playable selective loader would be incorrect. Capacity exhaustion remains open.


### Deferred water edit admission (2026-10-22)

Native water now exposes a spatial deferred-overlap check using ordered region
row lookups. Placement/refill, bucket targeting, removal brushes, bounds removal
and initial filling refuse operations crossing deferred data before changing
resident quantities. Terrain edit admission checks the same bounds with the
terrain invalidation halo. This adds no region sampling or loading on its own.

The targeted test mixes a resident region with its deferred neighbour and checks
that removal, brush, placement and filling cannot partly mutate the resident
water. Normal in-world scoop/save/reopen also passes (18.07 s / 8.72 s whole test
runs, not frame or loading benchmarks). Evidence: `evidence/water_deferred_edit_guard/`.
Both native DLL configurations rebuilt. These are correctness checks, not new
visual acceptance or a capacity fix.

Still required before selective gameplay loading: building mutation admission,
loading requests/retries, guarded durable retirement, provider save/load handoff,
map and distant visual handling, and actual edited travel/capacity proof. Live
unloading remains disabled; the documented edited-region capacity failure is open.


### Building admission over deferred water (2026-10-22)

Native block edits now check an admission callback after staging and before any
publication. LakeWorld connects it to deferred-water overlap in world coordinates.
The same gate covers undo/redo, authored resident-region replacement and combined
prefab commits. Ordinary loading of an identical saved building region remains a
paging operation rather than a new solid replacement.

Tests prove mixed block batches do not partly commit, blocked undo retains its
history, resident replacement leaves data unchanged, and edits resume after water
loads. The combined prefab regression verifies rejected placement refunds inventory
and preserves all attached models, then successfully places again. This test caught
and fixed a pending-transaction cleanup bug on admission rejection. Evidence:
`evidence/water_building_admission/`. Debug/release structures DLLs rebuilt.

Live water eviction remains disabled. The next required work is verified durable
retirement and selective runtime loading/save handoff, including map/far visual
preservation. The edited-coast capacity failure remains unresolved.
Integrated normal-world scoop/save/reopen also passes (18.62 s / 9.52 s harness runs; not performance acceptance).


### Verified edited-water retirement primitive (2026-10-22)

NativeWaterRegionStore now issues an immutable native receipt only after successful
verified publication/read. The receipt holds coordinate, exact packet and digest;
script-created empty receipts are invalid. The bounded I/O worker passes these
receipts back with its existing epoch/ticket result. NativeRegionalWater retirement
requires matching revision and byte-identical current region, refuses active mesh
publication/fill, then replaces resident ownership with the durable digest. It
releases cell/contact storage and schedules halo mesh retirement through the normal
publication path. It does not put edited regions in the pristine RAM cache.

The native regression exercises worker write/read, stale revision, changed-packet
rejection even with a current revision, exactly-once retirement, exact quantity
reload, empty overrides, and failed publication without a receipt. It also publishes
initial geometry and verifies retirement clears its picking cache. Existing I/O and
merged-checkpoint save tests pass. Ordinary in-world save/reopen passes (16.20 s /
7.85 s whole harness runs, not performance acceptance). Evidence:
`evidence/water_region_retirement/`. Both native configurations rebuilt.

This is not yet live gameplay eviction. Runtime must retain the owning store,
reject wrong-epoch completions, release consumed receipt buffers, preserve all
unloaded references in compound saves and account resident versus archived amounts.
The receipt proves a verified blob write/read, not compound-save publication or
protection against later external file deletion. Retention/GC must respect these
references. Selective loading, map/far visual preservation and the actual edited
travel/capacity acceptance remain required. No increase to resident capacity.


### Mixed resident/deferred water save handoff (2026-10-22)

Water storage capture now freezes deferred digest membership alongside resident
records. Worker serialization emits a bounded TFWT v1 transient handoff (24-byte
header, ordinary resident snapshot, sorted 40-byte key/digest records; at most
65536 references and 64 MiB total). Capture reservation includes metadata. The
production component validator checks this handoff, including disjoint ownership,
strict ordering, domain, sizes and header. Legacy direct capture still refuses to
silently omit deferred records. LakeWorld capture selects the complete handoff.

The save store verifies every referenced blob, merges resident edits and publishes
the existing TFWS checkpoint component. TFWT is explicitly rejected as a canonical
load format. The production backend test covers frozen capture after retirement,
a subsequent live edit, compound publication/reopen, byte-identical region contents,
and a corrupt unloaded blob preserving the previous canonical save. Existing
ownership/storage snapshot checks pass. Evidence: `evidence/water_streaming_save/`.
Both native configurations rebuilt.

Runtime eviction is still disabled. An active loader must share/coordinate the
sidecar owner with saving (the existing backend currently opens its own exclusive
store); selective loading, map/far representations, quantities and bounded retained
receipt memory still need integration. Eager reopen retains its existing capacity
limit. Passing this save test does not resolve the edited-coast scaling failure.
Normal in-world scoop/save/reopen also passes (16.66 s / 9.94 s harness runs; not performance acceptance).


## World-content milestone resumed — 2026-10-22

Following the user's request to move forward beyond water, stop expanding water
scope now. Keep accepted static bucket/lake gameplay and optional default-on coast.
Automatic edited-ocean eviction remains disabled; its capacity failure is explicitly
open in OCEAN_EDITED_STORAGE.md. Return before large-world readiness qualification,
or sooner if ordinary play reaches the cap or risks saved edits. Preserve tested
native retirement/save work; do not discard or call it finished.

Next deliverable: one connected cellar cottage in the default terrain-fitted central
settlement, with excavation in the master plan before building publication, a working
entrance/ladder/storage route, and fresh-process persistence. No ambient cave network.
Planning and placement checks alone do not establish human or visual acceptance.
After this, remaining regional locations/roads and coherent exploration remain the
priority; ocean micro-optimization must not silently resume as the main milestone.


### Default market cellar integrated — 2026-10-22

One of the eight central-market cottages now uses the existing cellar/ladder/chest
prefab. The terrain-lot planner distinguishes surface grade from underground prefab
origin, keeps the approach at surface grade, and appends underground excavation to
the master earthworks after surface/road grading and before any building placement.
No runtime generation processor, new water work, or ambient cave network was added.

Native combined checks pass: exactly one cellar, excavated interior, matching street
approach grade, supported foundations and intact connecting roads. Full default
coastal generation and fresh-process reopen pass in the separate save slot
`market_cellar_42_20261022` (seed42/gen19,20 buildings,2 public places,441 map road
segments). Existing saves were not modified. Actual player movement in that saved
world passes street approach, steps, opening the door, entering, ladder descent,
climbing back out and return to the street, in 44.18 s total test runtime. The test
uses temporary/read-only mode and discards door/player changes.

Images were inspected. Initial preparation captures had an inventory overlay;
future capture code closes it. The follow-up approach shows a supported cottage
entrance, while the underground capture confirms masonry walls but is close to the
ladder. These do not establish complete room art acceptance: the cellar remains
plain, storage interaction was not newly tested, and no human review or sustained
frame-time qualification is claimed. Existing furnished-region snapshot contents
match after reopen. Evidence: `evidence/market_cellar_world/`.

Next world-content work stays on coherent regional exploration and missing locations,
including the owned mine and other connected destinations. Retain the water return
criteria above; do not silently restart ocean optimization as the main milestone.

### Generated cellar chest interaction — 2026-10-22

Extended the actual saved-world player route to walk away from the ladder, open
its cellar chest through E, deposit three stone through the storage UI, withdraw
three, and compare both inventories exactly. The player walks around to the
ladder's climbing side, climbs out and returns to the street. This passes in the
existing generated market save at 1920x1080/cap60 in temporary read-only mode.
Evidence: `evidence/market_cellar_storage/` (console, harness result and room image).

Two failed test iterations are retained: granting fixture inventory after opening
storage correctly rejected a stale revision; refreshing the fixture UI resolves
that. A direct return waypoint intersected the ladder; the route now walks around
it. Neither required weakening runtime validation or changing gameplay code.

The room image was inspected: chest and masonry are visible, but the room remains
plain and the development HUD is visible. This is not human/art acceptance or a
performance qualification. The harness currently uses the development tool mode;
normal gameplay-mode parity and a fresh-process deposit/save/reopen on a disposable
world copy remain required before closing the storage milestone. No user save was
modified and no persistence claim is inferred from the inventory roundtrip.

### Generated cellar storage persistence closed — 2026-10-22

`tools/check_cellar_persistence.py` clones the generated market save, including
regional sidecars, into a new `cellar_persist_` slot. Both graphical processes use
1920x1080/cap60 and normal gameplay construction mode. The first walks from the
street through the door and ladder, opens the actual cellar chest with E, deposits
three fixture stone through its UI, and saves through normal compound publication.
The second opens that snapshot read-only, compares exact chest and player inventory
packets, repeats the route, and verifies the reached chest identity and native
removal protection. Both pass. Source canonical SHA-256 remained unchanged.
Evidence: `evidence/market_cellar_persistence/`.

The first reopen harness omitted --snapshot-readonly while using temporary mode,
which created a fresh world rather than loading the clone; that failed log is
retained. Correcting the harness establishes the persistence result without a
runtime change. An already-open saved door is used without toggling it closed.

This closes the previously listed cellar storage interaction/gameplay/persistence
check. It does not close the unrelated legacy shutdown-drain/ID-reuse regression,
room art/human acceptance, global storage scaling or sustained performance. Continue
connected regional destinations and the owned mine; keep those open requirements
visible rather than extending water work or polishing this room indefinitely.

## Bundled generation verification — 2026-10-23

The new engine-owned generator created, reopened/verified and published
exported_world_42_20261023 from an executable beside its exported PCK and libraries,
without a source-project path or runtime Python. See WORLD_WORKFLOW_REDESIGN.md and
evidence/native_world_generation/exported_generation_run.json. Clean-machine
release-template installation remains unverified. This closes the bundled runtime
creation dependency gap, not the larger native/compute/storage/vegetation rewrite.


2026-10-23 rewrite follow-through: generator layout options, native coastal preview,
lot-fitting CPU reduction, and seed0 road-exit correction are implemented. Details
and retained failures: WORLD_WORKFLOW_REDESIGN.md, "Generator options and route
correctness". Newly discovered missing generated lake initialization is being
integrated before broader world review. All previously open rewrite items remain
open until their stated evidence exists, including far tree shadows and vegetation
owner-publication continuity; irregular scattering alone does not close them.


2026-10-23 continuation: distant canopy shadow substitutes and explicit interrupted
publication recovery now have targeted/integrated evidence in WORLD_WORKFLOW_REDESIGN.md.
This supersedes their earlier wholly-unimplemented status. Native worker capture
scaling and sustained travel performance still need evidence; shadows remain an
approximation on terrain. Generated lakes now persist through fresh-process reopen,
but inland map preview and broader basin admission remain open. Next dependency:
vegetation streaming/publication continuity, preserving native interaction and stable
harvest IDs. Close it only with moving-view and edit/removal regression evidence.
All other listed full-rewrite requirements remain open.


2026-10-23 workflow continuation: selected-world photograph/settings display and
manual photo refresh are implemented; cold read-side model metadata writes were
found and corrected by moving cache baking to save publication. Integrated cold
capture and native bootstrap checks pass, but packaged end-to-end creation with
these changes is still running. Generation now exposes actual stage/counter progress.
Newly identified pipeline gap: offline creation reuses interactive publication for
hundreds of grading sections, repeatedly building intermediate terrain. Offline new-world grading now applies identical native packets before first mesh
admission; full archive equivalence and actual bake/reopen pass for seed1703.
Details, remaining bundled coverage and limits are in WORLD_WORKFLOW_REDESIGN.md. Do not close earlier large
edit/mining latency, compute, map/content or storage-capacity requirements from this.


2026-10-23 cache handoff: preparation and play now share the bounded terrain mesh
cache. Verified edited-map raster publication transfers the preparation key to the
playable world. Independent-worker mesh parity and actual saved-world map reuse
pass; see WORLD_WORKFLOW_REDESIGN.md. These close the identified handoff omissions,
not whole-scene loading time, compute generation, complete preview layers, storage
capacity or populated travel. Keep the earlier mining first-response failure open.


2026-10-23 preview coverage: inland lakes are now present alongside ocean, roads
and building footprints, using shared generated catalog fitting and bounded native
surface surveys. Two actual saved-world map comparisons pass within one regional
pixel; all layout preview caches pass cold/warm parity. The full-volume preview
candidate failed its15s gate and was removed. See WORLD_WORKFLOW_REDESIGN.md.
POI planning/preview, broader admission and the other full rewrite requirements
remain open. The surface preview does not alter static water gameplay.

## Firearm and optional structural destruction — 2026-11-01

Installed source and package include the existing animated carbine, travelling projectiles, zombie firearm impacts, explosive barrels using the volumetric mining edit pipeline, individual simulated block debris and a saved optional integrity toggle (off by default). Source and actual root executable each pass 33 creation and 11 fresh-process restore checks, including two real shots igniting a barrel and exact interrupted-blast resumption. Native/animation checks pass 66; native storage/support 46 per variant; melee timing/durability 27/21; quests 53 per variant. Combined native artifacts are committed in 579a21c1. The existing executable with PCK 4295d8f9717cda70175cba36671fc10b259f39e0b8b6454f2fed6211d3a14afe passes strict sampled memory gates and zero pointer captures; rifle/reload/blast/crater images are reviewed. Scoped engineering verification is complete; user visual review remains separate. Local support bounds and temporary debris limits remain explicit. See [COMBAT_DESTRUCTION.md](COMBAT_DESTRUCTION.md) and [the combat issue](../issues/explosive-combat/README.md).

## Ranger automatic assault rifle — 2026-11-01

New original CC0 rifle body/magazine/icons and 0BSD authoring/runtime code are implemented, with reused rig actions and retimed recoil. Hold LMB fires at100ms intervals; RMB aims; R reloads Ranger cartridges into an independent30-round magazine. Native snapshot v3 preserves both weapon types and migrates v1/v2. Source combat51+12, native53 per variant, animation/state79 and melee27/21 pass. Final model/aim/reload/grip previews are reviewed, including corrections to an obstructed initial aim and geometry connection gaps. Source9b12130f and combined native artifacts b4d1c063 are installed. The actual root executable passes 51 combat + 12 fresh-process reopen checks in reports/combat_world/20261101T202958692951Z with PCK1229d8b836902aa74c67352997ecfb0fc17a58c878c46e6c30b4f93f446da881 and all14matching DLLs. Final in-game idle/aim/reload/fire images are reviewed; strict sampled resource gates and zero-pointer-capture assertions pass. Requested authoring/integration/package verification is complete. User visual/balance acceptance remains separate. See [Ranger issue](../issues/ranger-assault-rifle/README.md).

## Dev Bag full-stack shortcut — 2026-11-01

Shift-click now grants the registered full stack, including 999 rounds for either ammunition type; normal clicks retain the quantity box. Stack definitions are shared with native inventory registration. Source `a10207af` is installed. All 12 focused checks pass in the actual executable using mouse events and Shift input, including atomic capacity rejection and zero pointer captures. Report: `reports/dev_bag_shift/20261101T204445/run.json`; PCK `c0e972a0edeec4f99d35b0af028d6355f161e89f3f85e7e57723ecb000cc6f98`, with fourteen matching DLLs. Packaged UI reviewed; no requested implementation or installation work remains. See [Dev Bag issue](../issues/dev-bag-full-stack/README.md).

## Frontier expedition and physical hit reactions — 2026-11-02

Seed-1703 generation, near-trader spawn, Quests/Trade, one-time supplies and
saved outbound/wait/unfinished-return are implemented. Final installed executable
passes 48 mine-trip/13-rifle-kill/return/reward/save checks and 10 exact fresh-process
quest/inventory/car restore checks. Native artifacts are committed in `0ff09b8a`.
Trader landing and regional connector fixes preserve approved geometry/collision
limits. Matching package hit recovery passes 31 actual-model checks with inspected
multi-angle images; stale corpse-contact correction passes support/walk-over and
the streamed mine trip. Resource peak 4.08 GiB private commit reaches the warning
but stays below the provisional 6 GiB cap; dedicated GPU is 1.66 GiB. Offscreen
p95 22.162 ms/worst 122.188 ms is not foreground smooth-frame qualification.
Return to focused populated profiling for performance headroom and player feel.
Seeds 8147/91823 still fail safe road
crossing/cut-fill admission; corridor/site planning and successful world publication
are required before claiming broad generator reliability. Continue the
[existing expansion contract](GAMEPLAY_EXPANSION.md#frontier-expedition-continuation--2026-11-02-installed-scoped-verification)
and [package evidence](../issues/gameplay-expansion/frontier-evidence.json);
none of the earlier expansion backlog is silently closed.

## Optional modular audio — 2026-11-03

The NOX-based audio foundation and first playable slice are integrated: replaceable
data packs, bounded playback, surface footsteps, forest ambience and fire loops.
See [audio scope, verified evidence and required follow-up](AUDIO_STATUS.md).
Listening acceptance, full environment/vehicle/character/combat adapters, precise
acoustics and representative large-world performance remain open there.
The [footstep onset correction](../issues/footstep-delay/README.md) reduces the
initial travel threshold and removes the terrain-worker playback wait; player
listening acceptance remains pending.

## Torch attack integration — 2026-11-04

A separate 1.10-second torch strike is authored for player review, with an
editable Blender source and first-person/side preview. Candidate 01 was rejected
for arm deformation and weak motion. Revision 02 keeps the elbow low, preserves
arm roll, and adds continuous strike timing and torso/free-arm support. All 15
scoped checks pass across 133 poses, including actual shoulder/sleeve skin; the
rejected baseline fails four expanded checks. [Revised preview and evidence](evidence/torch_attack/revision02/README.md);
[issue, comparison and remaining review](../issues/torch-attack-motion/README.md).
User requested revision 02 integration for first-person use and explicitly
deferred third-person fixes. The runtime now loads the unchanged reviewed clip;
hold left mouse for blunt melee with one contact at 0.433 s and 1.10 s total
recovery. [Gameplay qualification](evidence/torch_attack/integration/README.md)
covers real block/zombie damage, cancellation and held input. Third-person uses
the shared functional clip but remains unapproved art: resume on a requested
third-person art pass, retain first-person/contact behavior, and obtain
multi-angle playback acceptance. Existing carry-hand review also remains open.

## Generic-item hold/use candidate — 2026-11-04

A review-only palm-up hold, equip and lift/use is authored on the existing R11
rig. The preview shows the existing book and bread plus a neutral object in the
hand; actual underside fitting and 24 scoped checks cover attachment/contact,
453 key/half-key poses and endpoint continuity. [Preview, provenance and review contract](evidence/item_use/README.md).
User requested retaining/integrating the committed baseline `bc5de4ae` despite
its stiff hand, then improving it separately. The unchanged baseline is now
loaded by runtime: visible existing meshes/fallback, one native use at gesture
completion, cancellation and original inventory/drop ownership are implemented.
[Integration checks and the separate trader-UI check limit](evidence/item_use/integration/README.md).
[Hand-pose issue / required next review](../issues/generic-item-hand-pose/README.md).
The [articulated revision 02 preview](evidence/item_use/revision02/README.md)
is authored separately: subtle finger readjustments, wrist flex/roll and a free-hand
approach. Its 28 scoped checks pass across 555 poses; earlier contact failures are
retained. After review the user preferred the first animation and explicitly
requested keeping it active. Revision 02 remains an archived rejected comparison.
Baseline stiffness remains known; further tuning is deferred until new feedback.
Any future replacement needs comparative visual acceptance and live checks.
Closed-book/whole-food
presentation is still the simple scope; page turning/biting are not claimed.

## Weapon audio default — updated 2026-12-12

The Weapons slider now defaults to 37% instead of 80% when no preference is saved.
Shots, explosions and both PX9 reload recordings follow Weapons, which still
feeds Effects. Impact cues and the recordings' individual gains are unchanged.

The November storage denial is recorded in `reports/checks/20261120T145034243068Z/run.json`.
With log-only headless estimates, `audio_runtime` passed 52 checks
(`reports/checks/20261212T180004162877Z`) and `px9_world` passed 55
(`reports/checks/20261212T175915398263Z`). These cover the initial mixer and
slider values, preservation of a selected gain, shot and reload routing and
muting an active reload. Listening and live explosion checks remain unreviewed.

### Player hand-edit latency, 2026-11-21 (open)

The [architecture contract](WORLD_SYSTEMS_DESIGN.md#player-mining-and-paid-terrain-placement-2026-11-21)
records the exact paid placement and pickaxe paths. Read-only world tests still
miss the two-frame gate at both shores and for wet mining. The dry route also
has a third-draw placement repeat with a sub-millisecond admission. Closing
requires the same edit to reach matching visible ground and real collision
in two draws across repeated runs, including the normal installed build.
See the full-cut and water architecture gates for the larger cases.

### Bounded terrain extraction for resident edits (open)

The [real-time editing contract](WORLD_SYSTEMS_DESIGN.md#real-time-terrain-and-water-editing)
now covers both hand tools, water and authoring. Native geometry repair evaluates
only the heights and rolling sample planes needed by its dirty cell bounds.
For a four-cell cube within a 16 m owner this requires 25 height samples and
50 rolling density slots, compared with 324 and 9,252 previously. These counts
describe temporary extraction work. They do not measure the whole edit.

The [exact reconstruction regression](../reports/checks/20261121T103926124660Z/terrain_region_cache.json)
passed all 293 checks, including 96 mixed edits, cached-versus-fresh mesh
bytes, replay of 2,176 edits, multiple detail levels, world edges and cancellation.
The prior and candidate binaries both invalidated 16 owners for the first cut
at a page corner. The regression now checks the complete first-page halo.

The [checkout dry route](../reports/checks/20261121T103535578960Z/engine.log)
passed both edits. A [packaged-content repeat](../reports/checks/20261121T103835395617Z/engine.log)
missed construction at 50.49 ms including 24.51 ms before admission. Mining
took 15.35 ms from impact. This was a shared-machine diagnostic. Keep the
deadline open until unpredicted targets and full-footprint terrain, water and
physics qualify under the contract.

The [packaged cut](../reports/checks/20261121T104255969895Z/engine.log)
placed the 2 m radius brush on draw one at 16.56 ms. The 64 m wide cut
matched zero of nine changed footprint probes on draw two. First observed
geometry appeared at 72.47 ms and the post-commit draw at 139.71 ms.
Both final cameras show the completed box excavation.
[Cut camera one](../reports/checks/20261121T104255969895Z/cut_after_angle_1.png)
and [camera two](../reports/checks/20261121T104255969895Z/cut_after_angle_2.png).

The [packaged shoreline timing run](../reports/checks/20261121T104143475472Z/normal_gameplay_blast_performance.json)
used the candidate [loaded terrain module](../reports/checks/20261121T104143475472Z/loaded_terrain.json).
Matching detailed water and collision took 97.39 ms from admission at the sea
and 214.46 ms at the lake. Lake mining took 105.32 ms from action to local
draw. Both sampled shorelines reached within 2 cm and the lake barrel preserved
the finite quantity. The separate camera repeat still failed seven timing
assertions. Both craters visibly filled, with some angular segments on their
outlines. The dry bank above the lake remains visible. These samples do not
establish watertight contact around arbitrary objects. Stable 60 FPS and the
two-frame milestone remain open.

| Camera | Sea after blast | Lake after blast |
|---|---|---|
| First | [Sea](../reports/checks/20261121T104406426716Z/player_shore_after.png) | [Lake](../reports/checks/20261121T104406426716Z/player_lake_after.png) |
| Reverse | [Sea](../reports/checks/20261121T104406426716Z/player_shore_after_reverse.png) | [Lake](../reports/checks/20261121T104406426716Z/player_lake_after_reverse.png) |

### Resident terrain targeting checkpoint, 2026-11-21

Equipping terrain material requests a 512-byte occupancy mask covering a
16 by 16 by 16 lattice region around the camera. The ordered native worker
builds the region from authored pages and the procedural field, without
reading evicted pages from storage. The scene thread can then resolve a new
aim direction using the same native selection rule as a field query. Epoch,
terrain revision and ticket changes invalidate the mask. Inventory validation
and terrain mutation remain in the existing authoritative path. During movement
or a residency miss the direct and queued single-target paths remain available.

The [isolated game regression](../reports/checks/20261121T105927849161Z/engine.log)
passed 58 checks including 81 independently queried position/normal combinations,
rapid stacking, cancellation and accounting. In the [timed dry route](../reports/checks/20261121T110037078192Z/engine.log)
the paid click used the resident mask, reached admission in 0.362 ms and
reached matching render geometry and collision in 17.425 ms on draw two.
The breaking pickaxe hit took 18.754 ms from impact. This is a Windows
checkout game run. Cold arrival before residency, installed-package repeats,
wet publication and full-footprint authoring remain qualification gates.

### Committed terrain write footprint and first consumer, 21 November 2026

Both brush writers now emit inclusive vertical sample runs, page admissions
and exact grid changes. The native geometry cache uses the journal to find
resident columns and invalidate their affected cells. First page admission
still invalidates the procedural extraction band. Exhaustion of the optional
journal falls back to the ordinary conservative rebuild. The stream receives
the footprint under the accepted edit ticket. Water still uses the preflight
brush areas and visible tiles still require replacement packets.

The native probe independently compared density and material in every
authored page and checked block removal. All eight generated fields and
receipts matched a separate build of the preceding master source byte for
byte. Seven of those eight still differ from the historical fixture at
`8b756bb8`; that compatibility check remains red. The game field and contact
test passed 116 checks. [Game field regression](../reports/checks/20261121T111024554201Z/engine.log)

The isolated 1080p Cedar Vale run still missed both blast deadlines and the
lake mining deadline. Admission to terrain publication took 88.426 ms for sea,
200.425 ms for lake and 94.743 ms for lake mining. Both shorelines passed the
2 cm waterline probes. Bucket scoop and pour took 36.441–62.072 ms to become
visible. [Shoreline measurements](../reports/checks/20261121T111200836982Z/normal_gameplay_blast_performance.json) · [Bucket measurements](../reports/checks/20261121T111200836982Z/bucket_response.json)

The 64 m cut still matched zero of nine footprint probes on draw two.
Admission took 0.267 ms, field work took 8.389 ms, and the first post-commit
draw took 142.088 ms from input. The worker reported 36 geometry tiles and
94.085 ms of mesh work, which can overlap across workers. The next dependency
is generating and retiring render and collider triangles from the changed
cells and sharing that boundary with water. The joint publication and fixed
60 Hz presentation gates remain open. [Cut timing and footprint checks](../reports/checks/20261121T111337877369Z/engine.log)

### Whole-tile retention experiment, 21 November 2026

The native journal can produce a 2 KiB mask of affected fine surface owners.
The experiment keeps clean, fully lit step-one tiles whose geometry lies
outside every command's mask, including the first-page and normal halos.
Retained neighbouring meshes and collider packets matched fresh extraction
byte for byte through two seam edits. The field regression passed 150 checks.
[Field and contact evidence](../reports/checks/20261121T112357809714Z/engine.log)

In the 64 m cut the experiment retained zero of 36 tiles. Zero of nine probes
matched on draw two and the first post-commit draw arrived at 146.945 ms.
The two fixed camera pairs in the run directory show the final surface.
They do not establish draw-two contact. The ordinary game therefore keeps
this optimization disabled. Use `--qualify-surface-owners` to reproduce it.
[Cut timings and camera captures](../reports/checks/20261121T112051800339Z/engine.log)

On the isolated Cedar Vale shoreline route, terrain admission to publication
took 89.543 ms at sea and 194.671 ms at the lake. Worst recorded frames were
56.265 ms and 101.308 ms respectively. Both 2 cm shoreline contact checks
passed. Both joint publication deadlines failed. The next proof must replace
changed triangles within an affected owner and show that the old collision
support disappears on the same draw as the new terrain and water.
[Shoreline timings](../reports/checks/20261121T112426495341Z/normal_gameplay_blast_performance.json)

### Direct triangle-page publication, 21 November 2026

The experimental page mode now reads selected 8 m sections from the
committed field. It constructs the incident surface cells, preserves parent
block-face merging and emits canonical triangles with the existing material,
lighting and collision channels. A revision or epoch mismatch rejects the
read. The field check passed 186 assertions, including sparse and dense
page masks, exact equivalence with a fresh parent mesh and reconstruction of
the collision perimeter. [Field regression](../reports/checks/20261121T113650049016Z/engine.log)

In the isolated 1080p Cedar Vale game, most of the 64 m cut genuinely needed
work at this partition size. Writes or their halo reached 132 of 144 pages.
The other 12 had prior dirty state. Generating every page directly cost
291.587 ms to the first post-commit draw. With the dense-parent fallback
the same observation was 191.452 ms, with zero of nine footprint probes
matching on draw two. The 2 m brush retained two pages, generated two
directly, and first drew after commit at 19.470 ms from input.
[All-direct cut](../reports/checks/20261121T113411545297Z/engine.log) · [Dense fallback and sparse brush](../reports/checks/20261121T113759829414Z/engine.log)

Both shoreline blasts reached all 16 local pages through writes or halo.
In the timing run, admission to terrain publication took 94.670 ms at sea
and 175.682 ms at the lake. Worst frames were 66.104 ms and 90.725 ms.
Both sites passed their 2 cm shoreline probes. The two fixed before/after
pairs at each site show water extending into the crater. The lake has a
visible light-coloured bank along its outer rim. These final views do not
qualify submerged object contact or the two-frame deadline.
[Timing run](../reports/checks/20261121T113540247728Z/normal_gameplay_blast_performance.json) · [Camera run](../reports/checks/20261121T113928481791Z/engine.log)

Keep page publication behind `--triangle-page-terrain`. For the dense cases,
further partitioning needs a measured bound on replacement work before another
trial. The open architecture decision is whether persistent render storage and
a physics representation that can query the committed field can meet the joint
deadline while preserving the same surface and rigid-body support.

### Packaged cut and shoreline checkpoint, 21 November 2026

Commit `ed47397a` keeps the registered terrain body through changes in collider count and adds opt-in worker-packed terrain uploads. Commit `cad02609` lets local water contacts span several bounded field captures at one revision. A previous edit's retiring worker can no longer consume the next edit's preparation attempt. The 72 m occupancy regression passed, including stale-revision rejection. This covers the existing local patch-count budget. [Contact regression](../reports/checks/20261121T120709377666Z/engine.log)

The isolated Cedar Vale game used a fresh Windows resource pack from `a5995b97` with worker packing enabled. The regular Last World process was also running, so retain these as latency observations on a shared machine. The 2 m brush reached its first post-commit draw at 17.617 ms. The full 64 m cut took 127.240 ms. At draw two, 30.656 ms after input, zero of nine footprint samples matched. The two settled views both show excavation throughout the footprint. The reverse view is heavily shadowed. [Pack receipt](../reports/checks/20261121T121004599672Z/candidate.json) · [Cut measurements](../reports/checks/20261121T121004599672Z/cut/engine.log) · [First angle](../reports/checks/20261121T121004599672Z/cut/cut_after_angle_1.png) · [Reverse angle](../reports/checks/20261121T121004599672Z/cut/cut_after_angle_2.png)

Sea and lake blasts took 96.766 ms and 213.683 ms respectively from terrain admission to the local draw. Lake mining took 100.192 ms over that interval. Worst recorded blast frames were 58.246 ms and 80.993 ms. Teleport to the lake completed after the sea blast. Both shores passed the sampled 2 cm contact checks. The timing run disabled shoreline captures and failed seven two-frame assertions. Submerged-object contact, draw-two appearance, stable presentation and the architecture for publishing a playable field revision before the mesh batch remain open. [Shoreline log](../reports/checks/20261121T121004599672Z/shores/engine.log) · [Timing distributions](../reports/checks/20261121T121004599672Z/shores/normal_gameplay_blast_performance.json)

### Terrain collider and worker checkpoint, 21 November 2026

Commit `7eab6427` merges coplanar collider strips across complete shared edges in both directions. The recovery regression verifies that an L-shaped support keeps its missing corner. Vegetation support sampling after the edit now overlaps mesh reconstruction, and reusable full-detail terrain bodies can receive the result of their seam comparison from the worker. The ordered writer still joins the support task before releasing the revision. [Recovery checks](../reports/checks/20261121T121554017971Z/engine.log)

In the isolated checkout the full cut reached the first post-commit draw in 99.962 ms. In the subsequent packaged run with worker seam comparison it took 121.324 ms. The first geometry draw occurred at 40.660 ms, and zero of nine changed collision probes matched on draw two. The 2 m brush took 20.062 ms. Differences between these single runs cannot establish a sustained improvement. [Checkout cut](../reports/checks/20261121T121701199646Z/engine.log) · [Packaged cut](../reports/checks/20261121T121851176424Z/cut/engine.log)

From admission to the local draw, the packaged sea and lake blasts took 99.204 ms and 180.554 ms, and lake mining took 102.287 ms. The worst recorded frames were 114.895 ms at sea and 75.186 ms at the lake. Both shores passed their sampled 2 cm contact checks. Seven shoreline timing assertions failed. The timing route disabled captures. A full playable terrain and water revision within two draws and headroom at fixed 60 Hz remain open. [Shoreline timing](../reports/checks/20261121T121851176424Z/shores/normal_gameplay_blast_performance.json) · [Contact checks](../reports/checks/20261121T121851176424Z/shores/engine.log)

### Shared terrain readers and successive water contact batches, 21 November 2026

Wide edits now provide water sampling with the same captured terrain regions used by the terrain workers. A water patch outside those regions obtains its own bounded capture. The edit ticket, world epoch and field revision select the readers. A local queue with more than 64 pending contact patches can now consume successive batches. The packaged regression exercised three terrain readers across a 72 m footprint, reproduced the live native water boundary packets and ran water sampling without access to the live terrain owner. An 80-receiver case returned 64 contacts followed by the remaining 16 and retained all 125,000 ml. All 25 checks passed. [Field and water checks](../reports/checks/20261121T123004783055Z/contacts/engine.log) · [Loaded native libraries](../reports/checks/20261121T123004783055Z/contacts/loaded_libraries.json)

The packaged 64 m cut took 131.404 ms from input to the first post-commit draw. Zero of nine changed collision samples matched on draw two. With screenshots enabled, the sea and lake barrels took 127.124 ms and 314.293 ms from terrain admission to the local draw. Both passed all 81 crater samples and the 2 cm shoreline probes. Both fixed camera angles showed water occupying the craters. The lake has a pale outer bank, especially in the reverse view. Underwater captures show the bank but do not establish arbitrary submerged-object contact. This capture run failed eight timing checks, including the lake's 250 ms local response check. Its worst recorded sea and lake frame intervals were 1188.791 ms and 1688.402 ms. Among frames the harness classified as outside diagnostics, the worst sea and lake frames were 86.466 ms and 39.284 ms respectively. Screenshot capture occurred during those routes and a separate client was running. These observations cannot qualify steady frame pacing or establish the cause of either worst frame. [Cut](../reports/checks/20261121T123004783055Z/cut/engine.log) · [Shoreline checks](../reports/checks/20261121T123004783055Z/shores/engine.log) · [Timings](../reports/checks/20261121T123004783055Z/shores/normal_gameplay_blast_performance.json) · [Sea reverse](../reports/checks/20261121T123004783055Z/shores/player_shore_after_reverse.png) · [Lake reverse](../reports/checks/20261121T123004783055Z/shores/player_lake_after_reverse.png)

A separate limit remains upstream of contact sampling. The native settlement entry point returns before registering receivers when the halo-expanded brush bounds enclose more than 512 water regions. The 80-receiver regression is below that limit. Large wet authoring needs receiver discovery from actually connected wet regions and a regression across that threshold. Whole-owner terrain surface reconstruction also remains on the critical path.

### Confirmed wet 64 m authoring failure, 21 November 2026

Wide terrain edits now seed water settlement from resident wet owners and request missing terrain through reachable faces within the brush bounds. In the 882-region regression the finite donor kept all 125,000 ml in both layouts. The open layout needed 62 new contact regions, and a wall across the same brush reduced that to 13. The rebuilt native extension passed all 35 checks. [Contact regression](../reports/checks/20261121T125548455057Z/engine.log)

The isolated packaged Cedar Vale route verified a rendered water hit above the terrain collider and inside the proposed 64 m cut, then issued the ordinary development tool click. The game accepted the cut at (702, 24, 785). The finite water snapshot contained 1,864 regions. Its 648,408-cell graph allowance was exhausted, and that worker attempt took 3,538,968 microseconds. The edit remained pending at the 60-second deadline. The before and after quantity was 27,698,261,603 ml while publication was pending. This run establishes the failure at a verified wet target. The capped graph still expands dry receiving space cell by cell below the former water head. Revisit the packaged test when the solver can represent connected receiving capacity compactly while preserving real barriers, spill elevations and volume. The dry cut still has its independent geometry publication delay. [Pack identity](../reports/checks/20261121T125409116853Z/candidate.json) · [Gameplay and timing failure](../reports/checks/20261121T125409116853Z/lake_cut/engine.log)

### Compact finite-water columns and terrain contact storage, 21 November 2026

The wide local solver now represents consecutive unobstructed vertical cells as one capacity interval per region column. Solid intersections and shaped floor cells retain their exact profiles. The compact path tests actual shared faces, conserves integer millilitres, verifies connected final water and checks that emptied donors can drain through an open spill. An unsupported configuration returns to the existing basin solver before changing the live store. The 41-check suite includes an excavated-volume fixture whose donor empties into a level pool in multiple lower regions, plus the cross-brush wall. [Finite-water regression](../reports/checks/20261121T132322545026Z/engine.log)

On Cedar Vale, the first compact version advanced beyond the previous 648,408-cell limit and exposed a different stop. The 64 MiB terrain/structure contact cache filled with 232 regions still waiting for occupancy. Planar density now uses one exact half-space and a patch shares identical immutable terrain-only profiles. The loader shares identical encoded cell profiles and retains the existing save format. On a V8 saved building fixture, both the previous binary and candidate emitted the same canonical V11 snapshot, including its one pending settlement region. A sphere still excluded water from its interior and retained water in the unoccupied corner. [Occupancy failure](../reports/checks/20261121T131310167919Z/lake_cut/engine.log) · [Previous and candidate snapshot hashes](../reports/checks/20261121T132117141149Z/compare.json) · [Cache and contact checks](../reports/checks/20261121T132221005878Z/engine.log)

The next packaged cut completed terrain sampling for this water transaction across 3,564 regions. It reached 1,376,469 connected cells below the former head. At the proposed final levels the occupied water separated into pools. The compact solver rejected that redistribution, then the scalar fallback exhausted its graph allowance. Its worker attempt took 3.13 seconds including the compact pass. The game preserved 27,698,261,603 ml, and the cut remained unpublished. The second draw came at 47.978 ms. Zero changed probes were observable because no finished cut was available. [Pack and native library hashes](../reports/checks/20261121T132157019556Z/candidate.json) · [Full gameplay trace](../reports/checks/20261121T132157019556Z/lake_cut/engine.log)

The next water gate is spill-aware redistribution between multiple basins on the compact graph. Merge vertically continuous air and horizontal areas that communicate from their floor, retain the minimum connecting spill elevation between basins, and use the existing reference solver to check each basin's retained volume. Re-run the same confirmed wet cut through publication. Terrain/collider latency, detailed water on draw two, both barrel routes, object contact and presentation headroom remain open.


## Packaged finite lake cut publishes and conserves water, 21 November 2026

The compact spill hierarchy passed 43 equilibrium checks, including scalar agreement on retention and overflow between two pools. In Cedar Vale the 64 m lake cut now completes and conserves the full finite quantity. Two timing assertions failed. Draw two matched zero of nine changed collision probes and replacement geometry took 15.315 seconds. Local publication still depends on wider work. Keep milestone 5 open until the full cut and both shores pass the contact, image and presentation gates. [Measurements, design and proof sequence](REAL_TIME_TERRAIN_AND_WATER_EDITING.md#current-evidence-and-decision)

Native water discovery now retains the open face leading to each requested region. In the packaged wet cut this removed 5.57 seconds of repeated worker traversal and reduced publication to 8.580 seconds. The exact final solve still gates the local edit. Both draw-two assertions failed. [Comparison and next architecture requirement](REAL_TIME_TERRAIN_AND_WATER_EDITING.md#current-evidence-and-decision)

## Parallel resident contact and Windows release validation

Terrain and water now share a bounded set of field readers across a region junction. Water contact groups prepare concurrently and validate one edit revision before installation. All 42 contact checks passed. Release-game publication took 8,659 ms on the wet 64 m cut, 127.048 ms after admission for the sea barrel and 162.524 ms for the lake barrel. The finished floor was wet at all nine cut samples. All three workloads missed the deadline. The local capacity and outlet authority, GPU surface generation and atomic publication independent of wider equilibrium are still open. [Measurements and two-angle evidence](REAL_TIME_TERRAIN_AND_WATER_EDITING.md#windows-release-qualification)

## Separate Homestead household packs, 26 November 2026

[Homestead 01–10](HOMESTEAD_PACKS.md) add one hundred original household objects,
with separate pack identities, menu filters, inventory IDs, editable geometry,
CC0 asset notices and hash provenance. All share native model/history/storage
owners and universal item drops. Homestead 02 adds checked wall mounting and a
table lamp in the existing bounded resident-light pool. Rendered model sheets,
98/139/137/111/124/111/103/124/98/98 pack assertions, 1,203 universal-drop checks, 186 physical-drop
checks and 35 rendered G/input checks are recorded in the linked status, including
retained failures.

These are furnishing packs, not a completed dense-house performance milestone.
Clock motion, simulated cloth, cabinet/basket/crate storage, cooking, sleeping,
sitting, washing, cleaning and fixture water exchange remain unimplemented.
Prerequisites and closure evidence are listed in the pack status. No generated layout or player save
is refurnished. Return for a representative sparse/cluttered house route before
claiming frame-rate, transparent-material or navigation acceptance. Visual review
of the new Homestead 10 sheet remains with the user. Homestead 03's mirror has
a simple finish; live reflections require their own bounded effect/performance
contract. Homestead 04 crafting, usable tools, moving parts, toolbox storage,
rope/cable attachment and cart motion remain unimplemented; prerequisites and
closure evidence are recorded in the linked pack status.
Homestead 05 cooking, refrigeration/power, moving parts, storage, edible contents
and knife use remain unimplemented, with prerequisites and closure checks in
the same status. Its food quantities and appliances are decorative geometry.
Homestead 06 radio audio, calls, fan motion, typing, readable documents, live
calendar updates, sitting and container storage remain unimplemented. Shared
state, interaction permissions, bounded effect budgets and reload evidence are
prerequisites recorded in the linked status; the new calendar date is artwork.
Homestead 07 seating, container storage, music, moving lid/tonearm, playable
chess, reading and fire/heat/smoke remain unimplemented. Shared ownership/state,
interaction permissions, fuel conservation and bounded effect budgets are
prerequisites, with interaction/reload closure checks in the linked pack status.
The fireplace is unlit; the floor lamp uses the existing bounded lighting pool.
Homestead 08 storage, mail delivery, key use, equipping decorative footwear,
umbrella opening, seating, growth and watering remain unimplemented. Shared
container/delivery/lock/equipment/actor identities, saved moving state, resource
conservation and growth/time are prerequisites; interaction and reload evidence
are required by the linked pack status. Foliage is opaque static geometry.
Homestead 09 storage, moving parts, seating, wearable packed clothes, live
reflections, clock/alarm behavior and bottle filling/heat remain unimplemented.
Shared container/actor/equipment identities, saved part/time state, bounded
reflections/audio and volume/heat conservation are prerequisites. Interaction,
performance where applicable and reload evidence are required by the linked
pack status. Mirror highlights, screen angles and clock hands are static.
Homestead 10 seating, storage, moving doors/trolley, serving, edible contents,
usable cutlery and cloth simulation remain unimplemented. Shared ownership,
saved part/motion state, bounded physics/effects, capacity/conservation and
native transfer/consumption rules are prerequisites. Interaction, reload and
sparse/dense graphical evidence are required by the linked status; cabinet
glazing uses simple alpha transparency without live reflection/refraction.

Object pack discovery, outdoor content, selectable inspection and the new mansion
are tracked in [Object pack integration](OBJECT_PACK_INTEGRATION.md): 110 folder-
discovered objects, seven outdoor container types, bounded native name inspection,
explicit scatter and the furnished Homestead Manor R2. Native/save/drop/input
checks pass; current visual evidence, timing scope and remaining acceptance are
linked there. [Full-game object rendering qualification](OBJECT_RENDERING_PERFORMANCE.md)
now covers reduced outdoor geometry, cached material consolidation/index LODs,
bounded visual pages and a four-leg 1,000-object walking route with all normal
systems enabled. GPU cost improved, but the strict 16.7 ms p95/p99 target remains
unmet; the linked report retains failed runs and the CPU follow-up requirement.
Cooperative character admission, worker-prepared head hulls and segmented hand
construction reduce restoration spikes. Cached character material batching reduces
visible rig surfaces from 45 to 14 while retaining skin, morphs and geometry.
The final uncontended replay passes all gameplay assertions and one of four
strict frame gates; three still fail. At the user's request, optimization work
is closed out as a development checkpoint, with the unmet target and resumption
criteria recorded in the linked report. Corpse-walk testing also reproduces one existing
torso-speed failure exactly on the committed baseline; it is not marked passed.
Mansion visual
approval, generated-site terrain fit and full circulation remain unaccepted;
the new preset is not a generation default.

The subsequent furnishing request explicitly selects **future houses only**.
[Object pack integration](OBJECT_PACK_INTEGRATION.md#future-house-furnishings-and-outdoor-population)
now connects the current cottage, large-house, residential-tower and apartment
designs to populated construction/generation variants. Original building fabric,
inherited objects and existing player saves remain intact. A bounded one-time
generation pass adds supported outdoor service/garden groups around lots, with
roads, approaches, trees, encounters and vehicle clearances protected. Engineering
and image evidence are tracked in the existing Homestead integration issue;
this does not close its separate mansion/terrain-quality or stable-60-FPS work.

The full-default generation timeout is now fixed by reusing furnished recipes
within each bounded terrain search. The complete cold plan passes in 69.603 s,
with all district/road/earthworks constraints unchanged. Normal **Frontier
expedition** Generate & play publishes the requested `Homestead_Valley` in
216.044 s: 52 buildings and 684 outdoor objects of thirteen types. The existing
[Homestead issue](../issues/homestead-manor/README.md#future-house-population-26-november)
retains the original timeouts and a corrected stale UI-label assertion. This
closes generation/publication for that requested world. Fresh-process receipt
`20261126T175554049707Z` passes 19 checks and supplies three inspected pictures;
object positions/identity and the saved hash survive restoration. Complete room traversal,
terrain-quality acceptance and sustained populated-world frame qualification
remain separate open requirements.

### First visible and responsive launch UI — 2026-11-26

The launcher paints before source preparation, keeps executable/library hashing
on a worker and responds to Close immediately while retaining the checkout lease
until the current worker exits. The world browser opens only its selected built-in
UI design and uses worker-read dates when drawing its saved-world list. In matched
warm-cache source observations with 415 saves, first browser paint falls from
2.03 s to 1.37–1.39 s, with first input about 4 ms. The rendered launcher contract
observes first paint at 0.61–0.62 s and Close dispatch at 1.6–2.9 ms. Browser contracts,
72 rendered UI-set checks and six resource-loading/cancellation checks pass.
[Evidence, retained failed trials and remaining work](../issues/browser-responsiveness/README.md#first-visible-and-responsive-ui--2026-11-26).
The subsequent complete-source-launch check measures the whole preparation path:
40.49 s to responsive menu initially, then 2.07–2.73 s when the persistent preparation
record confirms unchanged inputs/outputs. Native/import/bake work still runs for
changed files or `--force-prepare`; edited inputs during preparation cannot publish
a ready record. Forced preparation, cancellation and all 22 Python checks pass.
[Full timings and the cold-cache procedure](../issues/browser-responsiveness/README.md#complete-source-launch--2026-11-26).
Engine/window startup remains. Actual OS-cold qualification requires a Windows
restart, deferred to the user because it interrupts other applications. Resume
immediately after that restart with the admitted full-launch runner before opening
the game; require first-paint/input timings, no errors and clean exit. Ordinary
foreground and final-package launch-to-input remain unqualified.

### Generation and loading parallelism audit — 2026-11-26

[Current architecture review and closure criteria](WORLD_STARTUP_ARCHITECTURE.md#parallelism-review--2026-11-26)
and [tracked issue](../issues/browser-responsiveness/README.md#generation-and-loading-parallelism-review--2026-11-26).
The audit confirms existing asynchronous/native multicore work and four-resource
prefetch, alongside serial planning/resource stages, per-object outdoor density
queries, ordered restore work and a two-read object-horizon window. Existing
Homestead_Valley generation spends 44.335 s on outdoor objects, 26.042 s on a warm
plan, 25.330 s saving and 17.895 s caching its map. A fresh read-only diagnostic
reaches ready in 39.790 s; average process CPU is 1.59 of 12 logical cores, with
brief 10.64-core bursts. Saves remain unchanged. This is direct diagnostic entry
with existing caches and no ordinary map-ready gate, not normal Play timing.
The diagnostic construction wait is fixed and the rerun passes; the initial
failed receipt is retained. The follow-up below implements support-query batching.
Cached recipe reuse/setup overlap is implemented below. Return for remaining
first-recipe/identity cost and further object-horizon throughput work (the
completed-read frame delay is fixed below);
require equivalent layouts/snapshots, cancellation, bounded resources and matched
normal generation/loading measurements before claiming improvement. Post-reboot
cold launch and foreground/exported-package acceptance remain open separately.


### Batched outdoor terrain queries — 2026-11-26

The per-object query item from the parallelism audit is implemented. Bounded
4096-point support requests retain native paging, candidate/ID order, current
collision exclusions and the same placement target. In one matched normal
Frontier expedition generation pair, outdoor placement is **44.577 → 16.628 s**,
creation **154.030 → 129.840 s**, and Generate to loading complete
**198.304 → 176.133 s**. All 684 transforms/model keys/IDs/order and 919 skipped
candidates match. Fifty support requests replace at least 684 individual ones.
Eleven focused checks and both normal generation/publication/reopen paths pass;
RAM/VRAM remain within budget. [Evidence and limits](WORLD_STARTUP_ARCHITECTURE.md#batched-outdoor-support-queries--2026-11-26).
This closes batching for the tested recipe, not multi-seed/cold-cache performance,
generation UI cadence or visual acceptance. Cached planning/setup is improved
below. Remaining: object-horizon throughput and save/map work; return to their recorded closure
criteria when implementing those stages. Existing player saves remain outside
benchmark ownership; two ready test worlds use the verified archive lifecycle.


### Cached planning and resource overlap — 2026-11-26

Repeated furnished recipes now hydrate once per kind within a verified plan read;
reused districts receive independent resource copies. Bounded independent art and
audio prefetch overlaps planning and drains on cancellation. A normal warm-cache
pair observes planning **26.707 → 16.809 s**, generation **129.840 → 121.050 s**,
and Generate to loading complete **176.133 → 163.333 s**. Plan/key, all 50 prefab
fingerprints, 684 outdoor placements and generated content records match; expanded
native terrain snapshots are byte-identical. Verification leaves both fixture
worlds unchanged (5,590 files). Thirteen resource/cancellation checks pass with
the refreshed dependency index; source preparation refreshes the startup cache.
[Measurements, failed trials and limits](WORLD_STARTUP_ARCHITECTURE.md#cached-planning-and-resource-overlap--2026-11-26).
This completes the measured duplicate hydration/safe asset overlap change, not
universal loading or UI responsiveness qualification. Remaining first-recipe and
identity cost, object-horizon throughput, save/map overlap and foreground/package
acceptance retain their closure gates. Return with matched normal flow timings,
equivalence, cancellation and memory checks when implementing those stages.
The post-reboot launch check remains dependent on the user's Windows restart.


### Object-read completion delay — 2026-11-26

The native object loader now consumes already-completed reads in the same bounded
advance, retaining the two-read window and existing memory/record/upload/time
limits. A furnished-world read-only load improves **41.838 → 33.948 s**, with
all 4,750 objects represented and every source file unchanged. Normal generation
improves **121.050 → 116.760 s**; Generate to loading complete improves
**163.333 → 149.580 s**. All 684 outdoor placements and generated-content records
match. Native DLL rekeying correctly invalidates the cache; complete plan content
and 50 prefab fingerprints still match after excluding the two elapsed-time
observations. Seventy native object checks and seven retention tests pass.
Expanded native terrain snapshots are byte-identical; all 5,592 fixture files
remain unchanged. Thirteen resource/cancellation checks and source preparation
pass. Debug/release libraries are rebuilt; package-runtime acceptance is separate.
[Evidence and failed harness attempts](WORLD_STARTUP_ARCHITECTURE.md#object-read-completion-without-an-extra-frame--2026-11-26).
This closes the unnecessary completed-read frame delay, not general loading or
visual acceptance. Further throughput, foreground cadence,
first player control and final-package qualification require their existing
matched-flow, equality, cancellation and memory gates. The separate post-reboot
launch check remains dependent on the user's restart.


### Saving and map preparation — 2026-11-27

The measured save/map follow-up is complete: bounded model-save workers reduce
saving **25.4 → 10.8 s**, and map warming reduces preparation **16.6 → 4.9 s**.
Normal Generate-to-ready improves **168.8 → 135.9 s** with identical terrain,
structures, 684 outdoor placements and all four map pixel hashes. Water content
and common occupancy match; nine additional empty baseline ocean caps are
reported explicitly, so raw water bytes are not claimed identical. Ninety-five
publication, 84 archive-read and 13 production-renderer cancellation checks pass.

[Evidence, retained failures and boundaries](WORLD_STARTUP_ARCHITECTURE.md#bounded-saving-and-map-preparation--2026-11-27).
Reload map preparation improves **4.7 → 1.3 s**, but whole-load timing varies and
needs repeated controlled samples before claiming a total-load improvement.
Wider seeds, foreground cadence, first player movement and final-package testing
remain open under their existing gates. The headless cancellation check emitted
a DummyTexture shutdown leak despite passing its assertions; the rendered repeat
passed. Revisit with a headless reproduction before qualifying headless teardown.
Post-reboot source-launch acceptance still depends on the user's restart.

Final source preparation passes and its ready record is current. Verification
leaves all 5,592 fixture files unchanged (lock files excluded).


### Object mesh preparation and generation consistency — 2026-11-27

The scoped mesh improvement is complete: explicit renderer reads **1,202 to
441**, preparation **10.1 to 2.7 s**, and one matched saved-world load **39.4 to
33.4 s**. All 110 mesh/LOD fingerprints and four PNG files match; 238 rendered
checks pass. Full generation timing remains variable, including a slower
optimized repeat, so a stable total-generation speedup is not established.

**Water consistency closed for the measured recipe:** the native initial sea fill
now survives construction claiming an unsampled region and preserves terrain-only
volume when a building hull arrives before that first sample. Two full normal
seed-1703/generator-29 generations match the original terrain, structures, water
quantities/contacts/vacancies, placements and map pixels. The existing test still
allows only empty above-sea caps; no quantity or occupancy check was relaxed.
All 166 focused water assertions and 50 prefab identities pass. Both native
configurations are rebuilt; each full comparison leaves 5,592 fixture files
unchanged. The rejected waits and the insufficient ownership-only fix remain
recorded with their failed comparisons.

Optimized Generate-to-ready is **123.5 s**, versus **126.5 s** with original mesh
code and the same water fix. Against the earlier pre-save/map **168.8 s** baseline,
this is a cumulative **26.8%** improvement. The small matched control difference
does not establish a stable mesh-only generation gain. Wider seeds/cache states,
cold launch, first control, foreground cadence and final-package gates remain.
[Fix, full comparisons and retained failures](WORLD_STARTUP_ARCHITECTURE.md#fixing-initial-sea-fill-ordering--2026-11-27).

[Receipts, failed attempt, control and repeat](WORLD_STARTUP_ARCHITECTURE.md#reusing-object-mesh-source-reads--2026-11-27).
All compared fixture files remain unchanged. No new visual acceptance is claimed.

Final source preparation passes; its reusable ready record is current.


### Scoped prefab-input retention — 2026-11-27

Repeated raw-mesh loads across prefab factories are removed by a temporary
startup owner, retained through planning and generated-world initialization.
Planning improves **15.1 → 2.7 s**, initialization **18.6 → 8.2 s**, creation
**91.8 → 70.7 s**, and the full warm-cache Generate-to-ready sample
**123.5 → 102.8 s (16.8%)**. All 50 prefab identities, outdoor placements, maps,
expanded terrain/structures and common water records match. The unchanged water
comparison allows only three extra empty above-sea caps in the candidate;
all 5,592 checked fixture files remain unchanged. Twenty startup/lifetime/
cancellation checks and final source preparation pass.

The slower broad ordinary-loading prefetch attempt was removed. Final saved-world
loading is **27.4 s versus 28.7 s**, insufficient to establish a reliable total-load
gain. The full generation timing predates that post-generation loading-path
narrowing; the generation preparation path is unchanged and final loading is
separately checked. Failed lifetime harness attempts and an older fixture's
stale-map-cache failure remain retained.
[Measurements, revision scope and receipts](WORLD_STARTUP_ARCHITECTURE.md#retaining-prefab-inputs-during-planning--2026-11-27).
Outdoor placement, saving, earthworks and landscape loading remain the next
measured costs. Revisit them with matched repeated timings and unchanged saved
content; wider seeds/cache states, first control, foreground cadence, cold launch
and final-package acceptance remain open. No world-quality acceptance is claimed.


### Generation/loading flow review — 2026-11-27

The stage and ownership audit is complete; runtime behavior is unchanged.
Latest retained measurements are **102.8 s Generate-to-ready / 27.4 s read-only
load**, before introduction completion/player control. Existing bounded resource,
planning, water and save workers are confirmed. Initial terrain loading still
serializes ordinary mesh jobs: 64 coarse roots account for **12.9 worker-seconds**,
including **10.9 s native construction**. Save publication already uses four model
workers; adding threads everywhere is not justified.

[Current flow, attribution and acceptance gates](WORLD_STARTUP_ARCHITECTURE.md#generation-loading-and-generate--play-flow--2026-11-27).
Next bounded experiment: two private immutable terrain readers with unchanged
coverage/collision gates, exact geometry, cancellation and matched timings.
Outdoor filtering/query/insertion attribution is now supplied by the native
generation entry below; explicit publication/first-control timestamps remain
missing. Save/map
overlap and live generation-scene transfer are deferred until measured priorities
and ownership/recovery contracts justify them. Existing read-only map, warm-cache,
first-control, broader seeds, foreground and package limitations remain open.
No additional world, native build, export or unchanged full benchmark was created.

## Extensive lakes — 2026-11-27

New source worlds use immutable terrain IDs 32–35. Three connected long lakes
measure about 360–480 m in the checked seeds (1703: 478 / 418 / 362 m), with
smaller water bodies, the required 84 buildings and all three bridges retained.
Native catalog sections keep the existing 128 MiB bake-state / 64 MiB snapshot
caps and 0.5 m water volume resolution. Legacy IDs 1–31 retain their fields.

Scoped engineering passes: 62 frozen legacy fingerprints, sixteen new seed/profile
surveys, real restored water across every section seam, safe shared-sidewalk
ownership, 295 final contact/publication assertions and the ordinary preview.
Production report `reports/metropolis_world/20261127T163022033235Z/run.json`
completed 6 creation, 73 interaction and 30 fresh-restore assertions, including
actual render owners at all three lakes. Its `functional_passed` is true, but
strict `passed` remains false: creation/restoration reproduce the inherited
zero-reference ObjectDB exit warning. Diagnostic continuation preserves every
failed phase and the overall failure. It is not a clean-exit qualification.

The low water view is inspected; user visual approval is pending. The high aerial
view is rejected as full-lake visibility evidence. Remaining work: overview/distant
water rendering, full shore/bridge/entrance walks, populated-world frame pacing
and weak hardware. Return trigger: distance/render publication work and ordinary
world-quality playtesting. Closure requires full-extent views and traversal at the
required quality/performance. Native lifetime closure separately needs repeatable
clean exits. Do not promote these source checks to an installed/export milestone.

The owned staging/published fixture is cold-retained (77,737,140 bytes); protected
player saves were excluded. Normal storage-limit admission and closure are in
`reports/extensive_lakes_final_verification.json`. Earlier failed/rejected evidence
and the timed-out legacy bridge check remain recorded in
[Extensive lakes](EXTENSIVE_LAKES.md) and the [lake issue](../issues/lakes-and-bridges/README.md).

## Native generation processing and binary inspector — 2026-11-27

The requested architecture is now explicit in [NATIVE_GENERATION.md](NATIVE_GENERATION.md):
native processing jobs and compact versioned binary storage, with JSON for
authoring/inspection. Outdoor placement, the ordinary main-building job and
generated-world verification have been converted; the remaining pipeline has
**not** all been converted.

`NativeOutdoorGeneration` owns typed candidates, road indexing, cached model/tree
data, support packing, validation and ordered insertion. The previous algorithm
is test-only. All 4,024 proposals across 84 ordinary Metropolis lots match exactly
(178 focused assertions); proposal comparison observed 39.569 s script versus
0.929 s native. The complete city trial produced the same 1,230 object IDs and
transform bytes, 1,156 skips and 117,464 density samples. Its outdoor pass was
5.993 s versus the earlier 82.565 s; creation was 109.224 s versus 172.605 s.
These are individual observations, not a controlled repeated throughput claim.
Most remaining outdoor time is asynchronous surface/density query delivery.

The [binary inspector](BINARY_WORLD_FORMAT.md) reads `TFWORLD1`, validates known
metadata, exports/compiles recipe JSON and edits labels under the native save
lease. Its native verifier traverses current terrain, structure/model, water and
baseline references. Eight Python tests and 21 native checks pass, including
exact comparison with the previous verifier and unchanged hashes for all 2,793
content files of the existing source world. Native debug and release builds match
their sources. No dependency or license exception was added.

Earlier trials remain visible: the first native outdoor run differed by one float
ULP and was rejected; using the engine's native Basis constructor restored exact
parity. A subsequent full trial exposed an empty-section hash error, now corrected
and covered by the verifier comparison. Their reports and cold fixture archives
remain under `reports/metropolis_world/20261127T172740088308Z` and
`20261127T175150794080Z`. Corrected full-flow report
`reports/metropolis_world/20261127T175949980230Z/run.json` completes 6 creation,
73 interaction and 30 fresh-restore assertions. Creation and restore pass strictly;
interaction repeats the inherited zero-reference ObjectDB exit warning, so the
overall strict result remains false and functional result true. RAM warnings are
4.18 / 4.55 / 4.35 GiB; this is not memory/FPS acceptance. The launcher cold-retires
its owned fixture under the explicitly approved temporary QA headroom; protected
saves and normal limits remain intact. No export or full source copy was created.

The next native pass, `NativeGenerationBuildings`, clones each distinct prefab
definition once and validates final-field foundation, deep-support, interior and
exposed-surface contacts on a worker. It retains ordered atomic block/model
publication and rejects cancellation or stale terrain. Ordinary creation no
longer adds composed buildings to the construction palette or refreshes editor
previews. The focused test compares exact blocks and model IDs/transforms across
four rotations, including private-definition isolation and failed admission.
Integrated measurement and final source/build identity are recorded in the linked
migration contract; this does not claim the whole pipeline is native or below
30 seconds.

Final ordinary creation records 6.097 s for buildings and 96.088 s overall, versus
16.730 / 109.224 s before this pass. All 84 buildings and 222,776 cells remain;
creation hashes match 127/128 sections with only the expected random baseline
identity difference. Full run `reports/metropolis_world/20261127T184548795600Z`
completes all 109 functional assertions, but its interaction process repeats the
known shutdown warning, leaving strict acceptance false. Final fixture retention
initially waited for active gameplay; once it exited, receipt-owned archival
retired 77,529,967 world bytes and the older ordinary captures. The preceding
trial is also archived. The intermediate 25.4 MiB report-budget rejection remains
recorded; final admission now passes under unchanged normal limits. See
`reports/generation_building_native_20261127/final_verification.json`. No player
process was stopped, protected save evicted or permanent budget raised.

The historical C1 regression currently fails before exercising the new native
publication adapter: its C1 R1/default-neighborhood assumptions no longer match
the expansion catalog and current default recipe. Keep
`reports/checks/20261127T184231006804Z` as failed evidence (17 checks, 7 failures).
Return trigger: explicitly restore the intended historical fixture inputs or
separate current-recipe assertions, preserving reviewed geometry and traversal;
then rerun the full fixture. The 68-check native building comparison and ordinary
Metropolis workflow cover the current job independently; they do not waive C1.

Remaining requirements are tracked with owners, prerequisites and closure evidence
in the migration contract: native cold-plan compilation, remaining foundation and
population jobs, terrain scheduling, save/map coordination, remaining Variant
payload schemas and complete inspector semantic coverage. They require distinct
compatibility/ordering contracts and exact-output comparisons before replacement;
the completed passes do not remove those requirements. Return trigger: continue
at the native job boundaries using the new stage counters. Outdoor attribution
is complete, so the prior save/map investigation prerequisite is now satisfied;
continue with frozen-reader/checkpoint ownership and generation-scene setup.
Existing clean-exit, dense-world memory/frame pacing, broader seeds, installed
scope and world-quality/user acceptance remain open independently.

M01 automatic project-addon startup now has matched lifecycle and actual-world
proof without a central folder list; see `ADDON_MIGRATION_TRACKER.md` and
`p06/project_discovery_comparison.json` under the pinned migration baseline.
Usable proof addons/live install/editor/adapter and final cost/portability gates
remain required; source startup alone does not complete M01.

M01 acceptance now also requires the X01-X05 expansion-seam review (desert
content, full UI replacement, weapon/tool preview, entity packs, native-efficient
animal profiles). See the addon tracker. The example mods themselves are future
work; no performance or effortless-extension acceptance is claimed before the
actual source seams and scoped evidence are reconciled.

M01.5 external loopback/replay proof passes31 assertions using unchanged native
vehicle authority; original lifecycle/save/context/reflection and populated-world
outcomes match. See `p06/loopback_comparison.json` and the addon tracker. Broader
domain readiness/cost/portability and M01 acceptance remain open.

M01 boat preparation: the independent native hull primitive and original vehicle
control comparisons pass; paired builds/reference are current. See the addon
tracker and `p06/buoyancy_comparison.json`. Actual boat/lifecycle integration and
performance/visual acceptance remain required.

M01 activation contexts now resolve actual instance-bound world services and the
loopback addon self-attaches;62 lifecycle/32 loopback/39 save/262 context/24 API/31
hull/27 actual-world assertions pass. `p06/world_services_comparison.json` retains
matched evidence and unchanged save/result bytes. Remaining domain proof addons,
live install/editor, expansion-scenario closures and final acceptance stay open.

M01 boat/dependent proof now passes44 boat/37 populated-world and45+48 separate-
process assertions with exact original result/archive/save bytes. Generic live
vehicle retirement, picker events and native constant reference are qualified.
The full-world addon save needs4096 bounded archive sections, with unchanged v1
and byte limits; old128-section runtimes cannot read larger new archives.
See `ADDON_MIGRATION_TRACKER.md` and `p06/boats_comparison.json` for rejected
attempts and open install/physical-absence/content/item/editor/cost/portability
gates. P09 and M01 remain in progress; no commit or old-failure repair.

M01 P10 live boat installation is now functionally qualified on Windows:67
installer/HTTP/UI/ownership,50 actual-world and separate-process physical absence/
reinstall plus forced-download death recovery pass with exact saved/result bytes.
The shared world-owned service, generic session page and source-derived reference
need no per-addon central code edits. See `ADDON_MIGRATION_TRACKER.md` and its
p10 qualified receipts for preserved failures and scope. Measured costs, larger/
imported-pack/minimum-host portability, remaining content/item/editor and X01-X05
proofs and the exact M01 candidate gate remain open; they are not deferred as done.
New native code still requires restart; no100-player/network certification,
arbitrary-corruption repair or physical-power-loss claim is made. No commit yet.

2026-11-30 M01 content/item checkpoint: small clay appearance and survey tool/item
source addons pass26 item,22 content,17 unchanged GPU and66 populated-world
assertions, plus1641 existing item/inventory assertions. Rendered surfaces and
shared preview inspected. Native shared catalogs preserve missing-pack quantity/
wear; original HUD class API retained. G-input has exact13/15 baseline parity
(K13); no unrelated repair. See ADDON_MIGRATION_TRACKER.md and p14 reconciliation.
Editor/domain seams, installed/imported/minimum-host portability, measured costs
and exact M01 candidate gate remain required. No staging or commit.

M01 editor and X02 scene foundation checkpoint: native editor29 standalone/75 populated-world checks pass, original result bytes match, and rendered workshop image inspected. Arbitrary addon presentation startup/disabling/reactivation/cleanup passes21 checks; all72 original rendered UI controls pass before and after. Evidence: reports/migration_baseline/20261128T201510862153Z/p22/. No complete editor/new menu or performance claim. X01/X04/X05 domain integration, imported/minimum-host portability, measured costs and tested exact-candidate gate remain required; next trigger is native-domain baseline and package registration proof.

M01 actor/domain checkpoint:37 standalone and83 actual-world assertions pass; original f56 result bytes unchanged. Package-local stable profiles, native arrays/orders/bounded bodies/mesh batches, actual authority commits, server role, same-host disable and fresh missing/reinstall restoration are qualified. New weak-dispatcher teardown failure was found/fixed and failed receipts retained.100000 dormant records/two inactive proxies are architecture evidence only; quadruped/swimming/flight/feeding/predation/multi-focus native primitives and representative animal/100-player costs remain unimplemented/unqualified future aspects. Evidence reports/migration_baseline/20261128T201510862153Z/p19/. X01 model/biome/generation registration, installed/minimum-host portability, costs and exact candidate gate remain required; their next trigger is the content-domain unchanged baseline.

M01 X01 / P15: compiled native biome-field and original native recipe/scatter checks pass (`reports/migration_baseline/20261128T201510862153Z/p15/biome_after/run.json`). Package-owned prepared model batches and normal creation/preview/native job integration are now being qualified; no complete biome/world-quality or final commit acceptance claim. Cache-link failures and exact retained cache repairs remain visible under p15. Costs, installed portability and exact staged M01 checks remain required.

M01 X01 / P15 functional closure: independent `addon_sparse_content` and `tf_content` now qualify prepared native model/biome composition. Evidence: `reports/migration_baseline/20261128T201510862153Z/p15/content_native_comparison.json` (27 model,18 biome,3 capability checks;95 real-world assertions, exact original f56 result). Existing generation/model/lifecycle/save controls and all16 paired native fingerprints pass. Earlier proof typing/build-cache/admission attempts remain retained. Old regenerable Zig intermediates were retired after physical-space pressure, preserving all320 authoritative objects/DLLs and protected source/save bytes; lookup metadata is cold-retained and invalidated to avoid stale cache hits. No saved world, terrain mesh packet or regression evidence was evicted. Final common M01 reference/workflow/installed-asset/minimum-host/cost/candidate checks remain required; full desert/climate/editor/network features are not claimed.

M01.6 portability closure in progress: source-manifest/resource dependency discovery and prepared imported-texture ZIP workflow, independent four-package host and nested installed asset/save proof are mapped under N268. Existing package/download results remain the before controls. Legacy packaging/test behavior is not repair scope. API reference strict shutdown is still being qualified; all failed inspector attempts are retained.

M01.6 portability checkpoint: the112-file6.49MB independent host passes11 real native boat/dependent/save assertions with no runtime diagnostics. Its first editor import completed scanning then exited0xC0000005; an empty/HEAD-native editor control is investigating that failure. Prepared texture+nested-model install before-check completed17 assertions: actual nested model/save/asset paths pass, while native .ctex material consumption is missing. Add the existing Godot texture loader path for .ctex and correct the test-only emitter teardown before repeating. The automatic reference passes361 scripts/114 native classes; follow-up controls were refused during archival by physical storage. Normal admission has recovered; no limit changes or old defect repair.

M01 API/portability closure:361 scripts/114 native classes are automatically reflected;25API/72UI/63lifecycle/40save/22rendered material controls and7Python reference checks qualify the same source. The independent112-file6.49MB host passes11 runtime checks; prepared imported textures+nested model ZIPs pass17 native/image/save/removal/fresh missing/reinstall checks. Five focused packaging-tool tests pass. Evidence: p07/legacy_domain_reference_comparison.json and p28/portability_comparison.json under the migration baseline. Wrong-renderer and failed inspector/asset attempts remain retained. K14 records matched original/current cold native editor shutdown0xC0000005 in two paired repeats; no original defect repair. Public CLI/cache workflow, measured costs, meaningful M01 final gate, matched final regressions and exact staged candidate remain required. No staging or commit yet.

M01 real-time cost acceptance remains blocked by a newly measured live operation frame spike. Functional17/19 controls retain exact state/images. Callback profiling identifies cold model preparation and synchronous built-in palette restoration; first native step retains one instance-owned baseline palette resource to avoid reload on disable, followed by paired native and unchanged-budget checks. Earlier failures, diagnostic subclass/script parse attempt and profiling sources remain retained. No gameplay/legacy packaging/engine defect is being repaired.

M02 working checkpoint: S01–S03 qualified; public variant publication and affected controls pass 132 assertions. Fresh-process/fault and integrated placement/lifecycle/cumulative proofs remain required before the one implementation commit. See [the current checkpoint](BUILDING_WORKSHOP_MILESTONE.md#s01s04-qualification-checkpoint-uncommitted). Original user/save hashes remain unchanged.

M02 checkpoint 2026-12-01: S01–S06 qualified; 84 live-workflow and 29 fresh-process/lifecycle/idle assertions pass, plus 2,393 cumulative controls. S07 final shoreline/rendered/cost/readiness/candidate checks remain. Pre-existing decorated paid recipe cap M02-B02 remains explicit; no repair. See BUILDING_WORKSHOP_MILESTONE.md. No implementation commit yet.

PX9 grip review, 2026-12-02: Esc → Player → New Eclipse grip (preview) now exposes support_contact08 on the actual first-person game mesh, default off and relaxed idle only. The user-circled support-thumb gap falls from 15.77 to 3.65 mm; detected inter-hand crossing pairs fall from 50 to zero, with no new left-hand weapon penetration or distal self-intersection and lower skin strain. Native comparison and actual-world runtime-toggle captures completed; 107 handgun checks pass with zero failures. Evidence and earlier rejected candidates are retained in reports/px9_grip_review/support_contact03 within one admitted 512 KiB allocation. Inherited right-hand defects remain (13 distal crossing pairs and approximately 2.7 mm index/thumb weapon penetration in the unsmoothed audit); full helper matching and user visual validation remain open. Other actions retain authored animations. The user authorized committing the current preview and authoring work on 2026-12-03; animation propagation and full visual acceptance remain pending. See [the grip review](../issues/px9-handgun/grip-review-2026-12-02.md) for reproduction, provenance, preserved failures and remaining acceptance requirements.

M04 execution checkpoint (2026-12-03): S00-S03 scoped proofs pass. The current326-check batch includes codec23, real command transport33, three-process native replication/reconnect66, deterministic packet/native faults20 and unchanged authoring/authority/package/save controls184. Initial native cottage snapshots retain unknown metadata; ordinary edits send small committed changes. Corrupt candidates never replace valid data; disconnect with a lost edit response, offline authority edits, reconnect and retained retry converge without duplicate mutation. Full save/input/work preservation passes. Same-authority reconnect is proved; authority restart, installed-package lifecycle, rendered clients, controlled impairment, paired costs and final qualification remain. Two new failed attempts remain visible with exact cold restoration; current qualification is reports/network_document/s03_qualified/20261202T224108Z/run.json. No networking manifest or M04 commit. M03 scoped completion is recorded above; its independent startup handoff prerequisite is committed as f95cb025. See [the M04 contract](NETWORK_DOCUMENT_MILESTONE.md) and [file map](NETWORK_DOCUMENT_FILE_MAP.json).

M04 resume note (2026-12-03): M03 is committed as `92416def`. The fresh S04 baseline was refused before engine launch by the unchanged physical disk reserve (1.42 GiB free, 2.01 GiB required). The user requested a TerraForest-wide storage investigation; preserve the qualified 326-check checkpoint and all source/save changes while recovering verified generated storage. Resume S04 after normal admission passes. No new runtime change, check pass or M04 commit is claimed.

M04 S04 checkpoint (2026-12-03): fresh current-data baseline passes326 controls; the only S00 protection difference is16 added empty world locks, with no changed or removed original entries. A new immutable current protection is pinned. Four-process restart passes56 assertions: both clients stay alive while a fresh authority restores exact native data, colliding revisions cannot replay an old caller-captured epoch, and a new-session command converges. Installed addon lifecycle, rendered clients, controlled impairment/cost and final qualification remain. See NETWORK_DOCUMENT_MILESTONE.md. No M04 commit.

M04 S04 integrated closure:422 assertions pass with exact current protected data/source/work preservation (`s04_after_monitor/20261203T093202Z`). Actual restart56 and installed ZIP lifecycle40 are included. New test parser and atomic-barrier monitor failures remain retained. Optional S05 rendered client and S06 impairment/cost source are prepared but unqualified; rendered admission refused by the unchanged report cap. Continue admitted parser/source work, then resume rendered/cost and S07 after verified retention or explicit allowance. No M04 commit. See NETWORK_DOCUMENT_MILESTONE.md for frozen gates and exact blocker.
