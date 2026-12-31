# Infected civilian A

The player approved the upright, stronger version as the **standalone
lab baseline** on 2026-12-28. The one-time exception to the performance
gate covers this encounter and the rig files it needs. It leaves the
world's opponents, player selection and saved state unchanged. CPU,
GPU and memory comparisons below still need follow-up before promotion.
The linked local reports are retained playtest evidence. Run the checks
below to generate fresh reports in another checkout.

## Wide grip pickaxe

For the [paired grip study](../../../issues/h01-world-controls/README.md#wide-grip-pickaxe)
start `res://addons/addon_character_calibration/yard.tscn` with
`-- --zombie-a --grounded-voice --pick-grip --single-pass-arms`.
The yard starts paused at the stone with B Grounded and Wide Grip.
Click to resume. Hold left click for repeat swings. Release and use
**F10** between swings to compare Wide Grip with the previous Diagonal
on slot 1. **V** switches view, **Ctrl** crouches and **T** faces A.
The separate Diagonal preset still compares against Original.

## Diagonal pickaxe

For the optional [swing comparison](../../../issues/h01-world-controls/README.md#diagonal-pickaxe)
start `res://addons/addon_character_calibration/yard.tscn` with
`-- --zombie-a --grounded-voice --diagonal-pick --single-pass-arms`.
The yard starts paused at the stone with B Grounded, the sliding
grip and Diagonal selected. Click to resume. Press **F10** between
strokes to alternate Diagonal and Original. **V** switches view,
**Ctrl** crouches and **T** faces Zombie A. Hold left click to repeat.
The comparison belongs to the standalone pickaxe on slot 1.

## Two-handed shovel

Use the standalone yard with
`-- --zombie-a --grounded-voice --shovel-study --single-pass-arms`.
The paused B Grounded preset faces the soil patch. The lab centres the
shovel blade on the shaft while equipped. Click to resume.
Aim at soil and hold left click to repeat a scoop. Aim at Zombie A
for a thrust. Ctrl crouches, V changes view and T resets the encounter
and replenishes the soil. With the sliding grip enabled, slot 5 returns
to the shovel. The material or actor under the aim line at contact
decides the result. Steering a thrust onto soil before contact picks
up a load and completes the scoop, including on held repeats. A miss
carries through. The soil is a lab fixture and does not write terrain
or inventory changes.

## Two-handed axe

Start the standalone yard with
`-- --zombie-a --grounded-voice --axe-study --single-pass-arms`.
This opens B Grounded at the post with the long axe and the Working
stance. Click to resume. Hold the left mouse button for two cuts or
tap for one. Hold Ctrl for a low chop and aim at the lower half of the
post. Switch views with V between strokes. T resets the samples and
faces Zombie A. F7 swaps the long axe and the one-handed hatchet.

For the experimental [supporting hand](../../../issues/h01-world-controls/README.md#two-handed-grips)
append `--wrist-study` to that command. Use **1** to equip the pickaxe.
Omit the extra switch to replay the original grips. Both trials use
the same tool paths, hit timing, sounds and material responses.

The [axe trial](../../../issues/h01-world-controls/README.md#two-handed-axe)
keeps the existing axe model, grip meshes and feedback. The right hand
slides toward the left during a diagonal drive. Timber catches the blade
while the lower hand rocks the handle loose. A body hit carries farther
and a miss swings past the target. Omit `--single-pass-arms` to compare
the separate first-person camera. Use `--material-contact --body-study`
in place of `--axe-study` for the previous pickaxe setup.

### Working crouch and pickaxe

The [paired camera study](../../../issues/h01-world-controls/README.md#working-crouch-and-pickaxe)
is local to the standalone `res://addons/addon_character_calibration/yard.tscn`.
Launch with `-- --zombie-a --grounded-voice --material-contact --body-study`.
The yard starts paused with B Grounded, the sliding pickaxe and Working.
Hold Ctrl, aim at the sample and press or hold the left button. Switch
with V between swings to compare the eye and chase views. F9 changes
the first-person stance only. F1 leaves the encounter. Add
`--single-pass-arms` to keep the new stance and third-person movement
with the old first-person depth protection. Omit `--body-study` for the
original stance and generic third-person swing.

The [camera-relative hand check](../../../issues/h01-world-controls/README.md#camera-relative-hands)
uses the Working trial with `--single-pass-arms`. Compare the first-person
grip before and after pressing Ctrl and looking down. Try a full miss
over the floor, then a resisted blow against the stone. The eye height
and hit ray follow the player. The hands, sleeves and held model follow
one level reference pose across all first-person actions. V still uses
the full-body swing. The switch affects this lab session only.

The new pass follows equipped items. Only the sliding pickaxe has a new
full-body stroke. This uses the fitted survivor's standard presentation.
The F2 skeleton comparison, saved player, mining rules and world are unchanged.

### First-person crouch comparison

In the standalone material yard with `-- --zombie-a --grounded-voice --material-contact`,
use the first-person survivor with the fitted body. Hold Ctrl and look down.
Press F9 between swings to cycle Original → A Tactical → B Natural squat →
C Survivor → Original. F9 keeps the selected tool. Use the pickaxe on 1
or select the axe slot on 2 and press F7 for the long axe. The choice
lasts until you leave the encounter. Moving blends back into the existing
walk. See the [paired camera views and replay](../../../issues/h01-world-controls/README.md#first-person-crouch-comparison).

The [isolated baseline check](../../../reports/checks/20261228T075105742030Z/console.log)
ran the staged yard without the separate player rig and world changes.
The 720 ticks reproduced the 1.643 m mean eye height, 1.67 m/s peak,
22 HP swipe and both head contacts. A finished on 46 HP. All interaction
checks passed. The run used 701.68 million tick cycles, 265.625 ms of
thread CPU, 111.21 ms of viewport CPU and 772.41 ms of GPU time, with
87 net objects and a 265,232,776 byte Godot peak. The high GPU sample
reinforces the need for another controlled comparison.

## Material contacts

Start the standalone yard with `-- --zombie-a --grounded-voice --material-contact`.
Resume at the granite. The standing log is to its left when looking down
the lane. Step closer for punches. Use **0** for empty hands, **1** for
the pickaxe, **2** for the hatchet and **F7** to exchange it for the long
axe. **3** through **6** cover hammer, assembly tool, shovel and torch.
Tap **left mouse** for one attack or hold it to repeat after each full
recovery. Release to finish the current swing. Pausing, losing focus,
switching items and resetting the encounter cancel the repeat. **T**
restores both samples and faces Zombie A. The targets are behind you
after the reset.

Each strike uses its own contact mark. The first solid surface limits
the body sweep. One result drives resistance, sound and the target's
response. A miss carries through. Wood cycles through Stillwood chops,
taps or knocks. On the last hit, listen for a longer split and pieces
landing after the tool strikes. Hold the hatchet through two cuts to
hear the difference. **T** also stops the falling pieces. The shove
remains a single body action.

After Zombie A falls dead, step close and aim down at the body. Striking
a physical limb or the torso gives resistance, movement and blood at the
contact point. A hit can move the next target out from under your aim.
Only a living target takes damage or gives a hurt vocal.

| Strike | Granite | Timber |
| --- | ---: | ---: |
| Fist | 5 | 5 |
| Pickaxe | 30 | 10 |
| Hatchet or long axe | 10 | 30 |
| Hammer | 15 | 15 |
| Assembly tool | 10 | 15 |
| Shovel | 15 | 5 |
| Torch | 5 | 5 |

Both samples start at 60. The world attack rules supply these base
amounts and the work reach of 1.65 m for hands and 3.5 m for tools.
Combat bonuses apply only against bodies. The trial awards no resources
or experience and changes no inventory, equipment wear or saved world.
See [H01](../../../issues/h01-world-controls/README.md#material-contacts)
for the comparison with the pickaxe-only checkpoint and remaining checks.

### Adding a melee stroke

Keep the grip, lift and recovery on the gesture. At its contact mark
call `yard.resolve_contact` once with the equipped item. Empty hands
use item 0. The long axe shares slot 2 with the hatchet. Use the
returned material for resistance. A gesture should never query a second
target after receiving a result or apply a second durability hit.
Use `world_attack.gd` for work distances and base material values.
The inventory and harvest rules belong to the world authority.

For each new stroke, include a miss and a strike on each target in
`tests/pick_drive.gd`. Check the first-person working end, one damage
event, sound at contact, no reactions from the wrong target and full
recovery. Keep placement, repairs, shoves and bucket use separate
from melee strikes.

## Sliding grip

Launch the yard with `-- --zombie-a --grounded-voice --pickaxe` for
the [downswing trial](../../../issues/h01-world-controls/README.md#pickaxe-downswing).
It opens paused at the stone with B Grounded, Heave and F8 selected.
Click to resume. Aim away from the stone for a full miss, then compare
the short rebound on granite and the bind on Zombie A. Damage and
the impact sound use the same physics tick as the point crossing.
The player chose the shorter stroke as the lab baseline on 2026-12-28.
It reaches contact on tick 38 and recovers on tick 84.
It retains the overhead lift, moving grip and original sounds.
The isolated `--civilian-drive-before` check replays the 50-tick stroke.

Press **F8** in the F1 first-person encounter with the survivor's hands
and tool rack active. This selects B Grounded and toggles a separate
two-handed trial. **1** equips the pickaxe. Use **F7** for the long
axe and **F7** again for the hatchet. Let each stroke finish before
switching. **F8** returns both long tools to the earlier fixed grips.
The trial resets on F4 or leaving the encounter.

The player rejected all three fixed-grip pickaxe swings and found
the axe lifeless. Keep the pickaxe sounds and the long axe model.
For the [new trial](../../../issues/h01-world-controls/README.md#sliding-grip)
watch the lower fingers open, the handle slide and the upper hand
catch the shaft above the lower fist. Try a full miss, granite with
the pick, then **T** and a hit on Zombie A. The axe cuts across from
the right shoulder. In this older comparison, only the pick tests
granite. Use the material contact trial above for the full rack. The motions apply
only in the yard. Compare the **2** hatchet and **6** torch with **F6**
independently. Heave is the current torch preference. Hatchet review
and further refinement of the pickaxe remain open.

## Melee swing candidates

In the F1 yard, select the survivor in first person with the tool rack,
raise hands and use **F6**. It selects B Grounded and cycles the tool
motion. Aim and left click as usual. **F7** equips a two-handed axe
using slot 2 for the lab and switches back to the one-handed hatchet.
Use 1 for the pickaxe. The other tool slots retain their own clocks.
Finish a swing before switching styles. F4, leaving F1 and a new session
restore the standard motions. T resets the encounter with the current
candidate. F5 toggles Zombie A's voice. In the hand tools preset,
the hatchet and torch start on Heave. F6 changes the torch separately
from the rest of the rack. F8 takes precedence for the two long tools.
See the [previous and revised handling](../../../reports/checks/20261228T121015817108Z/handling-flow.mp4)
and [measurements](../../../issues/h01-world-controls/README.md#hatchet-and-pickaxe-follow-up).

| F6 | Movement |
| --- | --- |
| C · Heave | Gather low, raise the weight late and pull it free. |
| A · Overhead | Lift up over the right brow and drop the head. |
| Original | Return to the earlier B Grounded swing. |

The player retired Crosscut from F6. It remains in the historical
[three takes](../../../reports/checks/20261228T111714476898Z/swings.mp4)
and [comparison record](../../../issues/h01-world-controls/README.md#melee-swing-candidates).
These candidates cover first-person tool actions in the lab. Punches,
shoves, bucket use, supplies, world actions and third person retain their
own motions. The long axe adds no inventory item or saved equipment.

## Two-handed pickaxe

In first person, enter **F1**, select **B Grounded** with **F4** and
equip **1**. The right hand leads the head and the left braces the
butt. **Left click** swings. Compare a miss with the sharp rebound on
stone and the short bind and pull on a damaging strike. **F5** toggles
the voice. **2** keeps its separate one-handed hatchet.

For the stone first, start the standalone yard with
`-- --zombie-a --grounded-voice --pickaxe`. Resume with a click, then
strike the granite twice. **T** restores the sample and faces Zombie A
in the lane. From the lane the stone is behind the starting position
at (-3.56, 0.004, 4.52). **F1** removes the fixture on exit.
This lab sample has 60 durability, uses the pickaxe's 30 stone damage
and 3.5 m work ray, and gives no inventory, skill, wear or world changes.
The [motion review](../../../issues/h01-world-controls/README.md#two-handed-pickaxe)
tracks the tests, rejected poses and remaining work.

## Zombie A vocals

In the standalone yard press **F1**, then **F5** for the voice trial.
Press **T** to hear the entire approach. F5 works with every handling
style. It starts off each time you enter F1. Choose B Grounded with F4
and press 2 for the hatchet. Compare swinging early with a hit at close
range. Switch to empty hands for the short punch and shove responses.

[Watch the encounter](../../../reports/checks/20261228T093338202091Z/zombie-a.mp4)
or listen to the dry edits in [WAV](../../../reports/checks/20261228T093338202091Z/zombie-a.wav)
or [MP3](../../../reports/checks/20261228T093338202091Z/zombie-a.mp3).
The replay mixes the same mono samples, gain, pitch and event timing.
Live play adds spatial direction from a single emitter on the moving
head. The level falls with distance beyond 1.65 m. Pain interrupts
breaths and attacks. A shove only forces air out. The fatal response
follows the falling head and no later hit on the body triggers a call.

The [voice controller](lab_voice.gd) uses its own random sequence.
The [edits](vocals/NOTICE.txt) include short and long cuts of the same
performances. See the [checks and open work](../../../issues/h01-world-controls/README.md#zombie-a-vocals).
For a protected check from TerraForest, set `$engine` to the Godot
executable. Use `--civilian-voice-before` for the quiet comparison.
The `--civilian-voice-film` mode also writes the three review files
under the [retention policy](../../../docs/DEVELOPMENT_RETENTION.md).

```powershell
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-voice
```

## First-person handling

The original controls remain the default. In either standalone yard,
press **F1** and use the survivor in first person with empty hands.
Use **P** to change model, **V** to change view, **0** on the toolbelt
to put tools away and **F** to raise lowered hands. **F4** cycles the
three trials and Original between actions. **T** restarts the fight
with the current selection. Leaving the encounter resets the selection.

| F4 selection | Left click uses the right fist | Punch contact | Right palm shove contact | Open-floor step |
|---|---|---:|---:|---:|
| A Responsive | Quick straight | 150 ms | 200 ms | 35 cm |
| B Grounded | Shoulder-led straight | 225 ms | 310 ms | 51 cm |
| C Heavy | Loaded cross | 335 ms | 397 ms | 65 cm |

Aim at the face or chest within arm's reach. Test the shove as the
shoulder comes back. It can interrupt an attack or break a grab and
costs the opponent no HP. Put the sight on the upper torso. Backward
travel takes 0.47 s and stops on a refused step. A missed punch carries
past the contact point. A landed punch checks the wrist and drives
the existing directional response. A hit on the player disrupts the
guard. The player keeps control of aim. The one-handed hatchet below
uses B. Other tools, third person and world actions are unchanged.

[Watch B with sound](../../../reports/checks/20261228T083557334988Z/contact.mp4).
This six-second exchange uses fixed F1 aim with no camera tracking.
Two head hits, one non-damaging shove and a return swipe leave the
player on 78 HP and the opponent on 76 HP. The audio track uses the
same synthesized samples as the lab, mixed at the resolved physics ticks.

The [motion study](../anatomy/unarmed_study.gd) preserves both fitted
hands at rest. Only the right hand closes during a punch. All four
F4 choices now test punches out to 1.40 m along the sight line. The
three palm shoves use the same limit. The pickaxe, hatchet, hammer,
assembly tool, shovel and torch reach 1.81 m. Aim, limb interception
and cover still matter at the contact tick. Contact cues, wrist
recoil and the faster joint reaction require a hit. Incoming damage
adds a brief edge tint and moves the hand and view without turning aim.
See the [pose review and measurements](../../../issues/h01-world-controls/README.md#first-person-punches).
New code by TerraForest contributors with OpenAI Codex is 0BSD.
Original motion, contact sounds and diagnostic frames are CC0-1.0.

For a fresh measurement from TerraForest, set
`$engine` to the Godot executable and run the protected check.

```powershell
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-handling
```

Replace the last argument with `--civilian-handling-before` for Original.
Use suffixes `-hands`, `-sheet`, `-film` or `-contact` on `--civilian-handling` for
admitted captures. The 12 MiB report allowance covers this review only.

Use `--civilian-melee` for the [shared reach checks](../../../issues/h01-world-controls/README.md#shared-melee-reach),
`--civilian-melee-before` for the previous B-only comparison, or
`--civilian-melee-sheet` for first-person contact frames. The original
`--civilian-reach` and `--civilian-reach-before` pair covers the B
boundaries and approach at the new and old limits respectively. Keep the
comparison receipts pinned through review, then use player log retention.

The lab shows a directional burst when a strike deals damage.
A shove still gives a palm thud without blood. Normal tool strikes
slow briefly on a hit. B keeps its dedicated
hatchet stroke, blade film and pull-out sound. Every handling style
uses the F5 voice choice. The bucket, pointing and supplies are unchanged.

For world play, use **Esc → Player → Longer melee reach (+24 cm)**.
The session starts with this comparison off. It extends world combat
from 1.65 to 1.89 m for fists and from 3.50 to 3.74 m for melee tools.
Digging, harvesting and repairs keep their former ranges. The world
continues to use its own zombies, impact particles and Stillwood sounds.

### One-handed hatchet

[Watch three corrected hits with sound](../../../reports/checks/20261228T091757623043Z/hatchet-detail.mp4)
or [compare the earlier swing without blood](../../../reports/checks/20261228T085543958326Z/hatchet.mp4).
Start F1 in the standalone yard as the survivor, use V for first person
if needed, select **B Grounded** with F4 and press **2** on the toolbelt.
Raise hands with F if lowered. Left click once to chop. Swing before the
opponent arrives and compare the follow-through against the same stroke
at the head and chest. T restarts the exchange. F4 after recovery cycles
out of B. Only B replaces the first-person hatchet in this lab.

The [right-handed stroke](../anatomy/hatchet_stroke.gd) keeps the existing
51 cm hatchet, baked hand and attachment. The head trails a change in aim,
loads over the shoulder and crosses the sight after 27 physics ticks.
The [opponent](lab_actor.gd) resolves one existing heavy melee test
at that mark, with the jaw cutoff used by the revised punch. A miss
swings through and recovers in 1.04 s from input. Contact checks the edge,
recoils, then draws it out and settles over 1.17 s. Resistance is an
authored response to a resolved hit. The blade is not constrained to a
joint. The return is independent of the later ragdoll simulation.

The [contact effect](../anatomy/hatchet_contact.gd) uses the struck
bone, the resolved point and the swing impulse. Spray starts on damage
and falls away over 0.32 s. It stays in the scene as the player turns.
The wet edge builds up over three hits and clears on reset or leaving
the first-person B hatchet. A miss or a body hit after death adds no
blood. Other weapons and empty hands keep their existing feedback.

For the [replay and measurements](../../../issues/h01-world-controls/README.md#one-handed-hatchet)
run the fixed [12-second study](../../../tests/hatchet_study.gd) with
`$engine` set to the Godot executable. Use `--civilian-hatchet-before`
for the original swing. Suffixes `-grip`, `-sheet`, `-film` and `-contact`
select the grip review, pose sheet, full replay and six-second excerpt.
The [impact review](../../../issues/h01-world-controls/README.md#visible-hatchet-hits)
uses `-detail` for three 0.8 s crops with matching sound under the
[retention policy](../../../docs/DEVELOPMENT_RETENTION.md).

```powershell
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-hatchet
```

### Rejected extended guard

The player reported overextended arms and indistinct hits in the
[first comparison](../../../reports/checks/20261228T081210880723Z/handling.mp4).
That film followed the opponent with a preset aim path. The earlier
[paired study](../../../reports/checks/20261228T081120595722Z/hands.jpg)
and [contact poses](../../../reports/checks/20261228T080910091679Z/handling.jpg)
document the superseded two-fist version. Its cost runs below each sampled three
360-tick rounds at 60 Hz with 540 viewport samples at 720 × 480.
CPU and GPU times are totals in ms. Net bytes and object counts are
the sum of changes over the timed rounds. Peak is process-wide Godot
memory in bytes. Net counts cannot measure transient allocation churn.

| Run | Tick cycles M | Thread CPU | View CPU | GPU | Draws | Primitives | Net bytes / objects | Peak |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| [Original 1](../../../reports/checks/20261228T075853181744Z/console.log) | 1217 | 469 | 194 | 1235 | 53538 | 180765456 | 21964 / 1 | 265138953 |
| [Original 2](../../../reports/checks/20261228T080252219969Z/console.log) | 1079 | 359 | 177 | 1122 | 53538 | 180765456 | 21964 / 1 | 265138937 |
| [Original after integration](../../../reports/checks/20261228T081451506919Z/console.log) | 970 | 297 | 164 | 1234 | 53538 | 180765456 | 26944 / 1 | 265975612 |
| [ABC 1](../../../reports/checks/20261228T081316319542Z/console.log) | 1419 | 563 | 166 | 953 | 54902 | 184309640 | 78672 / 24 | 265975584 |
| [ABC 2](../../../reports/checks/20261228T081417178558Z/console.log) | 1340 | 578 | 170 | 1162 | 54902 | 184309640 | 74112 / 24 | 265975600 |

Original delivered six head hits at ticks 57 and 254 in the three
rounds and left the player at 42 HP each time. The repeat after
integration matched those results and the draw counts, with a higher
memory peak. ABC adds aim tracking, three shoves and three returns.
Both trials recorded 228 guards, 747 sight and obstruction probes
and six route work units against 0, 948 and 0 in Original. No ticks
were lost. The added actions and changed opponent path affect cost.
Thread work and retained memory rose and GPU results varied. Keep this
local, opt-in and uncommitted pending playtest, matched work profiling
and a separate comparison of guard, strike and retreat costs.

The first [reach study](../../../reports/checks/20261228T080550456416Z/console.log)
missed the opening and the shove. The [next pass](../../../reports/checks/20261228T080715189880Z/console.log)
showed two misses on return. Advancing the optical elbows and following
the returning target in the choreography corrected those misses.
The [first paired review](../../../reports/checks/20261228T080827953861Z/console.log)
needed an explicit viewport world. The later paired capture passed.

## Playable yard encounter

Open [yard.tscn](../yard.tscn) or [yard.study.tscn](../yard.study.tscn)
in the TerraForest project and run the current scene with F6. Use **F1**
to enter or leave. [See the current stance](../../../reports/checks/20261228T073759965384Z/posture.jpg).
The earlier [moving turn](../../../reports/checks/20261228T022723955472Z/turns.mp4),
[pivot and bite](../../../reports/checks/20261228T020908966634Z/lab.mp4)
and [single-swipe replay](../../../reports/checks/20261228T015640247725Z/lab.mp4)
remain available for comparison.
The normal yard starts without an opponent. F1 places the player facing
A on the open floor. T resets positions, health, limbs and collision.
Changing stations releases the actor. Escape pauses the encounter and
H hides the readout. Building is suspended until exit.

The live [lab actor](lab_actor.gd) uses one body with a capsule. Upright
pursuit uses NativeActorNavigator profile 0 and NativePlayerMovement.
The local floor has no obstacles to open or damage. Route checks use the
course slab bounds. A stops on lost sight, missing support, refused motion
or if the player leaves the level lane. The test lane runs between z 2 and
17 near x -2.6. This is a local pursuit test with no crowd or saved state.
The head and chest lead the hips. After a tenth of a second A can
start moving as soon as the navigator supplies a safe direction. A
curves into the route, slowing on tight bends. When already within
reach he takes short lateral steps to line up the strike. The capsule
uses the native motion guard on each step. The [live footwork](pressure.gd)
keeps the supporting ankle fixed in world space and aims the moving
boot using measured travel. The [limping gait](struggle.gd) solves
both legs and limits hip height to keep the feet within reach.
Measured travel controls the transition to the limp. A local random
generator varies effort, the check over the weak leg, windup and recovery.
Interactive visits seed from the clock. Isolated replays use seed 417.

The swipe commits its facing at windup. At 0.725–0.91 s the wrist must
reach the player capsule with a clear path. A hit removes 22 lab HP.
Crowd A inside 0.93 m or wait for the follow-up to see a two-hand catch.
Both wrists must reach after a 0.85–1.05 s windup. Break contact or
interrupt within 0.415 s. The bite costs 36 HP only if A maintains the
grip and passes a fresh head reach, facing and visibility check. This
simulates a grip without restraining player input. Restart with T.

The survivor's existing empty-hand punch and tool swings each get one
aim and obstruction check at their own contact mark. A swung tool samples
the downward arc of its edge across the aiming line. Raise hands with F
if needed. The yard's test keys bypass
aim and distance to isolate the poses. U removes 10 HP, O removes 30
and Backspace is fatal. Compare a finish during a chase with one after
the legs give way. Use `-- --zombie-a --zombie-authored` to compare
against the former forward and backward falls with limb damage.

### Weight and resistance

F1 starts A at 100 HP. He takes shorter steps, holds the supporting foot
down longer and builds speed gradually. A light hit can turn his head
without breaking his stride or cancelling a swipe. Sidestep the committed
attack and use the recovery to land another blow.

| Contact | Punch | Hatchet or other swung tool |
|---|---:|---:|
| Head | 12 HP | 42 HP |
| Torso or pelvis | 7 HP | 26 HP |
| Arm or leg | 5 HP | 21 HP |

Four points of accumulated strain stagger A. A head punch adds two,
other punches add one. He recovers after a gap longer than 0.9 s.
A chop staggers immediately. Further hits during the 1.46 s stagger
still deal damage without restarting it. Disabling a limb interrupts the attack.
Once he has caught you, even a single punch can break the grip. A hit
can also interrupt an ankle bite. T clears injuries, bruises and strain.
Use `-- --zombie-a --zombie-low` to compare the previous crouched stance
and damage. Use `-- --zombie-a --zombie-light` for the faster F1 opponent.
Earlier tests and clips below retain their original settings.

#### Stance and damage

[Compare both builds](../../../reports/checks/20261228T074145268136Z/stance.jpg).
The left column shows the earlier crouch and the right column shows
the current pursuit. The top row uses the player camera at 75° and
1.394 m separation. The bottom row shows the same tick from the side.
The [motion samples](../../../reports/checks/20261228T073759965384Z/posture.jpg)
cover the approach, swipe, punch and chop. The first comparison
074034531220 kept the first-person arm pose when cutting to the side.
The new comparison samples a neutral third-person pose for that row.

The earlier chase doubled over at both the hips and the waist. The new
stance loads the supporting leg and brings the ribs up over the hips.
Both pose drivers add 12 mm at each of three trunk joints and spread
each clavicle by 27 mm. The existing torso weights follow the joints.
Only A uses these offsets. The 57-bone survivor, leg lengths, movement
capsules, navigation profiles, masses and maximum HP stay the same.
Across 169 chase samples the mean eye height increased from 1.387 to
1.643 m, against 1.68 m for the player. The distance between shoulder
joints went from 0.407 to 0.461 m. The peak speed stayed at 1.67 m/s.

The [lab check](../../../reports/checks/20261228T073913363519Z/console.log)
verified a 22 HP swipe through a body punch, a missed swipe on retreat,
a hatchet interrupt, a successful grip escape and a 36 HP bite on a
held grip. A continued advancing through three quick chest punches.
The fourth staggered him. An immediate follow-up chop dealt damage
without restarting that stagger. Two quick head punches still staggered
him. One blow to each arm left both functional. Repeated limb strikes
led to the limp, fall, crawl, a 16 HP ankle bite and a prone death.
Reset removed the 15 physical parts and restored both actors.

Run the protected weight command below with modes `weight-posture-before`
twice, then `weight-posture`, `weight-posture-before` and `weight-posture`.
The separate `weight-posture-pair` and `weight-posture-sheet` modes
capture the comparison and action samples, outside the timing series.

| Version and ID | M cycles | Thread ms | Elapsed ms | Render CPU ms | GPU ms | Worst tick µs | Net bytes | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Crouched 073330146230 | 881.69 | 421.875 | 351.078 | 112.76 | 213.97 | 1526 | 2367872 | 265251378 |
| Crouched 073614636371 | 918.50 | 296.875 | 367.338 | 117.64 | 227.02 | 3276 | 2367872 | 265251362 |
| Upright 073700418904 | 890.47 | 375.000 | 353.561 | 126.08 | 225.16 | 1559 | 2367968 | 265276094 |
| Crouched 073836458777 | 845.95 | 296.875 | 336.611 | 114.39 | 304.93 | 1882 | 2357152 | 265276122 |
| Upright 073913363519 | 731.12 | 328.125 | 292.756 | 107.96 | 465.89 | 1237 | 2367968 | 265276110 |

Each 720-tick run completed 16 route operations and 368 motion guards
with 87 net objects. Godot totals omit transient allocations and
driver memory. The first three runs landed the swipe at tick 423 with
545 rays, 32,345 draws and 109,515,228 primitives. The final pair landed
at 422 with 544 rays, 32,363 draws and 109,573,346 primitives. Within
each pair, player travel, contact ticks and route work matched. The
straight and hatchet hit the head at 484 and 593, leaving 46 HP against
34 previously. There were no skipped steps. Including inter-tick work,
the calling thread used 5.06–5.69 billion cycles upright against
5.50–5.74 billion crouched. GPU times varied and the last sample was
higher. Repeat the matched cost checks on a quiet machine before
extending the F1 baseline to normal play.

#### Earlier crouched pursuit

The [previous 12-second replay](../../../reports/checks/20261228T072430396168Z/weight.mp4)
starts with a stationary player and a moving turn. At 7.33 s the camera
cuts to a second round. Both start at full health, 0.93 m apart, with
A in recovery for 1.2 s. The straight lands at 8.07 s, A counters for
10 HP and the hatchet lands at 9.88 s. Both strikes register on the head.
The fist appears near the jaw and neck in profile. The strike tests
use aim and reach volumes. They do not establish exact mesh contact.
The hatchet leaves A on his feet with 34 HP. Fatal impacts retain the
incoming movement and apply 66% of the earlier external impulse with
a shorter lever. This change does not increase the mass of the joints.

#### Weight checks on 2026-12-28

The [interaction checks](../../../reports/checks/20261228T072324505207Z/console.log)
also place hits directly on the selected bone after the timed test.
A completed a swipe through a chest punch. An axe hit interrupted the
same windup and backing away avoided the swipe. A punch during a grip
prevented the 18 HP bite. Three rapid chest punches or two rapid head
punches staggered him. Spaced head punches did not. The limb checks
covered separate bruises, arm loss, leg damage, collapse, 0.42 m of
crawling, fatal contact, 15 rigid parts, reset and exit.

Use the protected runner with the Godot executable in `$engine`. Repeat
the earlier motion twice before alternating. The film mode requires
separate capture space and its readback is excluded from cost comparisons.
Use `--civilian-weight-film` for the replay when storage permits.

```powershell
foreach ($mode in 'weight-before','weight-before','weight','weight-before','weight') {
    py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 200 --require "CIVILIAN failures=0" -- "--civilian-$mode"
    if ($LASTEXITCODE) { break }
}
```

Seed 417, 720 ticks at 60 Hz and 360 render samples at 640×480. No
ticks skipped. Identical player position sum (-1871.988, 1.898027,
6180.908), 16 route operations and two head contacts on ticks 484 and
593. The earlier motion reached 2.75 m/s and landed a swipe at tick
325. The revision peaked at 1.67 m/s and landed at tick 422. Hip travel
in the limp fell from 83 to 51 mm vertically. Head excursion over the
first 0.35 s after contact fell from 206 to 91 mm and rotation from
67.8° to 23.6°. The deepest pelvis displacement below 0.91 m after
the chop fell from 292 to 101 mm. Both versions took 10 HP from the
player per round. The earlier A finished the second round with 25 HP.

Receipts are under `reports/checks/20261228T<id>Z`. The first attempt
071626789893 failed to infer the camera focus type. Declaring a Vector3
fixed it before the first two baseline runs. The timed section covers
yard simulation and presentation. Render columns sum viewport timings.

| Version and ID | M cycles | Thread ms | Elapsed ms | Render CPU ms | GPU ms | Worst tick µs | Net bytes | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Earlier 071658864342 | 772.05 | 234.375 | 306.197 | 121.56 | 547.34 | 1217 | 2367592 | 265158811 |
| Earlier 071739700738 | 827.27 | 296.875 | 328.558 | 127.28 | 736.64 | 3032 | 2367528 | 265158779 |
| Heavier 071909303301 | 852.07 | 328.125 | 340.021 | 120.86 | 857.19 | 1332 | 2367264 | 265191226 |
| Heavier 072100625322 | 823.67 | 359.375 | 329.896 | 122.50 | 814.09 | 1986 | 2367392 | 265234834 |
| Earlier 072244785589 | 832.44 | 296.875 | 332.275 | 132.90 | 357.50 | 1652 | 2367688 | 265235670 |
| Heavier 072324505207 | 902.17 | 312.500 | 359.686 | 136.54 | 483.74 | 1500 | 2367392 | 265234818 |

The longer approach increased motion guards from 280 to 368 and rays
from 505 to 544. Camera-relative visibility changed, with 32,363 draws
and 109,573,346 primitives against 33,315 and 112,529,024. All runs
retained 87 net objects. Godot memory omits transient allocation counts
and driver allocations. Including work between ticks, the calling thread
used 5.63–6.16 billion cycles against 5.37–5.97 billion. CPU cost appears
higher and GPU times vary widely. Keep the study in the standalone yard.
Before promotion, review timing in person, isolate movement and pose cost,
check standing and prone ragdoll contacts and repeat the matched tests
with the checkpointed rig. The current evidence covers one flat lane.

### Directional impacts and ragdoll

[Impact response](impact.gd) takes the point on the live rig, weapon
class, viewing direction, movement and change in aim during windup.
The straight drives through the target. An overhand strike cuts down and
across. The moment about the pelvis turns the lower back and chest.
Head and arm hits add a quicker local recoil. A low hit leaves the
injury and locomotion controller in charge of the legs. Nonfatal
responses use damped rotation on top of A's active pose. Strike velocity
is estimated at the action's contact mark. The blade and fist use the
existing reach and line-of-sight checks, without continuous mesh sweeps.

On death, the live capsule leaves collision and the navigator stops.
The [physical body](impact_body.gd) starts from that frame's joint
positions, carries horizontal speed and applies the impulse off centre.
The struck part takes a bounded load and transfers the remainder to
the hips and trunk. Jolt integrates 15 rigid parts with four hinges
and ten cone-twist joints on layer 19. The pelvis moves the skin and
child bones keep their lengths. A sleeping body skips skin updates.
Further hits wake it without awarding more damage. Esc suspends the
links in place. T, F1 and a station change remove the transient body.

[Watch both earlier bouts](../../../reports/checks/20261228T065416467753Z/impacts.mp4).
Compare the [lower punches and earlier ankle setup](../../../reports/checks/20261228T064337000497Z/impacts.mp4)
and [intermediate poses](../../../reports/checks/20261228T064000185504Z/impacts.jpg).
The replay uses the real third-person punch and hatchet, fixed
starting positions, a four-second recovery window to hold A nearby
and starting health of 60 and 34 HP to show two finishes. Normal F1
rounds start at 100 HP. At 0.73 s a straight snaps the head back and
at 2.22 s a high chop finishes the first bout. After the cut at 6 s,
the hatchet hits the left thigh at 6.72 s. The straight at 8.22 s
finishes the second bout. The new take raises the two punches, with
a turn during the second one. The two camera angles follow the pelvis
through the landing. The yard HUD reports the implement and region
on core hits. It follows the pelvis for distance after death.

Run the isolated tests below with the Godot executable in `$engine`.

```powershell
foreach ($mode in 'force-before','force','force-lab','force-sheet','force-film') {
    py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 225 --require "CIVILIAN failures=0" -- "--civilian-$mode"
    if ($LASTEXITCODE) { break }
}
```

### Physics checks on 2026-12-28

The [paired test](../../../tests/infected_civilian.gd) runs 720 fixed
ticks with 360 separate 640 × 480 render samples. The two original runs
precede the actor edits. The interleaved control uses the former authored
fall. All five took the same hits on ticks 44, 133, 403 and 493, no
skipped steps. The first and third hits dealt 25 and 24 HP. The other
two killed A. The 12-second clips and diagnostic sheets are excluded
from the cost comparison.

| Receipt (20261228T) | M cycles | Thread ms | Elapsed ms | µs/tick | Render CPU ms | GPU ms | Retained B | Peak B |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Original 062231298681 | 577.29 | 343.750 | 227.87 | 316.5 | 109.92 | 420.28 | 2366964 | 263598984 |
| Original 062401687405 | 635.50 | 250.000 | 251.10 | 348.8 | 148.33 | 937.10 | 2366932 | 263603560 |
| Revised 064036657888 | 539.13 | 125.000 | 215.46 | 299.2 | 109.42 | 836.00 | 2717668 | 264915596 |
| Control 064139364170 | 551.39 | 265.625 | 219.07 | 304.3 | 114.69 | 811.48 | 2371548 | 264914936 |
| Revised 064235789544 | 565.98 | 156.250 | 223.81 | 310.9 | 114.16 | 895.96 | 2717636 | 264915580 |

These five measurements use the earlier ankle setup. The timed
block covers the yard tick and player presentation.
Including inter-tick work on the calling thread, the revised runs
used 4.85 and 5.01 billion cycles against 4.75 billion in the control
and 5.15 and 5.45 billion in the originals. The timings do not isolate
Jolt worker threads. Engine active-object and pair monitors reported
zero in this viewport. The two handoffs allocated 30 rigid parts, 32
shapes and 28 joints in total. Construction took 416–550 µs per body.
The two falls used 129 and 110 skin updates, or 3,585 part transforms.
Both slept before the end. There were 163 net objects against 85 for
the control, with about 338 KiB additional retained Godot memory.
The second ragdoll is still present at measurement. Net objects and
Godot peaks omit transient allocation traffic and external driver memory.

Player collision now includes the body. The player position sum
changed from (-1871.988, 0.353, 9109.02) to (-1893.172, 0.419, 9087.459).
The control submitted 42,262 draws and 136,001,146 primitives. Both
revised runs submitted 42,110 and 135,789,590 respectively. CPU and
GPU timing varies. Memory increased and worker cost remains open.
The standalone baseline still needs isolated solver profiling,
[floor contact review](../../../issues/zombie-a-ground-contact/README.md)
and repeat comparisons before considering any normal-play activation.

The [live regression](../../../reports/checks/20261228T064415245574Z/console.log)
covers a blocked approach, punch into an arm, a torso chop, misses,
chase death, grabs, interrupts, limp, fall, 1.66 m of crawling, ankle
bite, escape and prone death. The historical limb comparison retains
its authored support checks. The [physical checks](../../../reports/checks/20261228T064235789544Z/console.log)
also verify aim sweep, ±0.256 radians of chest rotation for opposite
offsets, continuous head pose, pause, wake, cleanup and deaths during
collapse and crawl. The first sheet attempt 062753651255 failed to
load two inferred booleans. Explicit types fixed the parse error.
Keep local receipts pinned until review. Archive admission remains
pending under normal storage limits.

### Rounded boot and knee check

The final body uses a rounded boot and a 2.12 radian flexion limit
at the knee. The elbow keeps 2.32 radians. Under the second approach
angle the previous box boot separated from its ankle by 160 mm.
See the [comparison and rejected variants](../../../issues/zombie-a-ground-contact/README.md)
for the boot trials, support measurements and failed attempts.
The [replay](../../../reports/checks/20261228T065416467753Z/impacts.mp4)
kept peak joint separation under 25 mm in both falls. The largest
floor intersection in this take was 28 mm on the left boot. It
predates the visible shin adjustment for the toe, heel and cuff.
The punch tests still use the eye line. The drawn fist or axe can
pass above or below the selected point, particularly at close range.

The fixed comparison remains 720 ticks. `force` then runs a separate
yard at the higher aim, checks the joint gaps, and exercises wake,
opposite hits, suspension, crawling and cleanup after timing.
In [065614585779](../../../reports/checks/20261228T065614585779Z/console.log)
one landing took 28 more ticks to sleep at this angle and its pelvis
moved 0.015 mm during that interval. Both falls in the encoded take
slept before the cut. In the follow-up test the exposed forearm moved
33 mm and A stayed dead. `force-lab` tests the full upright and prone
encounters in two fresh lab instances.

The [final encounter check](../../../reports/checks/20261228T070407754309Z/console.log)
passed the same prone support check that failed in 065751647995 and
070013182457. The left boot moved from −30 mm to +5 mm relative to
the rig origin, with the right at +8 mm. Both arm variants still
swiped. The crawler pulled 1.66 m, landed an ankle bite for 12 HP,
missed the next one and died on the ground.

| Final receipt (20261228T) | M cycles | Thread ms | Elapsed ms | µs/tick | Render CPU ms | GPU ms | Retained B | Peak B |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| [070313787333](../../../reports/checks/20261228T070313787333Z/console.log) | 596.57 | 140.625 | 236.51 | 328.5 | 125.55 | 1142.75 | 2718304 | 264953773 |
| [070548250922](../../../reports/checks/20261228T070548250922Z/console.log) | 625.18 | 281.250 | 249.12 | 346.0 | 122.18 | 1020.05 | 2718304 | 264953789 |

Both final fixed runs repeated the four hit ticks and the two deaths.
The player trace summed to (−1893.146, 0.449, 9087.353) after physical
contact. Each used 42,033 draws, 135,740,002 primitives, 163 net objects
and 236 pose updates across the two bodies, reading 3,540 transforms.
The two bodies took 456–620 µs each to build. Inclusive calling-thread
work was 5.11 and 5.37 billion cycles. Tick cycles fell within the
original spread. Retained memory rose by 346,756 bytes versus the
interleaved control. Both GPU totals exceeded the original range.
This remains a standalone trial. Recheck GPU, solver and allocation
cost on the checkpointed character before promotion. The 33 isolated
receipts, including rejected trials, use 8,170,215 bytes of the
approved 8 MiB. No new scratch or worlds were requested.

### Limb injuries

[Watch the live injury test](../../../reports/checks/20261228T061305629424Z/crawl.mp4)
or [inspect the 24 poses](../../../reports/checks/20261228T060840620441Z/crawl.jpg).
Try period, left bracket and right bracket about a second apart in the
yard. Sidestep while he crawls, then withdraw when he lifts his chest.

The [injury controller](injury.gd) tests the two segments of each limb
against the player's aim at the contact marker. The first punch bruises
that limb. A second punch to the same limb injures it. A tool injures
it in one hit. Crouch and aim low to reach a knee. The following test
keys apply an immediate injury and 10 HP of damage each. Left and right
refer to A's anatomy.

| F1 encounter | Effect |
|---|---|
| `,` or `.` | Disable the left or right arm. A loses the two-hand catch, swipes with a working arm or attempts a close bite if both are disabled. |
| `[` or `]` | Injure the left or right leg. A shortens the affected step, shifts weight and loses running speed. A second injury to either leg brings him down alive. |

During the fall the capsule tilts through 90° and shortens from 1.74 m
to 1.20 m. A discards his old route and uses native profile 1, horizontal
grounded movement and the native guard. He has no step assist. His
working arms alternate pulls, with reduced speed for one working arm.
With both disabled he stays where he fell and can bite within reach.
The ankle bite commits its facing for the lunge and tests jaw distance,
heading and two clear lines at 0.54 s. It removes 16 HP. Step back or
hit him before contact. Fatal hits finish on the ground.
Use `-- --zombie-a --zombie-unhurt` for the preceding whole-body hit study.

Run the isolated tests below with the Godot executable in `$engine`.
The stationary lab test interrupts the grab. The injury route applies
three hits on ticks 82, 169 and 271, then sidesteps at 373. The
comparison uses the same damage and direction as ordinary hits. These
checks drive the yard loop without loading player settings. The sheet
and film are separate captures subject to storage admission.

```powershell
foreach ($mode in 'limb-before','limb-before','limbs','limb-before','limbs','limb-lab','limb-sheet','limb-film') {
    py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 150 --require "CIVILIAN failures=0" -- "--civilian-$mode"
    if ($LASTEXITCODE) { break }
}
```

### Injury test evidence

The original two runs used the existing actor before adding injuries.
All runs used the same player trace summed over 720 fixed ticks
(-1784.233, 1.570193, 5542.318) m and three 10 HP hits. The comparison
stayed upright and left the player at 54 HP. In the revised yard A
lost the right arm, took a left leg hit, slowed to at most 1.051 m/s,
fell on the next hit, pulled himself 1.66–1.73 m with the left arm,
then bit once. Both ended with 70 HP on A. The player retained 88 HP
in the revised route. The precise start and contact ticks varied with
the native route budget.

| Receipt (20261228T) | M cycles | Thread ms | Elapsed ms | µs/tick | Render CPU ms | GPU ms | Retained B | Peak B |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Original 055903096687 | 666.62 | 265.625 | 269.91 | 374.9 | 103.67 | 820.85 | 154458 | 244324509 |
| Original 060121772800 | 637.34 | 171.875 | 250.94 | 348.5 | 121.37 | 748.84 | 154426 | 244324397 |
| First crawl 060301475994 | 709.98 | 375.000 | 282.83 | 392.8 | 135.20 | 805.34 | 151502 | 244512199 |
| Second crawl 060758647316 | 734.20 | 250.000 | 291.54 | 404.9 | 125.49 | 451.86 | 170350 | 244565202 |
| Revised 061102922565 | 740.17 | 359.375 | 294.38 | 408.9 | 116.49 | 560.20 | 176958 | 244583982 |
| Control 061218998048 | 662.21 | 281.250 | 264.35 | 367.2 | 125.92 | 568.29 | 174690 | 244585134 |
| Death issue 061436751251 | 921.71 | 390.625 | 369.60 | 513.3 | 124.54 | 929.84 | 176942 | 244585110 |
| Revised 061611704906 | 841.33 | 375.000 | 333.59 | 463.3 | 117.47 | 1030.82 | 176942 | 244588710 |

Each timing covers the actor, player and yard loop, with 360 separate
640 × 480 render samples. The camera changed during development. Compare
the later control with the revised runs from 061102922565 onward for
the same tracking shot. The control used 12 route units, 267 guards,
597 rays, 39,541 draws and 127,268,642 primitives. The final run used
18 route units, 533 guards, 576 rays, 36,724 draws and 117,533,098
primitives. All retained ten net objects. Retained Godot bytes exclude
transient allocations. The injury path did more CPU work and rendering
times varied substantially. Keep it in the standalone study.
Profile the additional guards and pose work separately and repeat the
comparison on a stable rig before any gameplay rollout.

The extended checks exercised both damaged arms individually, a
standing bite with both arms disabled, one and two-arm crawling, loss
of all pulling power, a blocked line of sight, a dodge, an interrupted
bite, restarting and fatal hits during the fall and crawl. In
060511882351 the punch hit the raised arm for 12 HP. The previous
test expected a 25 HP torso hit. The updated 061008599793 check confirmed
that it hit the left arm once, an aimed hatchet strike took 50 more HP,
and aiming away missed with both weapons.

[First review](../../../reports/checks/20261228T060355914663Z/crawl.jpg)
showed the damaged arm trailing too high, boots up to 60 mm off the
ground and a hand 16 mm below it. The [next shot](../../../reports/checks/20261228T060645596892Z/crawl.jpg)
put the player in front of the lens during the fall. The last sheet
cuts to the pulling side before the fall. Five sampled poses put the
boots 0–3 mm above the slab and the disabled hand at 2 mm. The death
check in 061436751251 found up to 10 mm of hand penetration at another
pull phase. The final elbow constraint and settled pose brought the
resting mesh minimum to 0 mm in 061611704906. The film shows the
nonlethal route through the first bite, before the death adjustment.
The isolated receipts are pinned through review. Automatic archive
admission is pending under the ordinary report and scratch limits.

### Moving turns in the yard

For the earlier sidestep and reversal test use `turn-before`, `turns`
or `turn-film` in the same command.

F1 uses the moving turn in this local study. For an attended comparison,
launch the yard with `-- --zombie-a --zombie-pivot` to restore the previous
fixed turn with the same combat. The ordinary yard has no active opponent.
The [replay](../../../reports/checks/20261228T022723955472Z/turns.mp4)
follows A in third person. The player runs past at 3.3–3.7 s. Watch the
weak leg catch up as A comes back around, then the swipe and grab.

The two unchanged runs each spent 169 ticks in a stationary turn.
First movement came on tick 83 (1.38 s) after the actor had lined up.
The revised study moved on tick 7 or 8 (0.12–0.13 s), still 109.5°
off target. A closed 0.46–0.47 m in the first second. All moving
trials gave zero stationary turn ticks. Independent yaw sampling
in the last three runs measured 301.26° of stationary rotation in
the pivot and 0° in both moving trials. Support ankle drift stayed
below 0.002 mm during the measured steps. This measures the joint,
without testing every vertex of the shoe.

The table covers the same 720 ticks, player inputs and 360 viewport
samples at 640 × 480. The player position sum was
(-1607.512, 2.879977, 8884.779) m in every run. Each sequence reached
one swipe and one bite. Render cost includes the changes in the
tracked camera view. The 1056 × 704 film uses a separate capture run.

| Receipt (20261228T) | M cycles | Thread ms | Elapsed ms | µs/tick | Render CPU ms | GPU ms | Retained B | Peak B |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Pivot 021537917330 | 718.11 | 328.125 | 285.99 | 397.2 | 101.74 | 725.81 | 138722 | 244246965 |
| Pivot 021612797842 | 723.73 | 328.125 | 288.37 | 400.5 | 102.33 | 725.89 | 134162 | 244246965 |
| First arc 021958234343 | 854.18 | 328.125 | 341.41 | 474.2 | 116.07 | 837.62 | 141026 | 244295990 |
| Moving 022439726390 | 737.71 | 218.750 | 294.40 | 408.9 | 298.37 | 1335.90 | 141026 | 244299089 |
| Pivot 022506390308 | 692.92 | 281.250 | 286.25 | 397.6 | 306.36 | 1278.16 | 134258 | 244299001 |
| Moving 022534731798 | 714.90 | 234.375 | 285.24 | 396.2 | 309.92 | 1312.31 | 141026 | 244299089 |
| Moving 022606867555 | 780.58 | 281.250 | 315.38 | 438.0 | 308.35 | 1242.47 | 136674 | 244301937 |
| Pivot 022631553712 | 700.69 | 328.125 | 289.19 | 401.6 | 309.55 | 1288.86 | 134498 | 244301849 |
| Moving 022656923312 | 807.29 | 343.750 | 324.14 | 450.2 | 317.96 | 1277.29 | 136706 | 244301937 |

The first arc solved both legs twice. The revised gait uses the moving
ankle targets directly in its existing leg solve. The route and pose
checks still found more work on the moving path. The pivot used 42
route units, 291 guards, 630 rays and 34,226 draws with 115,851,884
primitives. The revised actor used 52 units, 466–478 guards, 629–641
rays and 34,037–34,045 draws with 114,623,484–114,664,954 primitives.
Path completion varied by tick under the navigator's time budget.
The viewport timings shifted between the initial runs and the later
alternating series. All retained ten net objects. Retained memory
omits transient allocations. The last moving pair took more cycles
than the interleaved pivot. Keep this in the opt-in lab
until separate navigation, pose and frame
interval checks on matched routes resolve that cost.

The first close-combat run (022029791842) showed that a punch aimed
at the spawn point missed the new sidestep. The old timed interruption
also followed the bite. The corrected test (022354079858) aims at the
moving actor and interrupts on the actual catch. It passed hit and
miss checks for the punch and hatchet, dodge with locked strike facing,
screened detection, stagger, both death directions and three grab
outcomes. The two script type errors during setup (021517778732 and
022334915268) were fixed and rerun. Keep the pinned receipts for review.
Automatic archive admission remains pending under the ordinary storage
limits. The storage allowance for the movie covers a single capture.

### Earlier footwork and combat comparison

The first two runs used the previous lab actor with the same 720
ticks, commands and fixed player position as the revised trials. The
original setup remains available for attended comparisons with
`-- --zombie-a --zombie-classic`. The updated study uses `-- --zombie-a`
or F1 in the yard. The film uses a separate action sequence to allow
a completed bite. Both F1 entry points share the same controller.

| Receipt (20261228T) | M cycles | Thread ms | Elapsed ms | µs/tick | Render CPU ms | GPU ms | Retained B | Peak B |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Previous 020231607304 | 645.49 | 234.375 | 256.00 | 355.6 | 148.73 | 837.77 | 125421 | 243687593 |
| Previous 020322987638 | 822.91 | 203.125 | 332.92 | 462.4 | 206.49 | 944.28 | 120861 | 243687593 |
| First pivot 020526717064 | 764.72 | 359.375 | 304.12 | 422.4 | 123.66 | 829.77 | 124909 | 243820184 |
| Tool miss 020637501346 | 746.63 | 265.625 | 296.16 | 411.3 | 120.41 | 608.33 | 125313 | 243827920 |
| Revised 020807346478 | 700.39 | 156.250 | 280.69 | 389.8 | 134.24 | 821.82 | 120753 | 243834172 |
| Revised 021028262360 | 763.10 | 171.875 | 303.84 | 422.0 | 119.64 | 620.72 | 125313 | 244211898 |

The pivot held the support ankle within 0.002 mm over 56 ticks in
the measured turn. The revised stationary trials both advanced 6.590 m,
registered one swipe and interrupted the next attack. Chase speed
ranged from 1.70 to 2.79 m/s in the measured mid-approach window.
The earlier run used 16 route units, 332 guards and 444 perception
and combat rays. The revised run used 16, 326 and 456. The same 360
draw samples changed from 34,428 calls and 115,767,370 primitives to
34,543 and 116,113,518 with the new poses.

The first expanded melee run (020637501346) missed the lower target
with a single aim ray. The revised hatchet contact swept past the aim
line, hit once and missed when facing away. In the close-range tests
a sustained catch removed 18 HP. Retreat or a hit during the catch
prevented bite damage. The film registered one swipe and one bite
and ended at 72 player HP.

The revised actor took about 122 ms to bind in the last two stationary
runs and retained 1,635,566 bytes before timing. Timed loops retained
three net objects in both versions. Byte counts include the harness and
exclude transient allocations. CPU ranges overlap, GPU times vary and
the rendered work changed. Keep this in the lab pending
visual review and separate pose and navigation profiling on the stable rig.

### Original yard comparison

All numbers below cover 720 fixed ticks and 360 measured 640 by 480
renders. The two controls ran before enabling the study in the yard.
The sum of player positions matched at (-1871.988, 2.879977, 4320.0).
The loaded yard drew 22,680 calls and 79,710,480 primitives without A,
34,428 and 115,767,370 with him. The timed encounter used 16 route
work units, 332 movement guards, 444 perception/contact rays and one
completed swipe. The second windup was interrupted.

| Run (20261228T) | M cycles | Thread ms | Elapsed ms | µs/tick | Render CPU ms | GPU ms | Retained B | Peak B |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Control 014907388972 | 408.81 | 187.500 | 157.96 | 219.4 | 95.51 | 724.44 | 472 | 242546246 |
| Control 015222783674 | 361.93 | 109.375 | 142.34 | 197.7 | 79.55 | 582.16 | 472 | 242549173 |
| First 015333662554 | 620.35 | 281.250 | 244.57 | 339.7 | 118.39 | 736.42 | 125017 | 242982084 |
| Restart failure 015446969021 | 640.95 | 312.500 | 254.42 | 353.4 | 128.02 | 809.32 | 120861 | 243002548 |
| Revised 015552022394 | 740.93 | 390.625 | 293.94 | 408.3 | 154.74 | 619.26 | 120861 | 243684693 |

A preliminary check caught a script typing error in 015310523508.
The expanded test reproduced lost ground collision after death. Restoring
the mask on T fixed it. The revised check verified a blocked sightline,
a dodged attack, an aimed punch, an off-target punch, a single hatchet
hit, forward and backward deaths, pause, restart and release.
The final stationary setup took 89 ms and retained 1,633,486 bytes before timing.
The timed loop retained three extra objects versus zero for the control,
across the entire test harness. Transient allocations were not
counted. Added CPU work and variable GPU timings block promotion. Keep
this local until bind, live pose and route work are profiled separately
and repeat timing and visual review on the checkpointed rig.

## Limp and impact studies

[Alternate pursuit](../../../reports/checks/20261228T014205997556Z/limp-hits.mp4) and
[dragging gait](../../../reports/checks/20261228T014250190535Z/drag-hits.mp4) are two
12-second real-time takes. [Compare the poses](../../../reports/checks/20261228T014142869006Z/poses.jpg)
or play [reactions.tscn](reactions.tscn) for the repeating pair. The floor,
shadows and camera framing in the captures are for contact review. The
older encounter and its turn and strikes are unchanged. The earlier run
was still too comic for the intended horror performance. Keep it
available while the new limp awaits visual approval.

| Take | First hit | Stagger and recovery | Fatal hit |
|---|---:|---:|---:|
| Drag | 2.26 s | 5.20 s | 8.67 s, backward |
| Limp | 4.12 s | 6.05 s | 8.95 s, forward |

The [movement path](impact_score.gd) starts both takes at 0.70 m/s.
In the second, acceleration starts at 1.65 s. The [alternate gait](struggle.gd)
uses distance to place the feet on a 1.56 m cycle at up to 2.04 m/s.
The right boot pushes for 48% of the cycle. The left takes 27.5%, barely
clears the floor and buckles under load. The right hand leads while the
left arm hangs behind the hip. The stronger hit brakes the step, then the
body catches low and starts to rise before the next push.

The [falls](collapse.gd) blend from the current pose. In the first take
the hips drop, the back hits and the head follows. In the second the knees
fold and the chest lands ahead of the hips. Arm reach respects
the floor independently of the torso. Each take ends in a held death pose.
This is authored choreography for level ground. Hit times are scripted.
There is no weapon, damage event, ragdoll, world collision or AI integration.

For the protected checks below use the same runner and engine as for
the encounter. Run the control twice before alternating trials and
controls. Keep rendering isolated.

```powershell
foreach ($mode in 'impact-control','impact-control','impact','impact-control','impact','poses','limp-hits','drag-hits') {
    py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 150 --require "CIVILIAN failures=0" -- "--civilian-$mode"
    if ($LASTEXITCODE) { break }
}
```

[First poses](../../../reports/checks/20261228T013535881303Z/poses.jpg)
showed the arms propping the torso up. The
[next pass](../../../reports/checks/20261228T013750881800Z/poses.jpg)
corrected torso support but hands went below the floor. Limiting the
elbow and wrist independently fixed the proxy contacts. Vertex checks
in 014001835891 and 014107202487 then exposed remaining cap, hand and
boot offsets. The final pose check sampled the skinned mesh and cap at
rest. The lowest torso vertex measured 1 mm on both takes and cap
clearance measured 2 and 0 mm, rounded. During motion the test measures
joint and sole proxies. It does not check every vertex on every tick.
Peak flat boot slip per tick measured 0.26 mm in the drag and 0.22 mm
in pursuit. Left and right boot clearance reached 14 and 117 mm over
the measured chase. Head, hips and right wrist held still over the final second.
Parse failures in 013429588782, 013505263666 and 013939666789 are
retained for diagnosis. Later checks passed.

### Reaction cost and limits

Each 20261228T receipt compares 720 pose updates at 60 Hz per take with
360 measured 640 by 800 draws. The old drag and the repeating middle
section of the previous pursuit use the same distance samples and
camera. The old actor stays upright after the stop. The new actor
reacts, falls and stops posing once settled. The sums of forward
positions matched at 2,523.566 m and 5,896.457 m. Pose digests in the
receipts cover all 57 global joint transforms on every tick. Both final trials reproduced identical poses per path.

| Take and receipt | Path | M cycles | Thread ms | Elapsed ms | µs/tick | Render CPU ms | GPU ms | Retained B | Peak B |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|
| Control 013044939155 | Drag | 117.95 | 78.125 | 45.87 | 63.7 | 53.79 | 122.22 | 388 | 218125027 |
| Control 013044939155 | Pursuit | 161.99 | 31.250 | 62.80 | 87.2 | 55.50 | 185.11 | 48 | 218125027 |
| Control 013126213002 | Drag | 126.02 | 46.875 | 48.13 | 66.8 | 57.09 | 187.81 | 388 | 218087097 |
| Control 013126213002 | Pursuit | 170.28 | 78.125 | 69.55 | 96.6 | 58.40 | 233.32 | 48 | 218087097 |
| Initial 013619262451 | Drag | 143.96 | 46.875 | 56.09 | 77.9 | 60.57 | 231.90 | 1868 | 218214529 |
| Initial 013619262451 | Pursuit | 153.93 | 78.125 | 61.61 | 85.6 | 65.08 | 217.51 | 48 | 218214529 |
| Rebuilt 014327199292 | Drag | 135.47 | 78.125 | 53.85 | 74.8 | 60.12 | 121.43 | 2584 | 218174193 |
| Rebuilt 014327199292 | Pursuit | 137.02 | 46.875 | 54.18 | 75.3 | 59.26 | 296.56 | 764 | 218174193 |
| Control 014407152144 | Drag | 113.35 | 15.625 | 43.63 | 60.6 | 54.39 | 192.38 | 388 | 218212051 |
| Control 014407152144 | Pursuit | 158.69 | 46.875 | 63.63 | 88.4 | 55.92 | 224.76 | 48 | 218212051 |
| Rebuilt 014452613875 | Drag | 126.13 | 78.125 | 48.70 | 67.6 | 55.33 | 167.84 | 2584 | 218175401 |
| Rebuilt 014452613875 | Pursuit | 135.39 | 46.875 | 51.72 | 71.8 | 58.41 | 209.67 | 764 | 218175401 |

All loops had zero net object growth. Retained bytes include test buffers
and the stored pose at impact. Transient allocations were not counted.
On the drag the control drew 4,802 calls and 15,156,172 primitives versus
5,040 and 15,424,560 for the final take. In pursuit these were 4,848 and
15,208,240 versus 4,893 and 15,232,152. Visibility changes as the camera
follows the falling actor. The initial rejected pursuit drew 4,843 calls
and 15,199,952 primitives. Compare the same camera at full quality and
profile movement, contact and rest separately before adoption. The held
pose reduces work at the end of the new take. A whole-clip average cannot
establish a faster active gait. Drag CPU cost increased and GPU timings
varied. Keep this study out of normal play.

## Turn, chase and attack

[Watch the rebuilt chase](../../../reports/checks/20261228T010936211929Z/encounter.mp4)
or run [encounter.tscn](encounter.tscn) for the repeating 12-second study.
The [stage](encounter.gd) owns translation, facing and camera tracking.
The [pose driver](actions.gd) uses the same skeleton from the first
dragging step through recovery. Its timed foot targets are authored for
this particular path on level ground. The head leads the turn. Longer
strides replace the scrape as speed rises to 2.35 m/s. A winds up and
swipes with his right hand, resumes the drag and then grabs with both
hands. The hands close after extension. The performance ends in a drag.

The project owner accepted the turn, attacks and recovery in the
[previous take](../../../reports/checks/20261228T005934606321Z/encounter.mp4)
and rejected its running motion. Compare 3.1 to 6.2 seconds. The replacement
loads the hips before the push, folds the trailing heel, shortens left
support and drives the right shoulder forward. The gaze stays ahead.
The [first adjustment](../../../reports/checks/20261228T010737007709Z/chase.jpg)
still looked upright. The [second adjustment](../../../reports/checks/20261228T010843235728Z/chase.jpg)
lowers the body and draws the left elbow back. Visual approval is open.

The [first take](../../../reports/checks/20261228T005707935637Z/encounter.mp4)
raised the wrist above the cap and turned the left palm upward. It remains
pinned for comparison. The revised pass lowers the windup, rotates the
palm inward and closes the left fingers. These are animation timings only.
There is no target selection, navigation, contact test or damage.

## Drag and reaching hand

[Watch A in motion](../../../reports/checks/20261228T004531237279Z/drag.mp4)
at normal speed. The side view shows the left boot scrape. The view at
4.5 seconds shows the fingers closing, followed by a front approach at
6.9 seconds. This is a silent nine-second, 30 fps Godot capture. The
[first lighting pass](../../../reports/checks/20261228T004356461079Z/drag.mp4)
had visible shadow noise under the brim. Both are pinned for review.

[Design A](../../../authoring/infected_survivor/README.md) is the recently
turned civilian on the left. For attended review, run [study.tscn](study.tscn)
from the editor. It shows a two-second idle and eight seconds of walking in
place, with a moving camera. This local lab prototype has no gameplay hooks.

[Infected A](infected_a.gd) uses the current [Humanoid57](../anatomy/humanoid_57.gd)
archetype and the packaged survivor. The jaw drops before binding. Skin,
collar, sleeve and eye shading use local material overrides. The open mouth
and torn sleeve use surface shading, with no separate teeth or cloth simulation.
The [motion driver](shamble.gd) owns its stride and foot targets. It uses
the shared two-link leg solver. On level ground, the right boot carries
the longer support phase while the left trails on its toe. The fingers
open from the palm and close at different phases. This standalone driver
handles idle and forward motion. The separate encounter study adds the
scripted actions above.

Build one archetype with `Infected.new()` and `build()`. Call
`instantiate_actor()` for each actor and free the archetype after the last
spawn. Give each skeleton its own `Shamble.new(actor)`, as in [study.gd](study.gd).
Do not build the archetype in the per-frame loop.

## Protected review

From TerraForest with the Godot executable in `$engine`, run the control
twice before alternating A and the control. Use preview for the JPEG only.
The [runner](../../../tools/run_godot_check.py) writes a receipt in
`reports/checks`. Confirm that `result.private_desktop` is true.

```powershell
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 65 --require "CIVILIAN failures=0" -- --civilian-control
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 65 --require "CIVILIAN failures=0" -- --civilian-a
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 65 --require "CIVILIAN failures=0" -- --civilian-preview
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 150 --require "CIVILIAN failures=0" -- --civilian-motion
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 150 --require "CIVILIAN failures=0" -- --civilian-before
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 150 --require "CIVILIAN failures=0" -- --civilian-actions
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 150 --require "CIVILIAN failures=0" -- --civilian-encounter
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 150 --require "CIVILIAN failures=0" -- --civilian-chase
```

[Godot preview](../../../reports/checks/20261228T003509773296Z/civilian.jpg)
shows the revised reach, left sleeve and face. The
[first pass](../../../reports/checks/20261228T003024471634Z/civilian.jpg)
had an upturned palm and overly bright eyes. Both are pinned for review.

## Chase revision

Use `--civilian-actions` for the 720-tick route and
`--civilian-chase` for the 20-pose sheet. The earlier running motion
was measured twice before replacement. The 57 global joint transforms
matched byte for byte at 60 Hz through 3.0 s and after 6.4 s, outside
the change. The camera, movement path, 5,040 draws and 15,424,560
primitives remained the same. Peak planted slip was 0.063 mm/tick.

From 4.3 to 5.7 seconds, vertical head travel dropped from 105 to
38 mm and mean head position moved from 255 to 342 mm ahead of the
pelvis. Maximum lateral boot separation fell from 257 to 184 mm and
maximum wrist separation from 626 to 413 mm. Peak wrist height went
from 105 to 237 mm below the head joint. These are rig measurements
for this path only.

| Run and receipt | M cycles | Thread ms | Elapsed ms | Render CPU ms | GPU ms | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|
| Previous 010437911746 | 178.87 | 93.750 | 71.88 | 62.09 | 181.50 | 217992255 |
| Previous 010517509461 | 216.53 | 93.750 | 86.12 | 73.71 | 142.66 | 217989947 |
| First adjustment 010801581753 | 213.05 | 125.000 | 85.22 | 72.10 | 107.97 | 218031128 |
| Rebuilt 010905700183 | 200.34 | 78.125 | 81.11 | 69.86 | 131.82 | 218032976 |
| Rebuilt 011014649208 | 215.63 | 62.500 | 86.44 | 73.13 | 110.78 | 218037108 |

These are 20261228T receipts in `reports/checks`. Each loop retained
256 bytes with zero net change in object count. Transient allocations
were not counted. Peak static memory rose by about 43 KiB. Pose and path
updates took 113–120 microseconds per tick after the rebuild and 100–120
before. Timing ranges overlap and render timings vary. Keep this study
local until the additional cost over the drag is resolved and a repeat
comparison can rule out a regression.

## Initial encounter comparison

Run the before mode twice,
then alternate actions and before. Before drives the previous drag on
the identical scripted path. Actions uses the new poses. Encounter records
the animation separately with floor, shadows and video encoding. Both
drivers used 720 ticks at 60 Hz with 360 viewport draws at 640 by 800.
The summed path positions matched at (220.5643, 0, -2735.261) m, with
5,040 draw calls and 15,424,560 primitives each. Pose timing includes
path and actor updates. Each final loop retained 256 bytes and zero net
objects. These are net counters, not a count of transient allocations.

| Run and receipt | M cycles | Thread ms | Elapsed ms | Render CPU ms | GPU ms | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|
| Before 005414418718 | 133.33 | 0 | 51.14 | 59.52 | 140.79 | 217845907 |
| Before 005503981909 | 141.13 | 78.125 | 55.18 | 61.25 | 127.47 | 217842703 |
| First take 005620101205 | 178.08 | 46.875 | 71.75 | 61.47 | 118.36 | 217845851 |
| Revised 005855406663 | 210.99 | 109.375 | 85.17 | 71.23 | 102.56 | 217980923 |
| Before 010042890932 | 168.94 | 15.625 | 66.18 | 74.18 | 214.85 | 217985123 |
| Revised 010110056194 | 197.67 | 93.750 | 77.77 | 69.04 | 207.94 | 217980923 |

The revised study took 108–118 microseconds elapsed per tick versus
71–92 for the drag. It adds pose CPU cost. Keep it local, profile the
foot targets and joint work before adoption, and repeat under steadier
GPU conditions. The thread clock can report zero over short intervals.
The revised runs matched at 617 flat support samples and 0.063 mm peak
slip per tick, down from 9.79 mm. The fastest wrist movement dropped
from 172 mm per tick in the first take to 125 mm. The swipe reached
0.907 m forward from the actor origin and both wrists reached at least
0.817 m in the grab. No boot pivot went below the floor by 0.001 mm.
These are geometric checks on a rehearsed path, not gameplay hit tests.

## Drag and reach comparison

The two unchanged A runs and two revised runs used the workload below.
Each measured loop still submitted 2,520 draws and 7,712,280 primitives
and retained 452 bytes and zero net objects. As intended, the summed
pelvis changed to (0.397428, 168.5524, 3.239993) m. Wrist reach averaged
0.523 m. The revised runs took 92.0 and 87.7 microseconds per tick.
Thread readings below the timer resolution and different GPU timings
leave cost unresolved. The second peak also rose. Keep this trial local.

| A run and receipt | Pose M cycles | Thread ms | Pose elapsed ms | Render CPU ms | GPU ms | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|
| Before 003858146516 | 43.06 | 0 | 16.10 | 25.30 | 55.81 | 216049639 |
| Before 004202369664 | 53.82 | 0 | 21.68 | 32.26 | 28.22 | 216050276 |
| Drag 004256161927 | 44.35 | 0 | 16.57 | 30.64 | 54.66 | 216094067 |
| Drag 004432353308 | 42.71 | 31.25 | 15.79 | 29.00 | 54.68 | 217594971 |

After timing, each run sampled 300 steady ticks at 0.70 m/s. Peak
clearance of the lower heel or toe pivot went from 34.28 mm on each
side to 4.00 mm left and 70.98 mm right. Maximum slip between consecutive
flat samples dropped from 4.895 to 0.215 mm per tick. The distance from
wrist to the third index joint varied by 10.14 mm, previously under
0.001 mm. Peak wrist travel increased from 2.99 to 11.46 mm per tick.
These checks cover the rig pivots rather than every boot vertex. They
exclude the film's camera, shadow, floor, readback and encoding costs.

## Initial appearance measurements

Godot 4.8 Vulkan Forward+, RTX 4050 Laptop, one dressed actor, 640 by 800.
Warm 24 ticks, then idle for 60 and walk forward at 0.70 m/s for 120 at
60 Hz. Each measured run produced 2,520 draws and 7,712,280 primitives.
The summed pelvis position was (1.174861, 173.3245, 1.138268) m. The
alternating runs also matched the right ankle sum (19.27776, 19.11008,
6.135163) m. A's reaching wrist averaged 0.522 m ahead of the head
versus 0.033 m for the control. Pose timing includes advance and sample.
Render CPU and GPU are viewport totals. Memory is Godot static memory.
Retained counters do not count transient allocations.

| Run and receipt | Pose M cycles | Thread ms | Pose elapsed ms | Render CPU ms | GPU ms | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|
| Control 002659694098 | 49.60 | 46.875 | 18.22 | 28.76 | 24.69 | 210016369 |
| Control 002732199313 | 57.46 | 46.875 | 21.65 | 39.17 | 67.08 | 210520207 |
| A 003306249012 | 48.88 | 31.250 | 18.26 | 28.75 | 44.59 | 216080407 |
| Control 003346090663 | 42.37 | 0 | 15.55 | 25.33 | 56.37 | 216083067 |
| A 003404863139 | 46.39 | 0 | 17.20 | 27.43 | 50.82 | 216082715 |
| Control 003424693880 | 58.74 | 15.625 | 21.98 | 36.10 | 31.70 | 216079639 |

Receipts use `20261228T<digits>Z`. The first control passed in Godot but
its post-exit retention call selected the wrong family. Subsequent runs use
the player log lifecycle. Archive admission is pending under existing limits.
The alternating runs keep the source alive for a second spawn test and
measure first binding separately. Initial controls freed it before timing.
All six pose loops retained 452 bytes and zero net objects. Per tick,
A took 95.5–101.4 microseconds elapsed across the two alternating pairs.
The thread timer has 15.625 ms granularity. Zero readings are unresolved.

The two A builds retained 5,495,482–6,021,571 bytes and 56–58 objects
before source release versus 3,187,202 bytes and 40 objects for the
paired controls. First bind elapsed was 351–423 ms for A and 397–439 ms
for controls. Investigate retained resources and repeat cold and warm
comparisons before promotion. CPU and GPU noise precludes a no-regression
claim. The shared rig still needs cost verification. No crowd was tested.

## Provenance

TerraForest contributors with OpenAI Codex authored the scripts, shaders
and [test](../../../tests/infected_civilian.gd) under 0BSD. They dedicate
the original scenes, pose data and diagnostic renders to CC0-1.0.
This includes the original turn, chase and strike choreography in
`actions.gd` and `encounter.gd`, the alternate limp and reaction poses in
`impact_score.gd`, `struggle.gd`, `collapse.gd` and `reactions.gd`, the
`reactions.tscn` study, the original lab choreography in `lab_actor.gd` and `pressure.gd`
and the limb reactions, crawl, bite and captured performances in
`injury.gd` and the yard test. The same terms cover the directional
response, ragdoll and lab replays in `impact.gd`, `impact_body.gd`
and the yard test, including the weight study, its motion and replay.
The lab controller is original 0BSD
code by TerraForest contributors with OpenAI Codex. The existing
Python and FFmpeg encoder runs externally. The MP4 has no audio.
The [project character sources](../PROVENANCE.md) supply the anatomy,
clothing, skin and eye meshes. The packaged survivor SHA-256 is
`8c768682bcea637bc7c24275f7effbe4fe8f3cd97a5b67560e5b9c070bcdaa5a`.
The approved concept and candidate sheet supply visual direction only.
No image is sampled from the concept sheets at runtime.
