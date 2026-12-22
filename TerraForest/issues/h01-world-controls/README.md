# H01 controls, movement and reference poses

**Improved for the reproduced cases, 2026-12-21.** Local changes on
`704fdda4`, pending user review. The reported symptoms were a wheel
that changed field of view during gameplay and a mannequin that could
not walk up stairs. The exact building in the report is unknown.

## Playable survivor

**Rebuilt, pending playtest review.** Open [yard.tscn](../../addons/addon_character_calibration/yard.tscn)
with F6. Compare **P** in first person, **F** for lowered or raised hands
and **V** from behind. At **0**, cycle the rack with **Y**. Travel to **8**
or **9** and switch while hanging or swimming. The same choice is available
under [Player](images/survivor-options.jpg) when the lab addon is active
in a world. Original remains the world default.

### Shoulder and hand fit

**Local fitting study, 2026-12-22. Visual review pending.** In the
[earlier front and rear views](../../.build/survivor-anatomy/20261222T093332485147Z/shoulders.jpg)
the sleeve bulged below a flat ledge beside the vest. The
[original fingers](../../.build/survivor-anatomy/20261222T093332485147Z/hands.jpg)
began bending on one straight line. The revised pattern carries the
plaid up to the vest binding and slopes over the clavicle. The finger
joints now follow an arch. The tips taper, the thumb turns across the
palm, and the fingers roll inward at rest. Nail shading uses the existing
vertex alpha channel after the hand topology has been read.

Open the [studio](../../addons/addon_character_calibration/anatomy/studio.tscn)
with **F6**. Select **4** for a shoulder or **3** for a hand. Compare
**T** with **R**, switch sides with **L** and turn with Left and Right.
The [shoulder views](../../.build/survivor-anatomy/20261222T094024655285Z/shoulders.jpg)
and [hand views](../../.build/survivor-anatomy/20261222T094024655285Z/hands.jpg)
show T above relaxed. The [manifest](../../.build/survivor-anatomy/20261222T094024655285Z/review.json)
records the source, rig and image hashes. The study retains 57 bones,
20,627 vertices and 11 surfaces. 8,501 vertices blend across joints.
In T the sleeve drops 27 mm from the inner ridge to the outer upper arm.
The index to little finger span across the hand changes from 67 to
49 mm on each side. The relaxed outer edges above 1.382 m lie 261 and
269 mm from the body origin. These are checks on this mesh and pose.

Reproduce from the project directory when storage permits. Append
`--proof` for smaller sheets. Both modes time the same 640 × 640 scene
before changing capture resolution.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 140 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --anatomy-review --anatomy-details
```

| Private desktop run | 600 pose changes, million thread cycles | 48 frames, viewport CPU ms | 48 frames, viewport GPU ms |
|---|---:|---:|---:|
| [Previous rig, twice](../../reports/checks/20261222T093332485147Z/console.log) | 24.38 / 26.31 | 11.83 / 11.21 | 24.09 / 34.07 |
| [Revised rig, twice](../../reports/checks/20261222T094024655285Z/console.log) | 23.72 / 25.01 | 10.43 / 10.55 | 23.99 / 52.58 |

Each pass submitted 1,200 draws and 3,922,560 primitives and retained
160 bytes with zero net new objects. The thread clock returned zero
microseconds in these runs. Transient allocations remain untraced.
Single construction samples went from 93.4 to 115.9 ms and 1,179,012
to 1,202,386 static bytes. Static peaks reached 161,046,326 and
162,472,799 bytes. Whole-process peak private commit, working set and
dedicated GPU memory were 1,245,278,208 / 819,621,888 / 411,336,704 bytes
for the proof and 1,271,021,568 / 853,618,688 / 411,353,088 for full
resolution. Process peaks include differently sized captures.

Preserve the intermediate [sleeve](../../reports/checks/20261222T093636450129Z/console.log),
[binding](../../reports/checks/20261222T093755111323Z/console.log) and
[pose](../../reports/checks/20261222T093917669228Z/console.log) trials with
the earlier reference through review. GPU variability and setup cost
remain open. Repeat paired construction and rendering with matched
output sizes and allocation tracing before promotion. Inspect the
angular underarm crease and finger clearance during grip and locomotion.
Keep this uncommitted in the study yard and studio. The playable
survivor, H01, camera and both motors are unchanged by this fitting pass.

### Anatomy and skeleton

**Local fitting study, 2026-12-22. Visual approval pending.** The previous
survivor's wrist could point down while the forearm reached forward.
The shoulders followed one rigid chest and the fingers shared a passive
bend. The [new reference](../../addons/addon_character_calibration/anatomy/human.gd)
reshapes the existing CC0 workwear and skin and builds a Godot Skeleton3D
and Skin in memory. Its 57 bones include separate spine, neck, clavicle,
upper arm, deltoid, forearm, twist, wrist, thigh, shin, foot and toe joints
and three joints per digit. Of 20,627 vertices, 8,495 blend across joints.
The original head, open eyes and clothing establish the same identity.
The rig keeps the cap off. The study has no locomotion or first-person
animation of its own yet.

Open the [studio](../../addons/addon_character_calibration/anatomy/studio.tscn)
with **F6**. Use **T** and **R** for poses, Up and Down for in-between
positions, Left and Right for rotation and **1–4** for body, arm,
hand and shoulder. **L** changes sides. **Space** tests finger curl. The isolated
hand uses the same weighted surface without the thigh blocking the palm.
In the [study yard](../../addons/addon_character_calibration/yard.study.tscn)
use **1**, then **K** to cycle relaxed, T and previous reference beside
H01. This leaves **P**, the camera and motor with the existing player.

The first rig's Godot captures show the [T-pose](../../.build/survivor-anatomy/20261222T093024354378Z/t-pose.jpg),
[relaxed stance](../../.build/survivor-anatomy/20261222T093024354378Z/standing.jpg), [extended arms](../../.build/survivor-anatomy/20261222T093024354378Z/sleeves.jpg),
[lowered arms](../../.build/survivor-anatomy/20261222T093024354378Z/arms.jpg) and [both hands](../../.build/survivor-anatomy/20261222T093024354378Z/hands.jpg).
The [manifest](../../.build/survivor-anatomy/20261222T093024354378Z/review.json) records the source, rig and media hashes.
See [asset provenance](../../addons/addon_character_calibration/PROVENANCE.md)
and [storage approval](../../docs/DEVELOPMENT_RETENTION.md#anatomy-study-allowance).
The lab requires the existing local study library. The installed player
resource and the baked comparison library are unchanged.

Run from the Godot project directory when storage admission permits.
Add `--control-only` for two baseline passes or `--proof` for half-size
sheets. The full check alternates the old and new human twice.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 140 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --anatomy-review
```

[Two baseline runs](../../reports/checks/20261222T091636329089Z/console.log)
and the [final paired check](../../reports/checks/20261222T093024354378Z/console.log)
alternated T and relaxed standing 600 times per CPU pass. Each render
pass used 48 frames at 640 × 640, four angles, 1,200 draws and
3,922,560 primitives. The table gives totals per pass.

| Figure | Pose cycles (millions) | Thread ms | Render CPU ms | GPU ms |
|---|---:|---:|---:|---:|
| Unchanged 1 | 34.88 | 15.625 | 9.35 | 23.08 |
| Unchanged 2 | 35.84 | 15.625 | 9.39 | 23.00 |
| Paired previous 1 | 46.05 | 15.625 | 10.82 | 22.92 |
| Skeleton 1 | 26.44 | 15.625 | 11.99 | 44.30 |
| Paired previous 2 | 37.92 | 15.625 | 11.88 | 22.93 |
| Skeleton 2 | 25.45 | 15.625 | 12.65 | 23.92 |

Each pass retained 160 bytes and zero objects. Construction took 90 ms
on this run. Engine peak in the timing loop went from 157,909,571 to
160,885,458 bytes. Whole-check peak private commit was 1,183,027,200
and 1,756,573,696 bytes, with peak dedicated GPU memory 411,336,704 and
679,800,832 bytes. Only the second process also produced the five large
sheets and opened the yard. These process peaks cannot isolate rig memory.
Transient allocations were not traced. Pose cycles decreased while render
cost increased, so keep this uncommitted and out of normal play.
Profile startup and skinning separately, trace allocations and repeat
paired and integrated checks before promotion. Inspect the remaining
round shoulder shape and the thumb web through a larger range of motion
before making the figure a playable replacement.

The checks cover normalized vertex weights, inverse binds, thumb direction,
joint independence, wrist alignment, curl reset, studio framing and
restoration of the previous yard reference. Earlier receipts preserve
the camera leak `20261222T091959424539Z`, script type error `20261222T092139651435Z`,
[mirrored hand defect](../../.build/survivor-anatomy/20261222T092340770870Z/hands.jpg),
yard teardown leak `20261222T092602800276Z`, [old palm surface](../../.build/survivor-anatomy/20261222T092705085056Z/hands.jpg),
hand surface format error `20261222T092810074767Z` and portrait viewport
assertion `20261222T092927115901Z`. The final run passed on an isolated
Windows desktop. Interactive play has not been evaluated.

### Crouch and stair balance

**Local human study, 2026-12-22. Visual review pending.** In
[yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn),
select the human with **P**, use **V** for third person and lower the hands
with **F**. Hold **Ctrl** at rest, then stand and walk the right flight
at **3** in both directions. The normal yard and world remain unchanged.

The [earlier crouch](../../.build/survivor-gait/20261222T012619243786Z/crouch.webp)
put the hips below both knees. The thigh curved down and back up because
the garment turned gradually over 278 mm. The [first pose correction](../../.build/survivor-gait/20261222T085443878649Z/crouch.webp)
left that curve and exposed a gap between the waistband and vest.
The [next fit](../../.build/survivor-gait/20261222T085750298551Z/crouch.webp)
closed the gap but caught the vest and left the inseam hanging.
The [final fit](../../.build/survivor-gait/20261222T085914121008Z/crouch.webp)
moves the inner and outer panels with the thigh by the first full leg
ring at 171 mm. The waist rises under the vest as the chest folds.
Maximum knee flexion is 114°. The hip is 32 mm above the higher knee
at full crouch, with the eye line within 12 mm of 1 m.

The [previous descent](../../.build/survivor-gait/20261222T012619243786Z/down.webp)
used a fixed phase that placed the hips 120 mm behind the planted ankle
at mid-stance on the 312.5 mm treads. The phase now follows actual boot
clearance. The pelvis moves forward through each transfer and the trunk
follows the same beat. At crossings with the ankles less than 45 mm
apart along the flight and over 100 mm apart vertically, the largest
fore-aft hip offset from the loaded ankle was 24.63 mm up (28 samples)
and 9.24 mm down (27 samples). The sole test found no missed contacts
or tread penetrations across 541 ascent and 500 descent ticks.
These measurements cover straight travel on this flight only.

