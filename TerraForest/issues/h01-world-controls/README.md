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