The [uncapped studio sheet](../../.build/survivor-gait/20261222T090320415206Z/angles.jpg)
and [manifest](../../.build/survivor-gait/20261222T090320415206Z/review.json) accompany
the synchronized 1× [walk](../../.build/survivor-gait/20261222T090320415206Z/walk.webp),
[crouch](../../.build/survivor-gait/20261222T090320415206Z/crouch.webp),
[ascent](../../.build/survivor-gait/20261222T090320415206Z/up.webp) and
[descent](../../.build/survivor-gait/20261222T090320415206Z/down.webp).
Use the [same protected commands and retention allowance](#survivor-walking-pace).
The earlier captures are pinned by receipt through review. Check their
hashes and archive them when archive space allows. Original additions
by TerraForest contributors with OpenAI Codex are 0BSD for code and
CC0-1.0 for motion and captures.

#### Crouch and stair cost

Two [unchanged passes](../../reports/checks/20261222T085123503491Z/console.log)
and the [first revision](../../reports/checks/20261222T090015541576Z/console.log)
used 1,371 yard ticks each. The viewport measurement replays 36
poses across three angles. Each pass applied 3,600 poses for the CPU
check, then drew 108 frames with 2,700 draws and 8,825,760 primitives.
Times in the last column are totals for those frames.

| Pass | Yard cycles/tick | Pose cycles (millions) | Thread ms | Render CPU / GPU ms |
|---|---:|---:|---:|---:|
| Previous 1 | 821,469 | 129.28 | 46.88 | 23.41 / 73.49 |
| Previous 2 | 812,113 | 123.30 | 46.88 | 24.56 / 147.85 |
| Revised 1 | 821,369 | 122.49 | 46.88 | 23.16 / 169.80 |
| Revised 2 | 824,664 | 145.26 | 46.88 | 23.12 / 160.39 |

Engine peak went from 170,313,843 to 171,193,730 bytes. Private commit
peaked at 1,577,820,160 and 1,597,218,816 bytes respectively. Dedicated
GPU memory peaked at 688,779,264 and 679,931,904 bytes. Each pose pass
retained 160 bytes and zero objects. Replaying the same 1,101 motor
positions took 106.72 and 103.98 million rig cycles before, 103.71
and 104.48 million after, retaining zero bytes and objects in both cases.

On identical crouch poses the first two fitted passes used 190.02 and
175.52 ms of GPU time against 97.32 and 75.39 ms baked. The
[interleaved repeat](../../reports/checks/20261222T090157551778Z/console.log)
ranged from 53.27 to 201.25 ms fitted and 87.69 to 182.69 ms baked.
Even the original material bound as an override varied between 174.60
and 270.58 ms. GPU cost remains unresolved. Transient allocations and
integrated world cost are unmeasured. Keep the study local, uncommitted
and disabled in normal play pending controlled profiling and playtesting.

### Survivor walking pace

**Playable human study, 2026-12-22. Visual feedback and performance review pending.**
Run [yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
with **F6**. Select the human with **P**, switch to third person with **V**
and lower the hands with **F**. Use **W** without Shift on level ground
and on the right flight at **3**. Turn on the landing to walk back down.
The scene's **Study Gait** switch restores the earlier pace when disabled.
The regular yard, H01, sprint setting and world player retain their defaults.

The old 5.5 m/s walk traversed 16 steps in about a second. The arms
continued their flat walking cycle independently of the boots. The
[study rig](../../addons/addon_character_calibration/mannequin.gd) now
uses distance along the ground for the stride and the supporting foot
for the stair cycle. The pelvis shifts over that foot, the opposite
shoulder leads and the hands follow the rotating shoulders. The upper
body leans from the hips, with more forward reach on ascent and a
downward glance on descent. The animation does not drive the camera.
The [yard](../../addons/addon_character_calibration/yard.gd) scales
standalone walking speed to the tread depth and limits crouch travel
to 0.8 m/s to keep it below upright walking speed.

[Four actions from three angles](../../.build/survivor-gait/20261222T012619243786Z/angles.jpg)
show the uncapped studio copy. The [capture record](../../.build/survivor-gait/20261222T012619243786Z/review.json)
identifies the same local resource as the [earlier walk](#normal-speed-full-body-review).
These synchronized views replay the 60 Hz simulation at 1×. The clips
include a short margin at each end of the stairs. The side view shows
the soles most clearly. The near steps obscure them in some other views.

| Action | Pace | Duration | Mean forward lean |
|---|---|---:|---:|
| [Walk](../../.build/survivor-gait/20261222T012619243786Z/walk.webp) | 1.40 m/s, one 1.40 m stride | 1.000 s | 5.2° |
| [Crouch and rise](../../.build/survivor-gait/20261222T012619243786Z/crouch.webp) | Stationary | 1.000 s | — |
| [Up](../../.build/survivor-gait/20261222T012619243786Z/up.webp) | 0.60 m/s horizontal, 1.92 steps/s | 9.017 s | 12.9° |
| [Down](../../.build/survivor-gait/20261222T012619243786Z/down.webp) | 0.65 m/s horizontal, 2.08 steps/s | 8.333 s | 7.4° |

The [Godot check](../../reports/checks/20261222T012619243786Z/console.log) found
one supporting boot within 2 mm on all 541 ascent and 500 descent
ticks, with no deeper tread penetration. Shoulder span stayed within
1 mm of 42 cm. Whenever the feet were separated by over 16 cm along
the direction of travel, the opposite hand led. Verification covers
this straight flight. Turns, arbitrary world stairs, equipment and
interpolated contact remain outside this capture.

#### Cost and reproduction

[Two unchanged passes](../../reports/checks/20261222T011958712817Z/console.log)
and [two gait passes](../../reports/checks/20261222T012218614041Z/console.log)
measured the same four tasks. The slower trips spent more time on
stairs, increasing the number of timed controller updates from 319
to 1,371. The studio then used 3,600 pose applications and the same
108 rendered views per trial. Each trial issued 2,700 draws covering
8,825,760 primitives, retained 160 bytes and added zero objects.

| Pass | Movement cycles/tick | Pose cycles (millions) | Thread ms | Render CPU / GPU ms |
|---|---:|---:|---:|---:|
| Prior 1 | 790,262 | 196.2 | 78.1 | 25.53 / 92.37 |
| Prior 2 | 753,689 | 129.5 | 62.5 | 26.17 / 84.31 |
| Study 1 | 869,164 | 151.5 | 62.5 | 24.13 / 106.25 |
| Study 2 | 945,431 | 166.7 | 62.5 | 26.92 / 89.14 |

Peak engine memory went from 166,907,026 to 170,297,458 bytes.
Peak private commit went from 1,572,687,872 to 1,574,072,320 bytes.
Dedicated GPU memory peaked at 679,931,904 bytes for both checks.
After consolidating the head and shoulder transform updates, the
[final run](../../reports/checks/20261222T012619243786Z/console.log) replayed
the same 1,101 motor positions twice per rig. For that equal workload,
the earlier rig took 92.63 and 92.05 million thread cycles, compared
with 103.14 and 105.06 million for the study, about 13% more. Neither
study pass retained extra bytes or objects. Transient allocations
were not traced. The measurement covers the character rig alone. Keep this opt-in experiment uncommitted and out of
normal play. Profile the shoulder, torso and head updates separately,
trace allocations, then repeat matched and integrated checks before
promotion.

The first timing attempt `20261222T012154506406Z` failed on an untyped
shoulder expression. The first render `20261222T012332193206Z` saved
a sheet and two flat-ground loops but rejected the longer stair loops
under the former 4 MiB file limit. The current review bounds the
complete set up front and checks each file against the same ceiling.

Run from the Godot project directory with the local study installed.
Append `--no-captures` for repeated cost checks without media.
The [additional storage allowance](../../docs/DEVELOPMENT_RETENTION.md#survivor-gait-study-allowance)
applies only to this study. New code is 0BSD and the original motion
and renders are CC0-1.0 by TerraForest contributors with OpenAI Codex.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 430 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --motion-review --gait-study
```

### Normal-speed full-body review

**Local study, 2026-12-22. Pending visual review.** Each loop shows
the same 60 Hz lab controller poses from the front, side and rear
three-quarter angles. The two diagonal views open out on the stairs.
Only the studio copy has its cap removed. The [comparison sheet](../../.build/survivor-motion/20261222T011256825210Z/angles.jpg)
shows one pose per action in the order below.

| Action at 1× | Duration | What to inspect |
|---|---:|---|
| [Walk](../../.build/survivor-motion/20261222T011256825210Z/walk.webp) | 883 ms | Arm swing against the opposite leg at 5.5 m/s |
| [Crouch and rise](../../.build/survivor-motion/20261222T011256825210Z/crouch.webp) | 1,000 ms | Hip drop, relaxed hands and seat under the vest |
| [Up](../../.build/survivor-motion/20261222T011256825210Z/up.webp) | 1,000 ms | Upright torso and fast leg turnover |
| [Down](../../.build/survivor-motion/20261222T011512810612Z/down.webp) | 983 ms | Forward boot placement and weight transfer |

The [first capture](../../.build/survivor-motion/20261222T011256825210Z/review.json)
samples every second physics tick for level walking and crouching.
Identical crouch frames share one duration. Stairs retain every tick.
The downhill camera cut off the leading sole during part of the first
loop. The [replacement](../../.build/survivor-motion/20261222T011512810612Z/review.json)
tracks 17 cm lower. Both passes used the same local resource and
controller settings. The side view shows the boots most clearly.
The top steps can obscure a boot in the uphill camera view.

The 16-step flight at station **3** takes about a second at the lab's
default pace. Review upper-body balance and cadence before changing
the rig. This is a studio replay. Runtime performance and other stair
types remain open in the [contact study](#crouch-and-stair-contact).
Original capture code is 0BSD and the original renders are CC0-1.0 by
TerraForest contributors with OpenAI Codex.

Reproduce from the project directory with the local study installed.
Append `--motion-action=down` to capture only the descent.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 210 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --motion-review
```

### Crouch and stair contact

**Playable human study, 2026-12-22. Pending visual and cost review.**
Open [yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
with **F6**. Use **P** to select the human, **V** for third person and
**Ctrl** to crouch. At **3**, walk straight up the right flight, turn on
the landing and walk down. The regular yard and world still load their
installed model.

The centre seam used to hang below the thighs as they rotated. The
[trouser shader](../../authoring/lab_survivor/lower.gdshader) now carries
the gusset around the hips with both legs. On the fixed yard flights,
the [rig](../../addons/addon_character_calibration/mannequin.gd) times each
step from distance along the flight. The supporting ankle stays over
one tread while the other clears the risers. The hips rise with the
transfer of weight and stay within leg reach. The yard supplies the
tread dimensions only in the study. The motor and camera are unchanged.

[Before and after](../../.build/survivor-plant/20261222T010021453453Z/compare.jpg)
compares the same controller positions. The [nine views](../../.build/survivor-plant/20261222T010021453453Z/angles.jpg)
and [manifest](../../.build/survivor-plant/20261222T010021453453Z/review.json) accompany
three synchronized front, side and rear views. The studio replays the
60 Hz lab controller poses against a narrow section of the same steps.

| Close-up | What to inspect | Playback |
|---|---|---|
| [Crouch and rise](../../.build/survivor-plant/20261222T010021453453Z/crouch.webp) | Centre seam, inside thigh and seat at full bend | ¼ speed |
| [Ascent](../../.build/survivor-plant/20261222T010021453453Z/up.webp) | Toe clearance and weight transfer onto the next step | ½ speed |
| [Descent](../../.build/survivor-plant/20261222T010021453453Z/down.webp) | Heel clearance and contact on the lower tread | ½ speed |

Stair footage covers the middle four steps at 1.375 m/s. The full
16-step test also ran twice per version at 5.5 m/s. For each tick,
the check compares the low sole vertices after boot rotation with
the 187.5 mm rises and 312.5 mm treads. A miss means neither boot
is within 2 mm. Penetrations count individual soles over 2 mm below
the surface.

| Speed and direction | Misses before | Misses after | Penetrations before → after |
|---|---:|---:|---:|
| Normal, up | 49/60 | 0/60 | 46 → 0 |
| Normal, down | 57/59 | 0/59 | 14 → 0 |
| Slow, up | 201/236 | 0/236 | 171 → 0 |
| Slow, down | 205/236 | 0/236 | 72 → 0 |

Both boots settled after stopping mid-flight in either direction.
Both versions reached the landings. The retained slow-replay capsule
positions matched exactly. These results cover straight motion at
physics ticks. Test render interpolation, turns, oblique entry, the
steeper flight and cottage separately before extending this to world
stairs. The solver currently requires facing within about 20° of the
flight axis. Ordinary ground probes remain available elsewhere.

[Godot 4.7.2 check](../../reports/checks/20261222T010021453453Z/console.log)
passed on a private desktop. Peak knee flexion came down from 121.8°
to 102.1° going up and from 117.9° to 98.9° going down compared with
the first planting pass. The crouch still reaches 137.8°.

Two 210-tick motor and pose runs took 153.2/160.7 million thread
cycles before and 157.3/156.7 million after (60.79/64.39 ms and
61.91/62.59 ms elapsed). The 663-tick slow run took 518.8 and
525.3 million cycles. Each 3,600-pose replay retained 160 bytes and
zero extra objects. Peak engine memory was 173,638,906 bytes. The
[whole check](../../reports/checks/20261222T010021453453Z/run.json) peaked at
2,155,307,008 bytes private commit and 1,216,802,816 bytes dedicated GPU.

| Trial | Pose cycles (millions) | Thread ms | Render CPU / GPU ms over 108 frames | Draws / primitives |
|---|---:|---:|---:|---:|
| Control 1 | 123.81 | 46.88 | 21.62 / 59.46 | 1,899 / 6,556,404 |
| Control 2 | 123.65 | 46.88 | 21.61 / 128.69 | 1,899 / 6,556,404 |
| Revised 1 | 122.96 | 62.50 | 22.26 / 164.08 | 2,012 / 6,808,432 |
| Revised 2 | 122.67 | 62.50 | 22.04 / 178.34 | 2,012 / 6,808,432 |

The [alternating recheck](../../reports/checks/20261222T010217791786Z/console.log)
also passed the contact tests. Starting with the revision, GPU time
rose through 57.35, 121.63, 156.91 and 168.90 ms regardless of which
model rendered. The revised poses consistently drew more geometry.
Normal-speed motor and pose work rose from 150.0/153.9 to 158.3/163.0
million cycles in the recheck. Slow movement took 534.6 and 530.0
million cycles. Keep this study out of normal play until steady-state
measurements separate visibility from shader cost, trace transient
allocations and rule out a regression on the normal-speed path.

The [study bake](../../authoring/lab_survivor/README.md#survivor-shape-and-workwear)
is `20261222T005011452912Z`. The control in
`.build/survivor-plant/before.res` is the prior knee study. Receipt
`20261222T005150023740Z` failed on an incomplete landing call, corrected
for preview `20261222T005226662896Z`. The [first pass](../../.build/survivor-plant/20261222T005538729338Z/angles.jpg)
kept contact but raised the knee excessively. Rephasing the hips exposed
a 3.28 mm miss in `20261222T005921497151Z`. The final pass keeps the
support foot planted farther onto the landing.

Reproduce from the project directory with both local resources present.
Add `--arm-preview` for the two sheets or `--no-captures` for an
interleaved cost check. Original code is 0BSD. Original study renders
are CC0-1.0 by TerraForest contributors with OpenAI Codex.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 210 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --knee-review --plant-review
```

### Knee folds in motion

**Local study, 2026-12-22. Visual approval and performance review pending.**
Previously the same small gathers followed the leg through every pose.
The centre of the knee turned abruptly in a deep crouch. The
[leg shader](../../authoring/lab_survivor/lower.gdshader) now spreads
flexion above and below the joint, tightens the cloth over the knee and
gathers it diagonally along the sides and back. The outer seam follows
the hinge as the thigh passes horizontal. The editable GLB, textures,
boot motion, collision geometry and motor remain unchanged.

[Before and after](../../.build/survivor-knees/20261222T004340131030Z/compare.jpg)
shows both libraries on identical joint samples. The
[angle sheet](../../.build/survivor-knees/20261222T004340131030Z/angles.jpg)
and [manifest](../../.build/survivor-knees/20261222T004340131030Z/review.json)
cover three views of each action. All three are rendered replays
of the 60 Hz lab controller. The first view is 12 degrees off centre.

| Action | Lab samples | Playback | Observation |
|---|---:|---:|---|
| [Walk](../../.build/survivor-knees/20261222T004340131030Z/walk.webp) | 53 | ½ speed | Side folds relax as the leg straightens. Peak knee flexion was 63.8°. |
| [Crouch and rise](../../.build/survivor-knees/20261222T004340131030Z/crouch.webp) | 31 | ¼ speed | Peak flexion reached 137.8°. The forearm passes in front of the near knee. |
| [Stairs](../../.build/survivor-knees/20261222T004340131030Z/stairs.webp) | 63 | ½ speed | The second flight at station 3 rises 3 m in 16 steps. Selected mid-flight flexion was 45.4°. |

The player stayed supported and reached the landing. The studio shows
a narrow section of the 187.5 × 312.5 mm steps aligned to the recorded
foot probes and body motion. Boot soles sometimes hover over a tread
or pass through a riser. The [stair follow-up](#crouch-and-stair-contact)
checks each sole against the tread throughout the climb. Review the trouser
seat and inside knee during the deepest crouch. These comparisons
do not establish satisfactory gameplay motion on uneven ground.

To play, open [yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
with **F6**. Select the human with **P** if needed, lower the hands
with **F**, switch to third person with **V** and crouch with **Ctrl**.
At **3**, use the flight on the right. The original model and player
settings in the regular yard and world remain available. Original
study renders are CC0-1.0 by TerraForest contributors with OpenAI
Codex. Original shader and review code are 0BSD.

The [study bake](../../authoring/lab_survivor/README.md#survivor-shape-and-workwear)
uses receipt `20261222T004252516810Z`. The control in
`.build/survivor-knees/before.res` is the hash-verified preceding
lower-body library. Reproduce the review from the project directory.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --headless --require "CALIBRATION failures=0" -- --bake-survivor --study-survivor --refresh-knees
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 210 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --knee-review
```

Append `--arm-preview` for the two sheets or `--no-captures` for
a timing recheck with alternating versions. Early preview
`20261222T003833001904Z` showed a blocked rear camera and a pinch.
Re-saving a loaded library lost compressed texture buffers, detected
in `20261222T004021816780Z`. After a parse failure in
`20261222T004058657188Z`, the corrected refresh reimported the
unchanged GLB, verified the other bake inputs against the control and
restored the textures. The completed review passed on a private desktop.
All 147 frames decoded with the expected durations and all five image
hashes matched the receipt manifest.

**Timing evidence.** Each pass applied 3,600 recorded poses and
rendered 108 frames at 760 × 580. Both versions used the same
12 samples per action, camera path and lights, without the studio
steps or captions in the timed viewport. Each reported 2,033 draw
calls, 7,043,068 primitives, zero additional retained objects and
160 retained bytes. These counts do not measure transient allocations.

| Pass in execution order | Pose cycles, millions | Thread CPU, ms | Viewport CPU, ms | GPU, ms |
|---|---:|---:|---:|---:|
| Original 1 | 120.41 | 46.875 | 21.33 | 61.60 |
| Original 2 | 119.28 | 46.875 | 22.32 | 139.30 |
| Revised 1 | 120.34 | 46.875 | 23.04 | 167.38 |
| Revised 2 | 114.19 | 31.250 | 23.14 | 190.41 |
| Recheck revised 1 | 119.72 | 62.500 | 22.82 | 58.66 |
| Recheck original 1 | 118.47 | 46.875 | 23.41 | 131.86 |
| Recheck revised 2 | 118.90 | 46.875 | 22.53 | 162.03 |
| Recheck original 2 | 137.13 | 46.875 | 22.02 | 173.69 |

[Review](../../reports/checks/20261222T004340131030Z/console.log)
and [alternating recheck](../../reports/checks/20261222T004455705324Z/console.log)
used one process each. Both included the two models and the yard.
Peak static memory was 167,964,993 and 167,966,869 bytes. Process
private peaks were 2,148,417,536 and 2,122,489,856 bytes and dedicated
GPU memory peaked at 1,216,733,184 bytes in both. GPU time rose by
pass order in both runs. Keep the study local and uncommitted pending
a stable, warmed comparison with allocation tracking and normal yard
and world measurements. No performance conclusion or promotion.

### Pelvis, trousers and boots

**Local study, 2026-12-22. Visual approval and performance review pending.**
In the [earlier walk](#uncapped-full-body-review) the pelvis intersected
two separate thigh shells. The thigh could reach the vest, the seat had
a hard horizontal edge and the boots stayed level through the swing.
The first revision still clipped the rear pocket corners and bent the
calves abruptly above the boots. A second pass left the boots too
upright when lifted. Both trial captures remain local.

The [standing](../../.build/survivor-lower/20261222T001228636242Z/standing.jpg)
and [mid-stride](../../.build/survivor-lower/20261222T001228636242Z/stride.jpg)
sheets show the revised seat, pleated pockets, tapered legs and boot
collars in the same six views. The [front, three-quarter and right profile
loop](../../.build/survivor-lower/20261222T001228636242Z/walk-front.webp)
shows the roll over the tread. The [rear, three-quarter and left
profile loop](../../.build/survivor-lower/20261222T001228636242Z/walk-back.webp)
shows the inseam and the cuff following the shin. Each loop has 52
distinct samples over 877 ms at the lab's 5.5 m/s walk input. Both
were decoded and verified against the [capture manifest](../../.build/survivor-lower/20261222T001228636242Z/review.json).

Use [yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
with **F6**, **P** to compare H01, **F** to lower the hands and **V**
to walk in third person. The [authoring notes](../../authoring/lab_survivor/README.md#mesh-and-rig)
cover the rebuild, hashes and licenses. Ten upper-body and grip mesh
payloads matched the previous study exactly. Original meshes, material
tiles and renders by TerraForest contributors with OpenAI Codex are
CC0-1.0, with 0BSD code. No changes to the installed survivor, world
selection, collision geometry or foot targets.

The studio checks the cloth endpoint against each boot and matches
cuff and boot angles. An independent calculation on the source mesh
at 52 flat-ground poses found the lowest planted lug within 0.003 mm
of the intended plane. The minimum sampled swing clearance was 6.79 mm.
These are pre-import geometry checks. Terrain contact, foot sliding
at world speed and crouch, stair and ladder silhouettes still need
interactive review. Review the walk against the ground before changing
gait or promoting the study.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 175 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --arm-review --lower-body
```

Append `--no-captures` for the walking cost check, or `--arm-preview`
for stills only. Bake receipt `20261222T001218045290Z` produced the local
library. `20261222T001306118211Z` passed 400 model swaps, eye tracking
and stair traversal. `20261222T001330643001Z` passed ladders, swimming
and held items. All three station endpoints matched the prior study
(`20261221T233723409651Z`). Each 4,680-tick path retained zero objects
and zero bytes. Across each 60-frame station test, reported primitives
rose by 722,160 and draw calls by 120. Ladder GPU time fell from 180.59
to 169.95 ms, pool time rose from 197.24 to 214.27 ms and item time
rose from 137.83 to 169.97 ms. These individual yard checks do not
establish a performance improvement.

The isolated 760 × 920 lower-body comparison used 5,200 pose updates
and 104 rendered frames from four angles per run. Both control runs
used the unchanged library preserved as `.build/survivor-lower/before.res`.
Receipt IDs below are under `reports/checks/20261222T…Z`.

| Measurement | Control 000546834626 | Control 000601245938 | Study 001407184399 | Study 001419862749 |
|---|---:|---:|---:|---:|
| Pose cycles, millions | 347.73 | 318.81 | 376.36 | 378.48 |
| Pose thread CPU, ms | 140.625 | 125 | 140.625 | 156.25 |
| Viewport CPU, ms | 25.47 | 23.92 | 22.05 | 22.40 |
| Viewport GPU, ms | 85.73 | 72.71 | 111.12 | 107.71 |
| Draw calls | 3,016 | 3,016 | 2,184 | 2,184 |
| Primitives | 5,350,176 | 5,350,176 | 7,115,264 | 7,115,264 |
| Peak static bytes | 154,350,339 | 154,369,668 | 155,702,531 | 155,702,531 |
| Peak private bytes | 1,125,744,640 | 1,178,619,904 | 1,163,202,560 | 1,156,505,600 |

All four retained zero additional objects and 160 bytes in the pose
loop. Peak dedicated GPU memory was 411,361,280 bytes in each run.
The counters do not cover transient allocation traffic. Draw calls
fell but pose cycles, primitive count and GPU time increased. Keep this
trial local and uncommitted. Before promotion, reduce the geometry and
pose costs, repeat both pairs with allocation tracing and rerun the yard
and world comparisons with the same motion and outputs.

### Uncapped full-body review

**Studio review, 2026-12-22.** The preceding [survivor study](../../authoring/lab_survivor/README.md#survivor-shape-and-workwear)
is shown with the cap surface removed on the studio instance only.
The [standing sheet](../../.build/survivor-full/20261221T235906450609Z/standing.jpg)
and [mid-stride sheet](../../.build/survivor-full/20261221T235906450609Z/stride.jpg)
use the same lighting, scale and angles. Compare the
[front, three-quarter and right profile](../../.build/survivor-full/20261221T235906450609Z/walk-front.webp)
with the [back, rear three-quarter and left profile](../../.build/survivor-full/20261221T235906450609Z/walk-back.webp).

The [manifest](../../.build/survivor-full/20261221T235906450609Z/review.json) records that study's hash,
receipt, image hashes and lens angles around the figure. The lab's
5.5 m/s walk input drives the pose in place. Each of the 52 samples
is rendered from all six angles before the next pose. Both 877 ms
loops were decoded and checked. No character or world changes.

The boots stay level in the swing and have plain grey areas at the
ankles. The trouser seat has a pronounced rounded join and the lifted
thigh meets the vest hem. Review these in motion before changing
the lower body. These images do not evaluate ground contact in a world.
Original renders by TerraForest contributors with OpenAI Codex use
the study assets under CC0-1.0. Studio code is 0BSD.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 165 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --arm-review --whole-survivor
```

### Thumb web and shoulder plaid

**Local playable study, 2026-12-22.** Run [yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
with F6, select the human with **P**, lower the empty hands with **F**
and use **V** for third person. The study changes the sleeve material
and bare hands. The separate right-hand grip and installed survivor
are unchanged.

| Godot detail | Standing | Walking at 5.5 m/s |
|---|---|---|
| Thumb web, front, three-quarter and palm side | [Skin and shape](../../.build/survivor-thumb-plaid/20261221T233554906924Z/thumb-stand.jpg) | [Thumb in motion](../../.build/survivor-thumb-plaid/20261221T233554906924Z/thumb-walk.webp) |
| Plaid, front, side and rear | [Shoulder](../../.build/survivor-thumb-plaid/20261221T233554906924Z/plaid-stand.jpg) | [Shoulder in motion](../../.build/survivor-thumb-plaid/20261221T233554906924Z/plaid-walk.webp) |

The [capture manifest](../../.build/survivor-thumb-plaid/20261221T233554906924Z/review.json) records the two baked
models and four media hashes. Both 156-frame loops show two strides per
view, sampled at the same hip phase and wrist position. The left column
shows the [preceding study](#underarms-and-relaxed-fingers), bake
231956854754. The right shows bake 233543652311. The inward angle
isolates the hand in the studio to keep the thigh out of the way.

The [generator](../../authoring/lab_survivor/build.py) reshapes three
rings at the thumb base into a saddle. The [first pass](../../.build/survivor-thumb-plaid/20261221T233426591570Z/thumb-stand.jpg)
still had a strip of stretched skin beside the index. The final mapping
separates the texture samples along that edge. The baked web check
found one reversed triangle on each previous hand and zero on each
revised hand. The same 104-sample offline walk check as the previous
study found at least 2.6 mm separation between nearby hand and trouser
triangle bounds on one axis.

The original T-pose projection squeezed the plaid into the armhole.
The [new cloth pattern](../../authoring/lab_survivor/README.md#mesh-and-rig)
follows the relaxed shoulder. The inner seam repeats at the same phase
and shares smoothed normals. All 1,104 side triangles per sleeve have
consistent UV winding. An offline estimate on 288 outer right shoulder
triangles per pose compared the long and short axes of the mapping from
texture to posed surface. A ratio of 1 means equal scale. The 95th
percentile fell from 3.11 to 1.73 standing and 3.33 to 2.02 across
26 walking poses. Some distortion remains near the inner shoulder.
The Godot studio detected zero reversed underarm faces on both models.

Use the [retained control](../../docs/DEVELOPMENT_RETENTION.md#player-views-and-h01)
and current local study bake. Append `--arm-preview` for stills
or `--no-captures` for current-model cost.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 150 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --arm-review --thumb-plaid
```

The two unchanged controls are the last two measurements of the
preceding bake. Receipt IDs have prefix `20261221T` and suffix `Z`.
All runs measured 5,200 poses and 104 frames with 2,760 draws and
6,356,064 primitives. The pose loop used 125 ms of thread CPU time
and retained 160 bytes and zero objects. Peak dedicated GPU memory
was 411,361,280 bytes. The cut adds 24 texture seam vertices per sleeve
and no triangles. Thirteen of 17 mesh payloads matched the control.

| Check | Pose cycles, millions | Viewport CPU ms | GPU ms | Peak static bytes | Peak private bytes |
|---|---:|---:|---:|---:|---:|
| Previous 232107207948 | 315.1 | 22.95 | 93.68 | 154,229,726 | 1,129,889,792 |
| Previous 232120623188 | 302.0 | 22.65 | 95.27 | 154,229,726 | 1,133,305,856 |
| Revised 233631102598 | 322.5 | 24.23 | 89.12 | 154,318,581 | 1,132,376,064 |
| Revised 233644640601 | 314.0 | 23.31 | 79.90 | 154,318,581 | 1,131,253,760 |

Headless yard 233659197499 passed tracking, 400 warm model changes and
both stair settings. Isolated yard 233723409651 passed the ladder, pool
and equipment rack. Each station advanced 4,680 ticks and rendered 60
measured frames. Pool CPU time was 765.6 ms over the ticks, up from
609.4 ms in 232158227875. The individual yard runs need repetition.

Keep the study local. Viewport CPU and peak static memory rose while
GPU times fell. Compare alternating runs with allocation tracing before
promotion. World, export, raised-arm appearance and visual approval
remain open. The [authorship record](../../authoring/lab_survivor/README.md#mesh-and-rig)
covers the CC0-1.0 cloth, mesh and renders and 0BSD code.

### Underarms and relaxed fingers

**Local playable study, 2026-12-22.** Run [yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
with F6. Select the human with **P**, empty his hands, lower them with
**F** and use **V** to walk in third person. The installed model is unchanged.

| Godot close-ups | Standing | Walking at 5.5 m/s |
|---|---|---|
| Sleeve, front, three-quarter and rear | [Seam](../../.build/survivor-details/20261221T232243562491Z/sleeve-stand.jpg) | [Arm swing](../../.build/survivor-details/20261221T232243562491Z/sleeve-walk.webp) |
| Hand, front, side and rear | [Resting curl](../../.build/survivor-details/20261221T232243562491Z/fingers-stand.jpg) | [Passing the pocket](../../.build/survivor-details/20261221T232243562491Z/fingers-walk.webp) |

The left column in each capture uses the preceding [arm study](#survivor-arms)
from bake 225846333267. The right uses bake 231956854754. The cameras
track the right shoulder and wrist. Both actors have the same hip phase
and walk input. The [manifest](../../.build/survivor-details/20261221T232243562491Z/review.json)
links the source digests to the private desktop receipt. Each 156-frame
loop lasts 5,263 ms. The second stride at each angle repeats the first.
The [first render](../../.build/survivor-details/20261221T232038653197Z/review.json)
sampled on either side of peak swing. The final render samples the peaks
directly so that adjacent frames differ at both turns.

The previous sleeve rotated through itself under the vest. The
[generator](../../authoring/lab_survivor/build.py) distributes the
compression over the inner seam. The [shader](../../authoring/lab_survivor/joint.gdshader)
also rolls it outward on descent. The [first preview](../../.build/survivor-details/20261221T231732670514Z/sleeve-stand.jpg)
without that roll still had reversed faces. Replaying the bend on the
baked vertices of both sleeves found 46 reversed triangles at rest and
1,069 occurrences over 26 walk samples on the control. Both counts were
zero on the revision. The check compares winding with rotated normals
on the shoulder section, excluding the hidden cap and the cuff.

The [pose](../../addons/addon_character_calibration/mannequin.gd) points
the thumbs forward and palms inward. Each finger has its own resting bend
and yields a few degrees with wrist motion. An 8 mm shift outward on
each lowered wrist gives the curled fingers room. An offline check of
right hand and trouser triangle bounds at rest and 104 walk samples
found at least 2.6 mm separation on one axis for every nearby pair.
This only covers the tested level walk. All 13 other mesh payloads
including GripR matched the previous GLB. The [source and licensing notes](../../authoring/lab_survivor/README.md#mesh-and-rig)
cover the original CC0-1.0 additions and captures and the 0BSD code.

Reproduce with the [local control](../../docs/DEVELOPMENT_RETENTION.md#player-views-and-h01)
and current study library. Append `--arm-preview` for stills or
`--no-captures` for the current model's cost.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 150 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --arm-review --arm-details
```

#### Matched sleeve and hand costs

Check IDs use the prefix `20261221T` and suffix `Z`. The two control
checks preceded the edits. Each check ran 5,200 poses and measured
104 viewport frames. All submitted 2,760 draws and 6,356,064 primitives.
The pose loop retained zero objects and 160 bytes in all four runs.
Dedicated GPU memory peaked at 411,361,280 bytes in each.

| Check | Pose cycles, millions | Pose CPU ms | Viewport CPU ms | GPU ms | Peak static bytes | Peak private bytes |
|---|---:|---:|---:|---:|---:|---:|
| Previous 231252099150 | 329.2 | 125.0 | 24.91 | 85.02 | 153,732,614 | 1,126,469,632 |
| Previous 231432986738 | 305.6 | 140.6 | 24.57 | 111.26 | 153,751,742 | 1,129,463,808 |
| Revised 232107207948 | 315.1 | 125.0 | 22.95 | 93.68 | 154,229,726 | 1,129,889,792 |
| Revised 232120623188 | 302.0 | 125.0 | 22.65 | 95.27 | 154,229,726 | 1,133,305,856 |

The headless yard 232133013372 passed switching, tracking and stairs.
The isolated yard 232158227875 passed ladders, swimming and the item rack.
The [next study](#thumb-web-and-shoulder-plaid) addresses the thumb web
and plaid. Review raised poses and tool contact in play. Keep the study
local pending review of the higher memory peaks,
allocation tracing, world and export checks. No performance gain claimed.

### Survivor arms

**Local playable study, 2026-12-22.** The previous pose held the elbows
wide and the long plaid sleeve obscured the hinge. In
[yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
select the survivor, lower the hands and use **V** to walk. Inspect the
shoulder slope, the exposed elbow and the hand passing the thigh pocket.

The Godot studio renders use the [study library](../../authoring/lab_survivor/README.md#survivor-shape-and-workwear)
and a hash-checked copy of its immediate predecessor from `f9cd39ab`.
The cap is hidden for comparison. TerraForest contributors with OpenAI
Codex made the revised mesh, poses and captures under CC0-1.0, using
the four existing texture sources. The new code and shaders are 0BSD.

| Local comparison | What to compare |
|---|---|
| [T-pose](../../.build/survivor-arms/20261221T230051488858Z/t-pose.jpg) | Previous on the left, revised on the right. Front, three-quarter, overhead and rear. |
| [Relaxed](../../.build/survivor-arms/20261221T230051488858Z/relaxed.jpg) | Previous on top, revised below. Front, three-quarter, side and rear. |
| [Walking](../../.build/survivor-arms/20261221T230051488858Z/walking.webp) | Previous on the left, revised on the right. Two strides each from the front, three-quarter and side cameras. |
| [Same instant in each view](../../.build/survivor-arms/20261221T230051488858Z/stride.jpg) | Compare the forward wrist angle, elbow and rearward swing. |

Both figures use the same 5.5 m/s lab walk input and hip phase. The
studio holds them in place. The decoded 1,248 × 800 loop has 156 frames
over 5,263 ms. The [capture manifest](../../.build/survivor-arms/20261221T230051488858Z/review.json)
records hashes and the private desktop receipt. The [first pass](../../.build/survivor-arms/20261221T225719473643Z/relaxed.jpg)
had a more angular shoulder and a pronounced elbow bump. Both local sets
follow the [retention rules](../../docs/DEVELOPMENT_RETENTION.md#player-views-and-h01).
The earlier head and ear controls 224941722816 and 224926641599 remain
pinned through visual comparison. Cold-retain after review.

The [generator](../../authoring/lab_survivor/build.py) offsets the
front and rear fullness, shapes the deltoid separately and shortens
the cuff by about 5 cm. The [skin shader](../../authoring/lab_survivor/joint.gdshader)
turns the upper skin around the elbow and keeps the lower forearm
connected to the existing wrist. The [pose](../../addons/addon_character_calibration/mannequin.gd)
brings the hands toward the hips and lets the wrists follow the forward
swing. In the editable model each sleeve and its hand still total
5,396 triangles. The additional 240 source triangles are in the
interchangeable right grip. Each wrist and hand matches the earlier
1,725 vertex positions from 27 mm behind the wrist to within 4 nm.

Run the protected studio from the project directory with the local
`.build/survivor-arms/before.res` control and the current study bake.
The control is the library from receipt 224819755898. Only the paired
capture needs it. Append `--no-captures` for current-model cost or
`--arm-preview` for stills without WebP encoding.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 150 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --arm-review
```

#### Matched arm costs

Check IDs use the prefix `20261221T` and suffix `Z`. Each process
advanced and fitted 5,200 walking poses, then timed 104 frames at
760 × 920 over four angles. Every run submitted 2,760 draws and
6,356,064 primitives. The pose loop retained zero objects and 160 bytes.
Dedicated GPU memory peaked at 411,361,280 bytes in each run.

| Check | Pose CPU cycles, millions | Viewport CPU ms | GPU ms | Peak static bytes | Peak private bytes |
|---|---:|---:|---:|---:|---:|
| Previous 225353410861 | 316.1 | 24.32 | 95.56 | 153,192,742 | 1,111,949,312 |
| Previous 225409599485 | 272.7 | 22.83 | 105.84 | 153,192,742 | 1,114,173,440 |
| Revised 225859985741 | 294.7 | 24.02 | 98.71 | 153,510,450 | 1,208,688,640 |
| Revised 225915320972 | 405.8 | 24.11 | 102.64 | 153,675,736 | 1,127,763,968 |

The right elbow moved from 286.0 to 253.7 mm off centre in the relaxed
pose. Its walking excursion fell from 41.2 to 10.4 mm. Both arm lengths
and skin alignment passed for each sampled pose. The study bake
(225846333267), headless yard (225933042770) and isolated abilities
(225958499358) passed. This includes tracking, 400 warm model changes,
stairs, the item rack, ladder and pool. The pool GPU time was 272.08 ms
over 60 frames. **Keep the trial local.** Investigate the slower second
CPU sample, peak memory and pool timing. Repeat with allocation tracing
and check the world and export before promotion. The [next study](#underarms-and-relaxed-fingers)
addresses underarm folds and open fingers. Extreme poses still need review.

### Sideburns and earlobes

**Revised in the local study, 2026-12-22.** Compare the
[previous uncapped head](images/survivor-study-head.jpg) with the
[same six angles](images/survivor-sideburns.jpg) and
[both ears at higher magnification](images/survivor-ear-detail.jpg).
These CC0-1.0 renders show the playable mesh with its cap removed in
the studio. The [manifest](images/manifest.json) records their sources.
Follow the [study instructions](../../authoring/lab_survivor/README.md#survivor-shape-and-workwear)
for the playable character. Use the protected isolated studio with
`--yard-review --survivor --study-survivor --t-pose --head --eye-cost`.
Replace `--eye-cost` with `--ear-detail` for the two rows of close-ups.

The hair used to end in a step at the temple. The taper now follows
the fine strands down toward the cheek. The lobe previously folded
out again behind its lowest point. The generator now checks that each
inner loop turns inward and upward. Both ears are closed surfaces of
392 vertices and 780 triangles each. Their lower edges have more
samples and their front attachments blend into the cheek. The outer
rim still shows some facets at high magnification.

All IDs below are checks from 2026-12-21 UTC on `8cc709fd` modified.
Keep the previous still and turn (223825748487, 223839205248) and
intermediate renders (224536560975, 224656956911) pinned for visual
review of the cheek corner and lobe outline. Cold-retain them afterwards.
The final bake (224819755898), ear detail (224926641599) and head sheet
(224941722816) passed. The protected yard check (224900876875) passed
tracking, head seams, switching and stairs. The first round trip retained
60 objects and 29,277,342 bytes. The next 400 retained zero objects and
zero bytes.

#### Matched head checks

Add `--no-captures` to the head command. Each run rendered 60 timed
frames, 1,020 draws and 2,662,160 primitives. The uncapped survivor
kept 17,437 vertices and 33,716 triangles.

| Study and checks | Viewport CPU ms | GPU ms | Peak static bytes | Peak private bytes |
|---|---:|---:|---:|---:|
| Before 224355117125 / 224410417421 | 16.46 / 15.04 | 44.58 / 44.57 | 160,603,193 | 1,139,101,696 |
| Revised 224831209153 / 224846028747 | 14.49 / 13.62 | 45.19 / 44.59 | 160,607,641 | 1,138,741,248 |

Head rendering retained zero objects and bytes. Dedicated GPU memory
peaked at 411,357,184 bytes throughout. Each run reused 6,000 of
12,000 standing poses and retained 160 bytes with zero net objects.
Standing CPU cycles went from 281.8 / 292.8 million to 279.0 / 282.4
million. The saved head sheet run measured 51.49 ms GPU. GPU timings
remain variable and transient allocations remain untraced. Review
the taper and attachment in motion and resolve the wider study cost
before promotion.

### Survivor shape and workwear

**Playable study, 2026-12-22 local time.** Open
[yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
with **F6**. Choose the survivor with **P** if the saved choice is H01.
Inspect the matching figure at **1**, switch to third person with **V**
or raise the hands with **F**. The study uses a local
[mesh library](../../authoring/lab_survivor/README.md#survivor-shape-and-workwear).
If it is missing, the scene warns and uses the installed model. The regular
yard and world still load their previous library.

Compare the [previous turns](images/survivor-look.jpg) with the
[revised shoulders, cuffs and vest](images/survivor-study.jpg) or watch
the [six-second uncapped turn and blink](images/survivor-study.webp).
The [six head angles](images/survivor-study-head.jpg) show the change in
profile, jaw, ear rim and hair direction. The cap is hidden in the studio.
The [generator](../../authoring/lab_survivor/build.py) deepens the nasal
root, cheek and lower lip transitions. On the baked centreline, the brow
projects 6.56 mm beyond the nasal root and the chin 6.14 mm beyond the
crease below the lip. The shirt now tapers around the upper arm and
elbow. The cuffs have angled folds, the forearm texture has a continuous
direction and the four pockets, snaps and zipper have actual depth.

These are CC0-1.0 calibration renders from Godot on `8cc709fd` modified.
The [manifest](images/manifest.json) identifies the files and hashes.
All check IDs here use the prefix `20261221T` and suffix `Z` in
`reports/checks`. The two turns and blink (223805727526), six angles
(223825748487) and 119 distinct decoded frames over 6,000 ms
(223839205248) came from the protected private desktop. Retain the
previous controls 215843839045 and 215916568488, first pass comparisons
222725439063 and 222755266585 and revised binding 223805727526 for
visual review. Cold-retain those pinned receipts after comparison.

The study bake (223214622380) and inherited scene (223635597562)
passed the profile, seam, material, eye tracking, model switch and
stair checks. The installed model passed the same yard route
(223740153037). Both completed the smooth and raw stair runs with
zero airborne ticks. The isolated study with `--abilities --yard-review
--no-captures` (223700872908) checked the item rack, ladder and pool.
Each path ran 4,680 ticks with zero net objects or retained bytes.
The torso pose sheet also rendered within the capture limit (223407018994).

#### Matched study costs

Use the [studio commands](../../authoring/lab_survivor/README.md#editing-the-survivor)
with `--eye-motion --torso --no-captures` or
`--head --eye-cost --no-captures`. Add `--study-survivor` only for
the new model. The table shows totals per run. Torso uses 180 frames
and 4,500 draws. Head uses 60 frames and 1,020 draws. Timing excludes
image encoding. Each standing test issues 12,000 poses with 6,000 reused.

| Model and check IDs | Primitives | Viewport CPU ms | GPU ms | Standing CPU cycles (millions) |
|---|---:|---:|---:|---:|
| Installed torso 221715892860 / 221829140997 | 9,698,400 | 39.98 / 43.03 | 201.62 / 160.78 | 361.8 / 364.9 |
| Study torso 223309982599 / 223325364734 | 10,842,480 | 38.58 / 36.61 | 263.11 / 221.74 | 326.5 / 325.2 |
| Installed head 221845025259 / 221859339818 | 2,280,800 | 16.22 / 13.98 | 43.20 / 43.08 | 287.9 / 406.5 |
| Study head 223340690458 / 223354358685 | 2,662,160 | 12.05 / 12.51 | 44.57 / 44.33 | 264.8 / 272.8 |

Across 181 gaze updates the installed model took 6.59 / 6.73 ms and
the study 5.65 / 5.69 ms. Both retained 176 bytes for gaze, 160 bytes
for standing and zero net objects. The head renders retained zero bytes.
In the headless yard the first model switch round trip retained 59
objects and 29,198,886 bytes installed, 60 and 29,277,342 in the study.
All 400 subsequent switches retained zero objects and bytes in each.

| Peak bytes across each pair | Godot static | Private commit | Dedicated GPU |
|---|---:|---:|---:|
| Installed torso | 151,161,884 | 1,110,257,664 | 420,200,448 |
| Study torso | 158,763,455 | 1,268,781,056 | 411,353,088 |
| Installed head | 158,606,039 | 1,135,374,336 | 411,357,184 |
| Study head | 160,238,077 | 1,135,796,224 | 411,357,184 |

**Pending review.** GPU totals increased in both pairs. The first
study torso run also has a high private memory peak. The [later ear
revision](#sideburns-and-earlobes) addresses the sharp temple fade
and rear earlobe. Check shoulder trim under arm rotation, and
pocket and cuff clearance while holding items. Before promotion,
separate mesh and shader costs, trace transient allocations and repeat
matched yard, world and export checks. Keep this study local meanwhile.

### Head and neck motion

Watch the [uncapped survivor from waist to crown](images/survivor-look.webp)
or [compare the two turns and the blink](images/survivor-look.jpg).
These are studio renders from the lab on `8cc709fd` modified. The six
seconds contain 119 distinct decoded frames from 180 samples at 30 Hz.
The cap is omitted on the inspection copy only. The previous fixed-head
controls 214133292651 and 214149126776 have review pins until the two
sequences have been visually compared. Cold-retain them afterwards.

In the standalone [yard](../../addons/addon_character_calibration/yard.tscn)
select the survivor with **P** if necessary, press **1** and walk from
side to side in front of the clothed reference. In third person, look
up and down to see the playable survivor follow pitch. Only the lab
starts the [neck movement](../../addons/addon_character_calibration/mannequin.gd).
The eyes lead the turn. As the skull catches up they rotate back toward
centre to keep looking at the same spot. The [neck shader](../../authoring/lab_survivor/neck.gdshader)
twists the existing skin loops and keeps the lower rings aligned with
the vest. The camera, hands and cached body poses retain their own pivots.

Run the [protected studio check](../../authoring/lab_survivor/README.md#editing-the-survivor)
with `--eye-motion --torso` (215916568488), adding `--full-face --eyes`
for stills (215843839045). Both checked the lead, lift, reversal, return
to neutral, collar attachment and blink. The initial yard check
215725055779 expected the head to be partway through its turn at 0.3 s.
The eyes were already tracking but the head was still changing direction.
With `--yard-steps --survivor --eye-tracking` the headless check
215818912682 measured both times. The head turned 1.4° and 3.5° toward
the visitor at 0.3 s and reached 15.8° to either side by 0.8 s. The gaze
stayed on target. Model switches, first and third person and stairs passed.

#### Matched motion costs

Append `--no-captures` to the torso command. All runs used the protected
private desktop, the same targets, 720 × 800 viewport, 180 rendered
frames, 4,500 draws and 9,698,400 primitives. The final time sample
closes the sequence. Gaze time covers 181 updates. Render times exclude
readback and encoding. The standing check alternated pitch and rest
over 12,000 poses and reused 6,000 of them in each run.

| Check IDs on 2026-12-21 UTC | Gaze CPU ms | Viewport CPU ms | GPU ms | Standing CPU cycles (millions) |
|---|---:|---:|---:|---:|
| Before 215223534358 / 215325475252 | 2.598 / 2.521 | 45.841 / 45.308 | 260.070 / 234.288 | 306.1 / 271.2 |
| Moving 215551027509 / 215639266035 | 6.939 / 5.899 | 37.239 / 36.302 | 249.624 / 269.421 | 333.8 / 330.8 |

Gaze work rose from 9.55 / 9.35 to 18.03 / 17.33 million cycles.
Net object change was zero. Net static bytes during gaze rose from
80 to 176. Standing retained 160 bytes in all four runs. Peak static
bytes were 150,941,434 / 150,929,784 before and 157,422,352 / 151,147,140
after. Peak private bytes were 1,095,004,160 / 1,094,754,304 before and
1,215,205,376 / 1,104,265,216 after. Dedicated GPU peaks went from
402,382,848 / 393,535,488 to 420,200,448 / 411,353,088 bytes. Net counts
do not establish transient allocations. Keep the trial local and out
of normal gameplay. Profile transform updates and shader parameter
uploads, trace allocations and repeat at matched clocks before promotion.
Visual approval, world and exported checks remain open.

### Eyelid and inner corner revision

Review the [six-second uncapped portrait](images/survivor-blink.webp),
[both glances and full closure](images/survivor-blink.jpg) and
[enlarged lid detail](images/survivor-lid-detail.jpg). Compare with the
[previous eye poses](images/survivor-eyes.jpg) on `8cc709fd`. The two
earlier receipts 212725073894 and 212736618571 have review pins for
this reported defect. Cold-retain them after visual comparison.

The open lid used to pull the same strip of skin down over the iris.
The [shader](../../authoring/lab_survivor/neck.gdshader) now projects
skin in the deformed position and keeps the narrow lash band attached
to the moving edge. The [mesh generator](../../authoring/lab_survivor/build.py)
rounds the ends of the openings and softens the transition into the nose.
The first close-up 213759686484 still showed a bright highlight near
the inner corner. The revised bake 213852409587 softens those normals
and increases local roughness. At extreme magnification a thin highlight
remains at a grazing angle. The preview holds the head still and removes
the cap only on the studio copy. The playable human retains it.

Repeat the isolated survivor T-pose [studio checks](../../authoring/lab_survivor/README.md#editing-the-survivor)
with `--eyes --lid-detail` (213903677503), `--eye-motion --full-face`
(214149126776), or both `--eye-motion --full-face --eyes` (214133292651)
for the three still frames. The animation uses 180 time steps at 30 Hz
and stores 35 frames with variable durations. Both lids close near 2.43
and 5.50 seconds. All 800 × 960 frames decoded and pixels outside the eye
region stayed fixed. The headless check 214108916320 verified both
visitor positions, model and camera switches, collar seam, lid masks
and stairs. These runs used the protected launcher on a private desktop.
World and export checks remain outside this revision.

#### Matched blink costs

Append `--no-captures` to the full portrait command. Each run measured
one viewport frame per distinct pose after warmup. Each pair uses the
same inputs, camera and lighting. Totals cover 35 rendered poses, 560
draws and 1,329,720 primitives per run, with zero net objects and bytes
across the measured render intervals. The capped geometry is unchanged
in count at 15,816 vertices and 31,182 triangles.

| Model and receipts | Viewport CPU ms | GPU ms | Peak static bytes | Peak private bytes |
|---|---:|---:|---:|---:|
| Before 213540685760 / 213554321048 | 6.746 / 6.936 | 29.127 / 26.849 | 150158085 / 150138652 | 1100763136 / 1110278144 |
| Revised 214029888618 / 214045544992 | 6.813 / 6.580 | 26.794 / 26.800 | 150918932 / 150918932 | 1107054592 / 1106411520 |

Dedicated GPU peak was 393,580,544 bytes throughout. The final saved
portrait run took 6.948 ms of viewport CPU and 29.599 ms of GPU time
for the same 35 poses. Peak static memory increased by about 0.75 MiB.
Keep this revision local pending visual acceptance, allocation tracing
and an explanation of the higher peak before promotion.

### Moving eyes

Watch the [four-second Godot render](images/survivor-eyes.webp) or inspect
the [six poses](images/survivor-eyes.jpg). The two columns show open and
closed eyes, opposite glances, then partial closure and a side view.
At station **1**, enable the human with **P** if necessary and step to
either side of the survivor standing next to H01. The reference looks at
the visitor's eye position with limited turns. The playable human follows
look pitch with occasional small glances. Both use the same blink controller.
The first-person camera stays clear through blinks. H01 keeps its own eyes.

The [source and bake](../../authoring/lab_survivor/README.md) replace the
painted eyes with recessed sockets, lid loops and two separately rotating
globe meshes. The lids meet in about 77 ms, pause for 34 ms and reopen
over 130 ms. A private random stream schedules blinks 2.45 to 5.35 seconds
apart after the first blink. There is no facial expression rig or gaze
replication. At extreme close range the lid texture stretches slightly
and the inner corners still look angular in profile.

The first studio pass 212020132567 showed bright whites and stretched
lash lines. The second pass 212244309790 restored the hazel iris, added
lid shading and reduced stretching. Bake 212326442888 softens the lid
fold during closure and reduces the size of the catchlight. Studio
checks 212725073894 and 212736618571 use that library. The animation
exercises the actual controller for four seconds at 30 samples per second,
storing 21 frames with variable durations. It checks convergence, gaze
direction, closure, reopening and unchanged head and camera transforms.
The closed-eye reference 212020132567 and the preceding static portrait
pair 211207008581 and 211219600395 have `.retain` pins for visual review.
Cold-retain those receipts once that comparison is signed off.

Use the protected [studio commands](../../authoring/lab_survivor/README.md#editing-the-survivor)
with `--eyes` or `--eye-motion`. Check 212620607048 used headless
`--yard-steps --survivor --eye-tracking`. The standing reference followed
both visitor positions, both model and camera switches passed, and both
stair returns had zero airborne ticks. Isolated yard review 212644529233
covered the item rack, ladder and pool. The protected
[project compilation](../../reports/project_script_compilation/10dcd85bfde2ca338712823a8e09c15bf5ba8c2ecb3e5e19b2245d3276230672/run.json)
passed all 1,968 scripts. No island or export run was made for these eyes.

#### Eye measurements

Two unchanged runs and two revised runs used the isolated survivor review
with `--no-captures`. Add `--t-pose --head --eye-cost` to repeat the head
test. The six-angle test covers 60 measured viewport frames, followed by
12,000 standing poses at 60 Hz with alternating pitch changes and holds.
Both versions reused 6,000 body poses and retained zero net objects and
160 bytes in the pose loop. The head rendering intervals, both 4,680-tick
yard paths and the 400 warm changes retained zero objects and bytes.
Transient allocations remain untraced.

| Test | Before, two runs | Moving eyes, two runs |
|---|---:|---:|
| Standing thread cycles | 247153639 / 240738333 | 297328139 / 278023340 |
| Standing CPU ms | 109.375 / 93.750 | 109.375 / 109.375 |
| Standing elapsed ms | 99.501 / 96.988 | 123.666 / 113.693 |
| Head viewport CPU ms | 11.920 / 12.912 | 12.321 / 12.267 |
| Head viewport GPU ms | 43.316 / 43.132 | 43.294 / 43.065 |
| Head draws / primitives | 900 / 2117120 | 1020 / 2280800 |
| First switch and return ms | 267.848 / 256.707 | 256.554 / 279.706 |
| Retained objects and bytes after first return | 43, 665545 / 665465 | 53, 889640 / 889640 |
| 400 warm changes ms | 7.804 / 7.964 | 8.658 / 7.889 |

| Model and station | Path CPU ms | Viewport CPU ms | GPU ms | Draws / primitives per 60 frames |
|---|---:|---:|---:|---:|
| Before, 3 | 531.250 / 531.250 | 17.903 / 16.228 | 271.548 / 306.812 | 7320 / 21983640 |
| Moving eyes, 3 | 593.750 / 578.125 | 18.410 / 17.992 | 201.680 / 244.084 | 7320 / 21983400 |
| Before, 7 | 546.875 / 562.500 | 16.304 / 16.914 | 324.320 / 329.429 | 6240 / 17887320 |
| Moving eyes, 7 | 593.750 / 562.500 | 17.154 / 19.318 | 107.463 / 104.364 | 6240 / 17887080 |

| Test and receipts | Peak static bytes | Peak private bytes | Peak dedicated GPU bytes |
|---|---:|---:|---:|
| Before head 211548640788 / 211619079182 | 153874715 / 153874683 | 1097539584 / 1095139328 | 393515008 |
| Moving eyes 212439519613 / 212510033657 | 157255671 / 157573684 | 1111613440 / 1113804800 | 393515008 |
| Before yard 211601773845 / 211632931692 | 159662188 / 159662188 | 1389264896 / 1381883904 | 595009536 |
| Moving eyes 212453124595 / 212522521611 | 162765556 / 163083569 | 1484857344 / 1403052032 | 595009536 |

The capped figure now has 15,816 vertices and 31,182 triangles. Visible
eyes add two draws. The yard paths end at the same positions and their
first-person draw counts match. The large GPU timing spread covers the
whole yard and cannot be attributed to the eyes. Standing cycles, peak
memory and some yard CPU timings increased. Keep this local and uncommitted.
Profile transform and shader updates with allocation tracing and repeat
the paths under matched clocks before considering promotion.

### Dedicated face texture

Compare the [previous head](images/survivor-head.jpg) with the
[revised head](images/survivor-face-head.jpg) under the same lighting.
The [three closer views](images/survivor-face.jpg) show the eyes,
nostrils and closed lips. The [capped comparison](images/survivor-face-capped.jpg)
uses the playable model with arms extended and at rest.

The original face sampled about 90 pixels across from a full-body image.
The new [portrait](../../authoring/lab_survivor/face.png) supplies up to
1,050 pixels across the face. The [generator](../../authoring/lab_survivor/build.py)
adds geometry for eyelid folds, the bridge, tip and wings of the nose,
philtrum, lips and chin. The same shader handles both sides of the head
seam. It varies roughness at the eyes and mouth. The ears and hair use
the previous atlas. In this earlier revision the gaze and mouth were fixed, and the texture gets
softer towards the temples. The first pass (210709124501) had a pointed
nose in profile. The revised bake (210918117108) rounds the tip and
removes 1,564 triangles from that pass.

The open pose now uses 14,446 vertices and 28,450 triangles with the cap.
The uncapped studio copy uses 14,096 vertices and 27,806 triangles.
The bake and yard check match both eye centres, nose and lip seam to
the portrait, check eye gloss and verify all 88 shared seam vertices.
Use the [studio commands](../../authoring/lab_survivor/README.md#editing-the-survivor)
with `--head` for six views or `--head --face` for the close-ups.

Run 210929691052 has a `.retain` pin for visual review of the new
landmarks. Cold-retain that close-up after review. Runs 211207008581
and 211219600395 verify the head angles and cap fit. The stair check
211114821030 reported no airborne ticks on either return. The item,
ladder and pool check 211137317912 passed in the yard. The protected
[project compilation](../../reports/project_script_compilation/b76fdb4463289549ed22cbb9c0d93d37f01583ab9525f1694d93f86788a74e33/run.json)
passed all 1,968 scripts with unchanged inputs. The face revision was
tested in the lab. World and export checks were outside this run.

#### Face measurements

Use the protected isolated review commands with `--no-captures` and
`--survivor`. The head test uses `--t-pose --head` and totals ten measured
frames after six warmups at each of six angles. For the yard, omit
both studio flags. Each path covers 4,680 ticks and 60 measured viewport
frames. Endpoints matched the continuous head revision below. Viewport
timings include the scene. The draw and primitive counters cover each
whole rendered frame. Each pair lists two independent runs in order.

| Model and test | Path CPU ms | Viewport CPU ms | GPU ms | Draws / primitives per run |
|---|---:|---:|---:|---:|
| Before, head | — | 12.366 / 13.238 | 42.552 / 41.989 | 900 / 1610960 |
| Portrait, head | — | 13.466 / 13.515 | 44.136 / 43.180 | 900 / 2117120 |
| Before, 3 | 609.375 / 546.875 | 16.237 / 17.475 | 274.514 / 243.280 | 7320 / 21730560 |
| Portrait, 3 | 578.125 / 593.750 | 16.056 / 18.395 | 254.304 / 233.921 | 7320 / 21983640 |
| Before, 7 | 593.750 / 562.500 | 31.843 / 15.981 | 286.107 / 252.406 | 6240 / 17634240 |
| Portrait, 7 | 562.500 / 578.125 | 16.192 / 17.084 | 317.661 / 251.251 | 6240 / 17887320 |

| Test and receipts | Peak static bytes | Peak private bytes | Peak dedicated GPU bytes |
|---|---:|---:|---:|
| Before head 210152636486 / 210228438638 | 152728167 / 152728135 | 1092980736 / 1095856128 | 393535488 |
| Portrait head 211006862905 / 211039915903 | 153714008 / 153863670 | 1090957312 / 1095598080 | 393515008 |
| Before yard 210211315460 / 210240677885 | 158516148 / 158516036 | 1390891008 / 1387282432 | 595009536 |
| Portrait yard 211020629151 / 211052683027 | 159501589 / 159651107 | 1429729280 / 1389731840 | 595009536 |

The first switch and return rose from 226.562 / 205.738 ms to
246.555 / 252.753 ms. It retained 43 objects and 665465 / 665401
static bytes, up from 42 and 662347 bytes. The next 400 switches
took 7.932 / 8.201 ms before and 7.682 / 7.746 ms after. Warm
switches, head timing intervals and path loops retained zero objects
and bytes. Transient allocations remain untraced. Profile portrait
decode and head drawing separately before promotion. The studio cost
increased and the yard results are mixed. This remains a local trial.

### Continuous head and neck

**Reworked, pending visual review.** Inspect the [uncapped close-ups](images/survivor-head.jpg)
from the front, three-quarter angle, profile, below the chin, behind the
ear and above the nape. Compare the [previous capped views](images/survivor-shoulders-front.jpg)
with the [same views after the change](images/survivor-head-capped.jpg).
Only the inspection copy drops the cap. This earlier texture looked
soft at this magnification, particularly around the eyes and temples.

The old neck intersected a closed jaw. The [source](../../authoring/lab_survivor/README.md)
now builds one closed surface from the collar to the crown. The
[neck shader](../../authoring/lab_survivor/neck.gdshader) blends the
baked shadow into neutral skin and moves the base with the vest. The
head stays on the eye pivot. The capped figure has 12,337 vertices and
24,232 triangles in the open pose. The uncapped copy has 11,987 and 23,588.

The first uncapped check 204819213994 showed stretched hair and a dark
stripe under the jaw. The next 205045620850 still had a crease behind
the ears. After smoothing that contour, check 205309203554 found the
standard Godot mesh conversion had rounded apart the positions along
the texture boundary. The revised bake 205358480358 preserves source
precision on the head. All 88 shared positions matched after reloading,
with matching normals, neck weights and complexion blending. Review
205432203624 shows the bare head. Run 205444142003 checks cap fit.
The [calibration test](../../tests/character_calibration.gd) also checks
the collar transform after interpolation. The headless stair check
205409363690 passed with zero airborne ticks on both cottage returns.

Run 205601716108 checked the ladder, water and existing item rack.
The read-only Island 1703 test 205634983280 checked Lab → Original → Lab
with the same save hash, inventory, held tool and initial pose as the
shoulder run 203733094440. Both produced pose hash 398593514 for 48,000
samples. The latest run used 2,187.5 ms of thread CPU with zero net
objects or bytes and raised a memory warning at 4,544,049,152 private
bytes. The world still emits the existing `general_world.png` image
loading warning. Exports were outside this check. All checks used the
protected private desktop. [Godot compiled all 1,968 scripts](../../reports/project_script_compilation/169f473a98fa1cf1994f0ba31f590569b850d87a51ed0c17b25c7c03cb14df84/summary.archive.json)
with unchanged inputs.

#### Head revision measurements

IDs use the same reports path and retention policy as the shoulder checks
below. Each cell gives two runs in order. Totals cover 4,680 movement
ticks per route and 60 viewport frames after 12 warmups. The endpoints
remained (9, 3.004, −3.600002) and (16.5, 1.004, −7.949733).

| Model and station | Movement CPU ms | Viewport CPU ms | GPU ms | Draws / primitives per run |
|---|---:|---:|---:|---:|
| Before, 3 | 562.500 / 546.875 | 16.821 / 17.924 | 142.429 / 160.609 | 7260 / 21597840 |
| Continuous, 3 | 531.250 / 578.125 | 17.569 / 18.067 | 205.816 / 239.877 | 7320 / 21730560 |
| Before, 7 | 546.875 / 578.125 | 15.287 / 16.826 | 128.143 / 138.128 | 6180 / 17501520 |
| Continuous, 7 | 562.500 / 546.875 | 18.407 / 17.253 | 244.929 / 243.437 | 6240 / 17634240 |

| Version and runs | Peak static bytes | Peak private bytes | Peak dedicated GPU bytes |
|---|---:|---:|---:|
| Before 204318208269 / 204336028659 | 159973615 / 159973279 | 1378439168 / 1372250112 | 595009536 |
| Continuous 205455756321 / 205513231067 | 161776600 / 161947914 | 1427808256 / 1392947200 | 595009536 |

The first switch and return took 182.639 / 185.479 ms before and
198.093 / 203.120 ms after. Retained objects rose from 40 to 42 and
static bytes from 486762 / 486538 to 662315 / 662283. The next 400
switches took 7.909 / 8.723 ms before and 7.802 / 9.019 ms after.
Both path loops and warm switches retained zero objects and bytes.
Transient allocations remain unmeasured. The isolated yard reported one
more draw and 2,212 more primitives per frame. GPU time increased on
both routes. These viewport timings include the scene. Profile the head
material and shadows separately under matched GPU conditions before
promotion. The trial stays local and uncommitted.

### Shoulders, nape and ears

**Reworked, awaiting visual review.** Each Godot sheet compares the T-pose
on the left with the standing pose on the right, using the same rig,
camera and lighting as the earlier close-ups.

| Angles | Previous | Current |
|---|---|---|
| Front, three-quarter, profile | [Raised shoulders](images/survivor-torso-front.jpg) | [Neck, collar and lowered sleeves](images/survivor-shoulders-front.jpg) |
| Rear three-quarter, back, overhead | [Nape and pinched vest](images/survivor-torso-rear.jpg) | [Hair, ears and upper back](images/survivor-shoulders-rear.jpg) |

The new shoulder slope follows the trapezius into the vest. The sleeve
caps settle as the arms lower. A fitted binding follows the base of the
neck, with a lower opening at the throat. The [generator](../../authoring/lab_survivor/build.py)
checks for at least 1 mm clearance at the exposed binding samples in the
neutral pose. An earlier fitting exposed skin through the vest in the
front capture 202715533074. Review the final fit in 203316889744 and
203331258846. The ears have sculpted rims and lobes. The hair is a
textured crop following the scalp. The jaw transition visible in these
profiles prompted the [next revision](#continuous-head-and-neck).
Check sleeve intersections in extreme poses in play.

The shoulder revision used 11,798 vertices and 23,136 triangles. The GLB also
stores a separate closed grip. The source and runtime hashes are recorded
in the [authoring notes](../../authoring/lab_survivor/README.md).

Additional captures show the [full T-pose](images/survivor-shoulders-full.jpg),
the [playable survivor in the yard](images/survivor-shoulders-yard.jpg)
and [first person with the pickaxe](images/survivor-shoulders-island.jpg).

#### Shoulder revision checks

These are paired runs of the same routes in the yard. Each station used
4,680 movement ticks, 12 warmup frames and 60 measured frames. Both
versions finished at (9, 3.004, −3.600002) and (16.5, 1.004, −7.949733).
Timing columns give totals in ms. IDs refer to
`reports/checks/20261221T<ID>Z/run.json` or the retained archive.

| Version and station | Movement CPU | Viewport CPU | GPU | Draws / primitives per run |
|---|---:|---:|---:|---:|
| Before, 3 | 546.875 / 578.125 | 28.627 / 16.348 | 156.526 / 133.102 | 7200 / 21472080 |
| Reworked, 3 | 562.500 / 546.875 | 17.999 / 18.418 | 151.646 / 146.682 | 7260 / 21597840 |
| Before, 7 | 546.875 / 578.125 | 17.056 / 17.029 | 139.451 / 130.675 | 6120 / 17375760 |
| Reworked, 7 | 515.625 / 562.500 | 16.879 / 16.292 | 147.471 / 145.885 | 6180 / 17501520 |

| Version and runs | Peak static bytes | Peak private bytes | Peak dedicated GPU bytes |
|---|---:|---:|---:|
| Before 202229430648 / 202252736617 | 159150635 / 159150379 | 1367674880 / 1367240704 | 594874368 / 595009536 |
| Reworked 203355832629 / 203411920790 | 159787951 / 159966199 | 1418514432 / 1368223744 | 595009536 / 595009536 |

The first switch and return rose from 136.910 / 128.699 ms to
200.968 / 184.372 ms. Retained objects rose from 38 to 40 and static
bytes from 453922 / 453666 to 486538 / 486826. The next 400 switches
took 7.806 / 9.095 ms before and 7.801 / 7.720 ms after. Those switches
and both route loops had zero net objects and bytes. Transient allocations
remain unmeasured. The yard submits one extra draw per measured frame
and station 7 GPU time increased. Keep this trial uncommitted. Profile
first-load texture decoding and the additional material before promotion.

All checks used the protected private desktop. Run 203429077877 passed
the ladder, swimming, tool rack and model changes. Run 203851203609
checked the shared atlas, sleeve shader flags, stair support and clearance.
The read-only Island 1703 run 203733094440 exercised Lab → Original → Lab,
climbing and swimming with an unchanged save hash. It raised a memory
warning at 4,528,250,880 private bytes. This is a functional check only.
The [Godot compilation receipt](../../reports/project_script_compilation/8dbc85971d52b7e742a85b8e54abc5aa89c7715319b1b3a2b9aa97bfb4d5fedd/summary.archive.json)
records 1,968 of 1,968 scripts compiled with unchanged inputs.

### Previous body and hand revisions

The [early T-pose](images/survivor-before-t.jpg) had an abrupt collar,
shoulder caps and overlapping wrists. The [first hands](images/survivor-before.jpg)
used separate capped fingers. The [rebuilt T-pose](images/survivor-t-pose.jpg)
has a shaped collar, a neck extending into the chest, and sleeves that
bend from the shoulder to the elbow. The forearm, palm, thumb and digits
share a single closed surface on each side. The [first detail check](images/survivor-uv-before.jpg)
caught grey patches at the index finger and in the webs. The [corrected
detail](images/survivor-hand.jpg) uses adjusted texture coordinates.

| Godot capture | Inspect |
|---|---|
| [Front and side close-ups](images/survivor-torso-front.jpg) | T-pose and idle pose at 0°, 45° and 90°. The side view is elevated 16°. |
| [Back and overhead close-ups](images/survivor-torso-rear.jpg) | Rear sleeve junctions, the base of the neck and collar from above |
| [Raised hands](images/survivor-first.jpg) | First-person fingers and both standing references |
| [Downward view](images/survivor-down.jpg) | Hands, chest and feet together |
| [Third person](images/survivor-third.jpg) | Back of the collar and both sleeves |
| [Item rack](images/survivor-tool.jpg) | Right-hand grip and open left hand |
| [Island 1703](images/survivor-world.jpg) | Existing pickaxe and world HUD |

The [model and shader sources](../../authoring/lab_survivor/README.md)
record generation and rights. The [rig](../../addons/addon_character_calibration/mannequin.gd)
keeps 16 pose markers, including the two elbows. The [presentation
step](../../addons/addon_character_calibration/presentation.gd) sends wrist
and shoulder rotations after interpolation. The first connected-hand pose had 10,338
vertices and 20,544 triangles, up from 7,480 and 14,772. H01 is unchanged.
The arm skin bends on the GPU. Clothing and head remain separate pieces.
Check cloth overlap at extreme angles, stretching at the collar and
forearms, and finger clearance against individual handles. The generic
closed grip does not animate fingers independently or implement attacks.

The earlier studio views showed raised shoulder caps and pinching at the
armpits when the arms come down. The profile shows a dark edge under
the jaw and the rear view shows a sharp horizontal line across the nape.
The [revision above](#shoulders-nape-and-ears) addresses these findings.
The studio controls only change
framing and pose for inspection.

### Survivor checks and cost

Run IDs below expand to `reports/checks/20261221T<ID>Z/run.json`.
Use the [rebuild and review commands](../../authoring/lab_survivor/README.md).
The [calibration check](../../tests/character_calibration.gd) verifies the
shader transforms meet the elbow within 1 mm in the tested poses. It
also verifies switching preserves the camera, wrist, body and held mesh.
The [world check](../../tests/player_view_compare.gd) used
`--compare-slot=Island_1703_720fdf74 --view-review --player-options --abilities --player-view=lab --survivor`.
The 201024386296 run switched Lab → Original → Lab with the same inventory,
pose and save hash. It exercised an in-memory ladder and water region.
Peak private memory was 4,540,735,488 bytes, triggering a budget warning.
This is a functional world check. The initial pose hashes differ between
world runs, so they cannot establish performance equivalence.

The matched yard paths use 60 repetitions of 78 ticks and 60 measured
render frames following 12 warmup frames per station. The endpoints
stayed (9, 3.004, −3.600) and (16.5, 1.004, −7.950) respectively.
Each cell gives the two runs in order. CPU and GPU values are totals.

| Model, station | Path CPU ms | Viewport CPU ms | GPU ms | Draws / primitives per run |
|---|---:|---:|---:|---:|
| H01 before, 3 | 609.375 / 531.250 | 17.135 / 15.839 | 114.05 / 125.39 | 7080 / 19812000 |
| H01 before, 7 | 515.625 / 500.000 | 14.600 / 16.170 | 144.52 / 133.14 | 6000 / 15715680 |
| Rigid survivor, 3 | 562.500 / 531.250 | 33.459 / 17.913 | 168.235 / 164.224 | 7320 / 20522640 |
| Rigid survivor, 7 | 500.000 / 515.625 | 16.769 / 17.184 | 149.984 / 149.064 | 6000 / 16289040 |
| Rebuilt, 3 | 546.875 / 546.875 | 21.005 / 17.359 | 162.187 / 171.969 | 7200 / 21472080 |
| Rebuilt, 7 | 578.125 / 578.125 | 15.681 / 16.380 | 154.510 / 167.619 | 6120 / 17375760 |

| Runs | Peak private bytes | Peak dedicated GPU bytes |
|---|---:|---:|
| H01 194126221528 / 194145915902 | 1281961984 / 1285623808 | 594874368 |
| Rigid 195936308654 / 200001801839 | 1353052160 / 1355223040 | 595009536 |
| Rebuilt 200917197745 / 200933841124 | 1366544384 / 1369378816 | 595009536 |

The two rebuilt runs measured 146.410 / 130.489 ms for the first model
switch and return, including loading and the second reference. They retained
38 objects and 453842 / 453778 static bytes. The next 400 direct model
changes took 8.177 / 8.332 ms total with zero net objects or bytes.
Both path loops also recorded zero net change. These counters do not
measure transient allocations. Station 7 used more CPU and submitted
more primitives. The work remains uncommitted pending matched cost,
allocation and interactive checks. The abilities run 200952176572
passed the rack, climbing, ledge exit, diving, swimming and model swaps.
See the [capture manifest](images/manifest.json) for source paths and hashes.

The H01 control 201205033116 and the survivor's stair and clearance check
201223924696 passed. The latter recorded zero airborne ticks on the
cottage return with smoothing both on and off. Selection 201120622553
and all 109 belt and input checks in 201136055917 passed. The [compile
receipt](../../reports/project_script_compilation/68bff4e2dcd8ca94fba403504a41678d54de43bfaf2d1233616285088c8e5138/summary.archive.json)
covers 1,968 of 1,968 scripts with unchanged inputs. All of these Godot
checks ran on a private desktop. No exported build was tested.

## What went wrong

The host sent events to the yard's character before the belt. The
character consumed the wheel and F, E, V, I, J and both brackets. It
also supplied replacement HUD lines, obscured normal world notices and
prevented ordinary interaction through a broad check for held equipment.
The standalone stair solver depended on `calibration_tread` metadata.
World blocks and ordinary boxes have no such marker.

## What changed

* The [host](../../addons/player_runtime/player_view.gd) sends look
  deltas. The [controller](../../demo/controller.gd) owns movement keys
  and requests a jump on a press. The [menu](../../addons/player_runtime/session_menu.gd)
  builds controls from preferences provided by the mounted scene.
  World keys never call yard commands. The belt, HUD, interaction
  prompts, headlamp, map, menus, vehicle and action menus keep their
  existing handlers. The standalone yard retains its shortcuts.
* [World interaction](../../demo/world_interaction.gd) checks whether
  on-foot actions are available independently of held equipment. H01
  carries the selected mesh. A click explains how to restore Original. An
  inactive weapon cannot fire. The normal belt hints still describe
  the selected item, even where H01 cannot currently use it.
* The [lab motor](../../addons/addon_character_calibration/motor.gd)
  accepts a physical static tread via the existing capsule sweep and
  a bounded surface check. It checks an ascending edge at the leading
  rim and a descending edge just beyond the swept contact. It checks
  overhead and forward clearance, the 30 cm step limit and current
  support before moving. A paused edge is rechecked. World geometry,
  the native player motor and the yard's marked stairs are unchanged.

## Images

These are reviewed Godot 4.7.2 source captures on Island 1703 near
the house and in the standalone yard. Checks used a private Windows
desktop with Vulkan Forward+ on modified `704fdda4`.
They document UI ownership. The angles and frozen frame timings differ.
The stair check uses physical coordinates and contact results.

![Old HUD with lab shortcuts](images/before.jpg)

Before the correction, 61° locked. The lab replaced the belt hints.

![Restored belt and interaction controls](images/after.jpg)

Earlier input correction, 75° test default. This view predates item holding.

![TerraForest Player settings for H01](images/options.jpg)

After the correction, 75° test default. Player shows the lab controls.

![Cottage step test in the standalone yard](images/stairs.jpg)

Station 7 at rest. The orange step should stop H01. The middle four
steps lead to a one-metre landing. Crouch under the right lintel.

![Planned deprecations with H01 selected](images/addons.jpg)

Island 1703. Use Original restores the human. Pistol trial settings
opens the existing effects controls. The zombie row is informational.
See the [source records and SHA-256 values](images/manifest.json).

## H01 reference and item holding

[Front T-pose, 2048 × 2048](images/h01-t-pose.jpg) · Godot capture
`192124953494`. H01 has the original 2,485 vertices, 4,538 triangles
and vertex colours. An orthographic camera looks slightly down from the
front. Shoulder to elbow is 30 cm, elbow to wrist is 26 cm on each side.
The photo uses a separate studio viewport. No player preference changes.

![H01 carrying the TerraForest pickaxe in the lab](images/rack.jpg)

**0** opens the rack. **Y** cycles the six tool meshes and water bucket
from the TerraForest item catalog, then clears the hand. The first
prototype used substitute models. That generator was removed. The test
now checks mesh identity in the hand, on the rack and in the catalog.
The world uses the belt and existing packed fallback for items without
dedicated pickup meshes. Detailed poses and equipment use remain open.

[Ladder](images/ladder.jpg) · **8** faces the TerraForest ladder with
metre markers and a 3 m deck. [Swim lane](images/pool.jpg) · **9**
enters a 2.30 m pool with sloped banks. In `191755232716` H01 hung at
1.371 m, descended, jumped off, climbed onto the deck and exited the pool
at 2.400 m. The selected pickaxe returned on land.

## Reproduce

Use the [protected launcher](../../tools/run_godot_check.py) from TerraForest.
For the optional image check select an existing slot for read-only inspection.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --headless --timeout 150 --require "CALIBRATION failures=0" -- --world-steps
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 150 --require "CALIBRATION failures=0" -- --yard-review
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 150 --require "CALIBRATION failures=0" -- --yard-review --abilities
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 150 --require "CALIBRATION failures=0" -- --yard-review --t-pose
py -3 -B tools/run_godot_check.py player_view_compare --isolated-render --timeout 150 --require "VIEW_COMPARE failures=0" -- --compare-slot=Island_1703_720fdf74 --view-review --abilities --player-view=lab
py -3 -B tools/run_godot_check.py player_view_compare --isolated-render --timeout 150 --require "VIEW_COMPARE failures=0" -- --compare-slot=Island_1703_720fdf74 --view-review --measure-addons
py -3 -B tools/run_godot_check.py toolbelt_cycle --isolated-render --timeout 150 --require "failures=0" -- --isolated-render
py -3 -B tools/run_godot_check.py player_view_compare --isolated-render --timeout 150 --require "VIEW_COMPARE failures=0" -- --compare-slot=Island_1703_720fdf74 --view-review --player-options --player-view=lab
```

Check IDs below refer to `reports/checks/20261221T<time>Z/run.json`.
Older logs are available through the adjacent retention manifest.

### Item, ladder and swimming checks

The wheel test `191844279184` passed 105 checks including the actual
pickaxe and hatchet mesh identities. Universal drops `192151124789`,
physical drops `192202756743` and G input `192217750777` passed 1,280,
197 and 33 checks. Stair replay `192245554652` retained ground contact.
An initial attempt to add a temporary ladder to the restored collection
failed in `190842866996`. The current test checks the existing collection
binding and supplies a separate in-memory native batch with the same
asset and proxy. It uses a temporary native water region on the same
world capsule. This leaves player-built structures and saves intact.
A misplaced bucket assertion prevented `192332130638` from parsing.
Moving it into the live equipment test fixed that failure. In
`192403651338` the [world pickaxe](images/world-pickaxe.jpg), wood,
filled bucket, packed fallback, empty slot, ladder removal, buoyancy,
switching back and forth and save hash checks passed. The belt still
shows the selected item's normal action hint while H01 only carries it.

The same Island 1703 snapshot and 48,000 pose samples with 400 shot
requests produced the following totals. Each viewport ran 120 frames.
Both baselines predate holding. The changed runs show the pickaxe.

| Receipt | Thread ms | Viewport CPU / GPU ms | Draws / primitives | Peak private / dedicated GPU bytes |
|---|---:|---:|---:|---:|
| 185937611430 | 1671.9 | 514.9 / 819.4 | 401608 / 457540112 | 4102344704 / 1491075072 |
| 190120494692 | 1671.9 | 431.5 / 810.2 | 398875 / 456246314 | 4248485888 / 1491337216 |
| 191557669595 | 1906.3 | 463.9 / 835.2 | 400235 / 456359834 | 4245184512 / 1491341312 |
| 192403651338 | 1875.0 | 590.1 / 872.5 | 399146 / 456338448 | 4252995584 / 1491337216 |

Pose hashes varied even between baseline runs. Thread times rose with
the pickaxe in view. Repeat with frozen starting poses and separate the
cost of updating the grip from the cost of showing the extra geometry.
Keep Original as default and the comparison uncommitted.

The table gives totals from the isolated yard. Each path runs 60 repeats
of 78 ticks. The last three rows measure new work. Viewport totals are
60 frames, with counts across those frames. No measured loop retained
objects or bytes. Transient allocations were not counted.

| Station and receipt | Thread ms | Viewport CPU / GPU ms | Draws / primitives | Peak private / dedicated GPU bytes |
|---|---:|---:|---:|---:|
| Stairs before, 190202095688 | 515.6 | 16.3 / 112.4 | 7080 / 19811280 | 1280479232 / 594874368 |
| Stairs before, 190217544138 | 484.4 | 17.9 / 119.3 | 7080 / 19811280 | 1280024576 / 594874368 |
| Stairs after, 191825320558 | 515.6 | 34.6 / 122.8 | 7080 / 19812000 | 1284206592 / 594874368 |
| Cottage before, 190202095688 | 515.6 | 30.0 / 125.6 | 6000 / 15714960 | 1280479232 / 594874368 |
| Cottage before, 190217544138 | 500.0 | 15.9 / 127.4 | 6000 / 15714960 | 1280024576 / 594874368 |
| Cottage after, 191825320558 | 531.3 | 16.5 / 145.2 | 6000 / 15715680 | 1284206592 / 594874368 |
| Ladder, 191755232716 | 421.9 | 32.1 / 135.5 | 4800 / 12937200 | 1338200064 / 594874368 |
| Pool, 191755232716 | 531.3 | 16.9 / 151.0 | 4740 / 13044600 | 1338200064 / 594874368 |
| Rack, 191755232716 | 500.0 | 15.4 / 133.5 | 4440 / 12333240 | 1338200064 / 594874368 |

Both stair endpoints matched. Each frame drew 12 more primitives
and some timings exceeded both baselines. Recheck with matching
clocks, draw work and allocation tracing before promotion.

### Earlier controls and stairs

* [Input replay](../../tests/toolbelt_cycle.gd) failed 12 checks twice
  in `173652432326` and `173803223554`. After the changes `174112020439`
  passed 94 checks and `181315119078` passed the expanded 100. Events
  stayed inside Godot. This covers both wheel directions, both FOV
  lock states, ignored input when unfocused, the normal HUD, interaction
  dispatch, headlamp, jump, mouse look, UI focus, ability gating, Player
  controls and handoff back to Original. The E check uses an isolated
  collection callback. Universal drops `181352988364`, physical drops
  `181406495064` and G input `181421373043` passed 1,280, 197 and 33 checks.
* [Stair replay](../../tests/character_calibration.gd) stalled at the
  first rise in all six configurations and on an unmarked 25 cm box in
  `173511363163` and `173535806588`. An early replay `173749733756`
  ran several simulated rates within a single engine tick, distorting
  120 Hz travel. A real tick per step `173846684404` verified ascent.
  `180741240080` exposed 16–47 unsupported ticks descending and a slip
  after stopping on a rise. `180849435901` and `180940874720` showed that
  probing beneath the capsule centre skipped a tread on narrow stairs.
  `181039596252`, `181142083407` and `181545508625` each passed 12 traversals
  with no loss of support. They cover walking, crouching and sprinting, up and down the
  unchanged brick cottage at 60 and 120 Hz. The extended check includes
  a stop and restart, 32 cm and 1 m obstacles, a low ceiling and both
  continuous and individual stair modes on the yard's first flight.
* The [world comparison](../../tests/player_view_compare.gd)
  `174156980329` verified Lab → Original → Lab in Island 1703, including
  a jump, landing and an unchanged source save. Rendering 120 measured
  viewport frames took 522.578 ms CPU and 2,015.511 ms GPU in total for
  397,077 draws and 456,195,354 primitives. This run covered menu and
  camera switching. Stair simulation is a separate headless check.
* `181452190410` verified Original → Lab → Original with `--compare-fov`.
  The pose hashes for both players at 75° and 61° matched `172823858557`.
  Each pass sampled 48,000 poses. The four passes measured 480 viewport
  frames, 1,821.566 ms CPU, 3,460.572 ms GPU, 1,457,540 draws and
  1,708,885,548 primitives in total. Peak private and dedicated GPU
  bytes were 4,242,788,352 and 1,495,801,856. The first Original pass
  ended with five fewer objects and 2,646,568 extra static bytes.
  The other three passes had zero net change in those counters.
* The [protected project compilation](../../reports/project_script_compilation/17373ddfae901d47b3582318c90dc30fe90ba7d405413c2e74571e8bd8cd7aa4/summary.archive.json)
  compiled all 1,968 scripts with unchanged inputs on a private desktop.

## Motor cost

Each row measures 240 repeats of the same 84-tick path at 60 Hz
(20,160 calls each for level ground and the cottage). Times are thread
CPU / elapsed in ms. The blocked baseline finished near z = 7.35.
H01 now reaches the interior at z = 1.85 and y = 1.004. Level-ground
endpoints match. Both routes recorded zero net object and static byte
changes. These counters omit transient allocations. No GPU is involved
in these motor calls.

| Check | Level CPU / elapsed | Cottage CPU / elapsed | Peak static / private bytes |
|---|---:|---:|---:|
| 173511363163 | 328.125 / 332.987 | 625.000 / 664.741 | 88714115 / 147226624 |
| 173535806588 | 328.125 / 331.897 | 593.750 / 622.513 | 88714115 / 147079168 |
| 181039596252 | 328.125 / 335.270 | 703.125 / 738.479 | 88753895 / 147038208 |
| 181142083407 | 453.125 / 473.318 | 593.750 / 656.092 | 88753651 / 147537920 |
| 181545508625 | 265.625 / 305.395 | 515.625 / 557.235 | 88753651 / 148250624 |
| 183428185369 before edge adjustment | 312.500 / 326.532 | 562.500 / 581.890 | 88834959 / 148557824 |
| 183518053615 before edge adjustment | 375.000 / 414.429 | 562.500 / 613.180 | 88837983 / 147197952 |
| 183842135711 adjusted | 281.250 / 326.407 | 500.000 / 561.255 | 88838559 / 148889600 |
| 184243198820 adjusted | 609.375 / 636.771 | 1078.125 / 1078.427 | 88838559 / 147226624 |

## Station 7 and the Addons menu

Follow the [yard instructions](../../addons/addon_character_calibration/README.md#try-the-cottage-steps).
For a quick headless run, substitute `--yard-steps` for `--world-steps`.
The longer run also checks the actual prefab. The lab uses four ordinary
25 cm boxes and has no building dependency. An initial preview
(`183155686962`) clipped the clearance sign and added four draws per
frame at station 3. The revised course loads once on the first visit.
The first revised test failed to infer a Boolean (`183349405537`).
The updated preview (`183411890601`) shows all three signs.

The first two walking runs (`183428185369`, `183518053615`) stayed
grounded, but finished 22.4 mm off the starting point. Walking speed
fell to 4.798 m/s. Moving the ray to the contact point alone
(`183607266483`) did not help. A diagnostic sweep (`183704447461`)
found the next tread at 0.50 m while the feet were at 0.202828 m.
Adding the full contact margin to this distance exceeded the previous
threshold by 0.172 mm. The capsule then slid at the rounded edge.
Continuing on the same static body now allows the contact margin in
the surface check. The original displacement cap, headroom and forward
clearance tests still apply. The corrected approach also reached the
lintel without the second slowdown. No doorway exception was added.

`183741703630` and `183842135711` finished within 0.6 mm of the start
in both support modes. The slowest tick was 5.488 m/s. The latter run
also passed the new one-percent speed check, 20 mm return limit, jump
counter, meter toggle, restart, low lintel with and without crouch, high
step, the original flights and all twelve real cottage routes.
The repeat `184243198820` produced the same movement results. Both level
and stair CPU time rose sharply in that run. Recheck under comparable
load before promoting this local trial.

The final item runs checked 1,280 universal drops (`184105080700`), 197
physical drops (`184129176605`), 33 G-key cases (`184142775571`) and 100
belt, input and HUD cases (`184211162826`). All passed.
The [archived compilation receipt](../../reports/project_script_compilation/44e067ef0536861ea74592ba416601cd0e113b55c9552efbdaa76cdc0dca2acb/summary.archive.json)
covers 1,968 of 1,968 scripts with unchanged inputs on a private desktop.
The launcher, retention and desktop isolation policy suites passed
31, 35 and 3 checks respectively.

Each yard path includes 60 repeats of 78 ticks, a restart per repeat,
camera updates and readout refreshes. Render times cover 60 stationary
frames after 12 warmup frames per station. The old flight ends at
(9, 3.004, −3.600). The new path ends at (16.5, 1.004, −7.950).
All paths had zero net object and static byte changes. The counters
do not track transient allocation events.

| Run and station | Path CPU / elapsed ms | Render CPU / GPU ms | Draws / primitives | Peak static / private / dedicated GPU bytes |
|---|---:|---:|---:|---:|
| 183043244497 · 3 before | 531.250 / 528.000 | 16.898 / 129.688 | 7320 / 19816440 | 144774529 / 1393602560 / 595009536 |
| 183108293788 · 3 before | 546.875 / 550.849 | 21.417 / 125.739 | 7320 / 19816440 | 142153871 / 1340563456 / 595009536 |
| 183411890601 · 3 before motor adjustment | 500.000 / 510.583 | 17.643 / 116.089 | 7080 / 19811280 | 142206535 / 1285439488 / 594874368 |
| 183925126519 · 3 after | 578.125 / 582.666 | 16.235 / 186.459 | 7080 / 19811280 | 142210111 / 1283706880 / 594874368 |
| 183925126519 · 7 after | 531.250 / 531.249 | 23.640 / 252.449 | 6000 / 15714960 | 142210111 / 1283706880 / 594874368 |

The Addons review repeated 2,000 control synchronizations and measured
60 stationary menu frames after 12 warmup frames. All four runs used
15.625 ms thread CPU, zero net objects and 80 static bytes in the probe.
The final run verified opening pistol settings, returning to Original
through the new button and unchanged inventory, pose and source save.
The camera and terrain work differ between runs. The yard and menu
timings do not establish a performance improvement or rule out a regression.

| Run | Sync elapsed ms | Render CPU / GPU ms | Draws / primitives | Peak static / private / dedicated GPU bytes |
|---|---:|---:|---:|---:|
| 182812659292 before | 11.285 | 230.281 / 420.366 | 210540 / 246012840 | 961025783 / 4253147136 / 1499070464 |
| 182948208754 before | 11.879 | 288.785 / 437.283 | 207540 / 245384400 | 935896531 / 4239962112 / 1495801856 |
| 183235936710 first layout | 11.343 | 296.329 / 449.212 | 209400 / 245984880 | 956303945 / 4252123136 / 1495769088 |
| 183941547182 final | 10.446 | 263.265 / 403.526 | 210420 / 234438720 | 961310675 / 4116676608 / 1491042304 |

## Remaining work

Timing varied and the old path did less travel. Keep this local and
uncommitted with Original the default. Before promotion, compare the
same completed routes at matching clocks, profile allocations, slope
work, real travel and frame intervals. Verify turns and diagonal stair
entries, more building layouts, busy doors, vehicle entry and exit,
and exported installations. Review actual shoreline transitions and
player-built ladders. Flight, equipment use and multiplayer prediction
still require Original. Revisit item capability prompts
with that integration. User review of feel and the particular staircase
remains open. See [the player guide](../../docs/PLAYER_VIEWS.md).
