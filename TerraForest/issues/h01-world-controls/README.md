# H01 controls, movement and reference poses

## Shovel load in gameplay

**2 January 2027 · Gameplay replay passed.** Equip the shovel as Survivor, aim at
bare terrain within reach and dig. Watch the bowl as it rises, then turn
during release. A swing into the air or a melee hit should carry no soil.
Repeat with a held button, switch away mid-lift and watch a co-op partner dig.

| Before, tick 78 | Loaded lift, tick 78 | Spill, tick 106 |
|---|---|---|
| ![Empty shovel](images/shovel-before.webp) | ![Soil on the blade](images/shovel-lift.webp) | ![Soil leaving the blade](images/shovel-spill.webp) |

The [capture record](images/manifest.json) identifies the original frames.
The [gameplay replay](../../reports/checks/20270102T125537729818Z/run.json)
passed 74 checks. Both timed repeats carried soil for 49 ticks and scattered
it for 31. One dig still resolved once, spent one unit of durability and
published one terrain revision.

The [practice bed](../../addons/addon_character_calibration/anatomy/soil_bed.gd)
attached the clumps only in the shovel study. The
[gameplay presenter](../../addons/addon_character_calibration/anatomy/world_actions.gd)
selected the loaded motion without drawing its contents. Both paths now
use the [same bowl geometry](../../addons/addon_character_calibration/anatomy/spade.gd).
The world keeps its regular impact burst and sounds. One batch of 19
[textured soil fragments](../../addons/impact_effects/grounded_style.gd)
follows the bowl until the wrist roll. Each fragment keeps its pose at
release and then tumbles under gravity. The effect has no collision,
inventory or saved state.

Both original replays (`20270102T114914196488Z` and
`20270102T115034119631Z`) mined the same terrain and showed an empty
blade on all 120 ticks. The first replay also compared the equipped
pickaxe grip to a relaxed palm. The check now reads the stored relaxed
left hand for the mirror comparison. The first protected experience run
timed out waiting for the runtime slot (`20270102T113103069096Z`).

The first working pass reused the yard's low-detail spheres. The lift
worked, but individual clods looked square at arm's length. The textured
version uses the soil mesh already used at terrain impact. Headless
Godot did not return per-instance positions in `20270102T120819030061Z`.
The camera turn and fixed release point are checked headlessly, while
the rendered replay checks travel of an individual clod and captures
the complete motion.

An intermediate change reused the name of the lift transform for the
clod array and failed to load in `20270102T121738749167Z` and
`20270102T121827436230Z`. The two fields now have distinct names.
The [view check](../../reports/checks/20270102T125834348176Z/run.json)
covers a miss, melee, redirected thrust, turn, repeat, cancellation and
camera change. The [shared check](../../reports/checks/20270102T125736975505Z/run.json)
passed 142 assertions, including a host dig, observer spill, delayed
old cue and denied and duplicate private deliveries over the packet
codec. The [remote display](../../reports/checks/20270102T125800305555Z/run.json)
also passed with both character choices.

The runs below use 120 steps at 60 Hz and the same live target. Times
are totals in milliseconds, except the 95th percentile frame interval.
The table excludes image and movie capture. The other original run
included frame capture and took 31.16 ms in the tick loop.

| Run | Tick loop | Render CPU | GPU | Frame p95 | Draws | Primitives | Object change | Retained bytes | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| [Empty](../../reports/checks/20270102T115034119631Z/console.log) | 30.47 | 100.61 | 444.16 | 19.68 | 46,682 | 208,022,222 | 600 | 21,043,114 | 695,318,324 |
| [Loaded A](../../reports/checks/20270102T125634415763Z/console.log) | 36.60 | 104.86 | 342.52 | 19.35 | 46,762 | 208,023,822 | 606 | 20,926,820 | 695,355,100 |
| [Loaded B](../../reports/checks/20270102T125704465493Z/console.log) | 36.65 | 115.04 | 438.72 | 19.73 | 47,119 | 208,258,994 | 592 | 20,839,000 | 695,829,248 |

The tick loop added about 51 microseconds per step on this machine.
Only one of the two instances sharing the batch draws at once. The
first repeat added exactly 80 draws across 80 visible ticks. Terrain
streaming varied between runs. Render and memory counters cover the whole
view, including that streaming. The memory figures are snapshots after
equipping the tool. They do not measure every allocation.

Run the protected [live replay](../../tests/world_player_actions.gd) from TerraForest.
Omit `--world-frames` for timing.

```powershell
py -3 -B tools/run_godot_check.py world_player_actions --isolated-render --timeout 235 --require "failures=0" -- --world-hands --addon-defaults --shovel-only --world-frames
py -3 -B tools/check_experience.py --run --id player.survivor_actions --id multiplayer.shovel
```

Independent peer, impaired network, two-computer and player visual review
remain open. Check each blade through the lift, spill, cancellation and
rejoin. Explicit Original retains its authored R11 motion.

## First-person Survivor in gameplay

**31 December 2026 · Gameplay integration.** Select Survivor,
enter a world in first person, equip a pickaxe and swing. Repeat through
Last World and after switching to Original and back. On the old path
the left hand hung still and contact arrived on tick 50. The yard mounted
its own gestures while the world still selected the generic one-handed
table. Publishing the hand meshes did not change that selection.

The [world presenter](../../addons/addon_character_calibration/anatomy/world_actions.gd)
binds the shared strokes to the equipped model. The game still owns hit
testing, reach, wear, inventory and terrain changes. The [independent
checkpoints](../../docs/PLAYER_VIEWS.md#first-person-action-checks) cover both
hands, action cancellation and one contact through the host equipment API.

Earlier captures and logs that have rotated to cold storage link to their
archive manifests. Use the [recovery guide](../../docs/DEVELOPMENT_RETENTION.md#cleanup-and-recovery)
for local inspection.

The [first](../../reports/checks/20261231T083608633795Z/homestead.archive.json) and
[second](../../reports/checks/20261231T084329035046Z/homestead.archive.json) read-only
Island replays had zero left-wrist travel on the pick, axe and shovel.
The [first comparison](../../reports/checks/20261231T085022823918Z/console.log)
caught the prediction path reading an absent motor, a stale profile
comparison and increased two-hand CPU time. The [first live replay](../../reports/checks/20261231T085224666050Z/console.log)
also checked for an authoring-only material override on the packaged rig.

[Initial rendered comparison](../../reports/checks/20261231T085022823918Z/player.jpg)
shows punch, pick, axe, shovel, hammer, assembly and torch from top to
bottom. Columns show the first frame, windup, contact and follow-through.
Captured in the game by [player_view_compare](../../tests/player_view_compare.gd)
on an isolated desktop. This is engineering evidence for the integration.
The previous visual decisions for the individual takes remain below.

[Archived debug gameplay frames](../../reports/checks/20261231T092120199914Z/homestead.archive.json)
use the same row and column order. The [saved-world replay](../../reports/checks/20261231T092120199914Z/homestead.archive.json)
loaded Island_1703_720fdf74 read-only, used the default presenter, switched
to Original and back and verified that the pose, inventory and save stayed
intact. The rendered hand paths and grips are visible in this capture.
Warmup and image readback can affect GPU timing and process peak in the
capture run. Use the separate timing passes below for comparisons.

With all test-only enablement removed, the registered [Last World
replay](../../reports/checks/20261231T092542947829Z/homestead.archive.json) passed for
fresh and saved selection. The [live target rerun](../../reports/checks/20261231T092117008906Z/console.log)
again passed 192 checks, including raised and lowered hands, held inputs,
wear and terrain edits. Both Windows player runtime targets were rebuilt.
The earlier captures above use the debug template.

### Windows release and Last World

The [export check](../../tools/check_survivor_export.py) used the Windows
Desktop preset, the matching Godot 4.7.2 release executable and the staged
native libraries. The [build receipt](../../reports/checks/20261231T104246245092Z/export.json)
identifies the 666,975,908-byte pack shared by all three processes. The
qualification entry loads the two test drivers from the pack. No driver
enables Survivor or its motions. The installed distribution was untouched.
The temporary package and input mount were released after the checks.

The [selection replay](../../reports/checks/20261231T104549506020Z/console.log)
passed on fresh and saved choices. Compare the [gameplay capture](../../reports/checks/20261231T104625101196Z/player.jpg)
with the [Last World capture](../../reports/checks/20261231T104736600515Z/player.jpg).
Rows show punch, pick, axe, shovel, hammer, assembly and torch. Columns show
the first frame, windup, contact and follow-through. The [direct load](../../reports/checks/20261231T104625101196Z/console.log)
and [Last World](../../reports/checks/20261231T104736600515Z/console.log)
both reached the playable Island snapshot. Last World used the browser and
WorldSession with a private catalog pointing to the existing read-only
save. Both runs recorded contacts at ticks 14, 38, 40, 36, 28, 6 and 26.
The pick, axe and shovel moved the support wrist 224, 253 and 166 mm
respectively. Both restored Survivor after a live switch to Original and
verified inventory, pose and save integrity within each run.

Earlier exports stopped on [rewritten metadata](../../reports/checks/20261231T095443172877Z/export.json)
and [added import defaults](../../reports/checks/20261231T101103010102Z/export.json).
The executable rejected [a path override](../../reports/checks/20261231T103401115612Z/console.log)
and [a newer pack format](../../reports/checks/20261231T103820353310Z/console.log).
The launcher uses the project editor, compares the original sidecars and
lets the executable discover its adjacent pack. Keep the editor and release
template versions matched on upgrades.

### Verifying a partial commit

The first staged run correctly rejected an unrelated Structures debug
library from the working directory. With `--run --staged --isolated-index`,
the [checker](../../tools/check_experience.py) mounts the Git index's
runtime scripts, resources, tests and native libraries for the protected
runner. Existing assets use file links. Differing files come from the
index. The test stops on a changed index or mounted input. A
[concurrent reservation](../../reports/checks/20261231T094730095980Z/run.json)
hit the shared storage ceiling. The mount now waits for the runtime
lease before reserving space. The storage limits are unchanged.

After the multiplayer camera changes in 14dbd4f6, the [default session](../../reports/checks/20261231T102049931600Z/console.log)
and [Original session](../../reports/checks/20261231T102421337911Z/console.log)
each passed 257 assertions with the pinned fixture unchanged. The staged
[selection](../../reports/checks/20261231T102353198981Z/console.log),
[flight](../../reports/checks/20261231T102231430036Z/console.log) and
[belt](../../reports/checks/20261231T102542656785Z/console.log) checks
also passed. These checks cover all changed gameplay paths required by
the commit gate. The wider combat, movement and create/save/quit reviews
remain separate release requirements in the
[experience registry](../../docs/experience_registry.json).

### Reproduction and measurements

Run these from TerraForest. The comparison uses a read-only local
snapshot. The world-hands check runs in a disposable session. Neither
writes an existing world or changes player preferences.

```powershell
py -3 -B tools/check_experience.py --run --id player.survivor_actions
py -3 -B tools/check_experience.py --run --staged --isolated-index
py -3 -B tools/check_survivor_export.py Island_1703_720fdf74
py -3 -B tools/run_godot_check.py player_view_compare --isolated-render --timeout 290 --require "VIEW_COMPARE failures=0" -- --compare-slot=Island_1703_720fdf74 --player-world --lab-exclusive-runtime --motion-cost --view-review
py -3 -B tools/run_godot_check.py player_view_compare --isolated-render --timeout 290 --require "VIEW_COMPARE failures=0" -- --compare-slot=Island_1703_720fdf74 --player-world --lab-exclusive-runtime --motion-cost --paired-draws
py -3 -B tools/run_godot_check.py world_player_actions --isolated-render --timeout 285 --require "failures=0" -- --world-hands --addon-defaults
py -3 -B tools/run_godot_check.py world_player_actions --isolated-render --timeout 285 --require "failures=0" -- --world-hands --addon-defaults --clearance-only
```

The [live replay](../../reports/checks/20261231T085833518561Z/console.log)
passed 192 checks. The held axe recorded three hits and three wear events
over 360 ticks. The shovel recorded two hits, two wear events and two
edits in 360 ticks. The [first clearance run](../../reports/checks/20261231T091137094147Z/console.log)
matched 2,605 camera-relative frames, but both visibility checks still
sampled the previous tool's follow-through. Measure at the actual contact.

The [script-only replay](../../reports/checks/20261231T090641447067Z/homestead.archive.json)
showed 56.8, 56.3 and 55.5 microseconds per tick for the pick, axe and
shovel against 47.6, 45.3 and 46.1. The [first native fit](../../reports/checks/20261231T091112832912Z/homestead.archive.json)
reduced these to 51.8, 54.9 and 52.2 against 48.1, 49.9 and 51.4.
The [linkage check](../../reports/checks/20261231T091535256638Z/homestead.archive.json)
compares the new two-arm solver with the general yard solver at pickup,
lift, contact and recovery. Each solver uses the same authored trajectory.
The [world and prediction replay](../../reports/checks/20261231T085721760866Z/homestead.archive.json)
passed after guarding the missing motor. The [earlier test compile failure](../../reports/checks/20261231T085625273617Z/console.log)
was corrected before the [equipment replay](../../reports/checks/20261231T090835173049Z/homestead.archive.json).

The [balanced rendered comparison](../../reports/checks/20261231T091527210132Z/homestead.archive.json)
alternated old → new → new → old on a frozen copy of the loaded scene.
Each pass timed 126 displayed frames per action. Mean full-viewport GPU
time was 6.61 and 6.69 ms for the old path, 6.48 and 6.60 ms for the new
path. The difference between the two controls was 0.08 ms. Each new
882-frame pass submitted 3,121,769 draws, up 23 from 3,121,746. Godot
static peak rose from 994,789,557 to 995,950,216 bytes when the additional
tool geometry was first fitted. Repeating the pass did not increase it.

The [eight alternating CPU pairs](../../reports/checks/20261231T091851310732Z/homestead.archive.json)
used the same 126 simulation and presentation steps per action, with six
timed repeats per condition and pair after warmup. Median thread cycles
per tick across the seven-action sequence fell from 149,300 to 126,500.
Per-action medians in thousands of cycles follow the supplied order.

| Action | Previous | Shared |
|---|---:|---:|
| Punch | 80.3 | 69.3 |
| Pick | 161.9 | 145.7 |
| Axe | 159.4 | 145.5 |
| Shovel | 159.3 | 158.0 |
| Hammer | 146.3 | 120.7 |
| Assembly | 135.5 | 102.2 |
| Torch | 147.4 | 123.7 |

Shovel time was effectively level at 63.9 and 64.0 microseconds. The
median absolute deviation was 5.0 and 4.2 microseconds respectively.
An overlapping job was present at launch. These measurements do not
resolve smaller differences on this machine. Both CPU paths peaked at
1,587,747,851 bytes. The counter reports live objects and retained bytes,
so transient allocation counts remain unknown. Repeat against current
hardware and content after changes to the pose curves or arm solver.

The [clearance replay](../../reports/checks/20261231T091530216317Z/console.log)
passed 195 checks including two live and 34 dry swings. At the axe
contact the block concealed the unprotected blade. Normal clipping
protection restored 592 changed blade-region pixels and detailed
shadows restored 794. The test kept the same threshold for both modes.

The [final GPU replay](../../reports/checks/20261231T093235849521Z/console.log)
interleaved both paths over 42 matched windows of 21 displayed frames
each, twice per path. Mean GPU frame time was 6.588 ms before and 6.629 ms
after. The mean paired difference of 0.041 ms was smaller than the median
absolute difference between controls (0.078 ms). The approximate 95%
interval for the mean difference was −0.010 to +0.092 ms. This test
cannot resolve a GPU change that small. Draw counts totaled 6,328,164
and 6,328,182. Both paths peaked at 1,013,220,899 Godot static bytes.

The [registered replay](../../reports/checks/20261231T093243406838Z/console.log)
passed after adding the timing mode. The same workspace also passed the
[session](../../reports/checks/20261231T092546871245Z/console.log),
[flight](../../reports/checks/20261231T092720402318Z/homestead.archive.json),
[multiplayer](../../reports/checks/20261231T093054045930Z/console.log)
and [toolbelt](../../reports/checks/20261231T093257785716Z/console.log)
checks.

## Previous checkpoints

The [31 December checkpoint](../../docs/WORLD_FOUNDATION_STATUS.md#development-checkpoint-31-december-2026)
preserves these studies and their earlier review decisions. The current
Survivor source is in Git LFS. A fresh [asset audit](../../reports/survivor_player/20261230T235811731847Z/console.log)
passed 757 checks, including 136,500 vertex samples. The
[firearm replay](../../reports/survivor_player/20261230T235848745971Z/console.log)
passed 6,584 checks. [Selection](../../reports/survivor_player/20261230T235821757814Z/console.log),
[replica](../../reports/survivor_player/20261230T235837353074Z/console.log),
[yard](../../reports/survivor_player/20261230T235856481137Z/console.log)
and [temporary world](../../reports/survivor_player/20261230T235906016073Z/console.log)
checks passed on private desktops. The [wrist audit](../../authoring/survivor_controls/wrist_audit.gd)
is unfinished. Rifle seating, wrist bends and fingertip contact still
need review in motion.

The item checks passed for [universal drops](../../reports/checks/20261231T000919059735Z/console.log),
[physical drops](../../reports/checks/20261231T000932863625Z/console.log)
and [trading](../../reports/checks/20261231T000949184666Z/console.log).
The [headless G input attempt](../../reports/checks/20261231T001004133982Z/console.log)
reported mouse mode 0, so gameplay correctly refused the drop. The
[isolated render](../../reports/checks/20261231T001126181277Z/console.log)
exercised captured gameplay input and passed all 33 checks. Its unrelated
world-image export warning remains visible in the log.

## Playable survivor publication

**Published implementation, 2026-12-31.** The active [source](../../authoring/lab_survivor/survivor.glb)
starts with SHA-256 `aa1b9940`. The [playable package](../../addons/addon_character_calibration/anatomy/presentation.res)
starts with `eaa97270`. [Publish and validate](../../authoring/survivor_controls/README.md#publish-the-playable-survivor)
using the shared body and hand exporters. Earlier shape studies remain
below. No weapon-specific poses were approved by these checks.

The original compiled body still needed a joint shader replacement and
a trouser material override. A construction digest alone missed both.
The [failed input check](../../reports/survivor_player/20261230T221352238941Z/console.log)
and [rejected nested shader](../../reports/survivor_player/20261230T221631345785Z/console.log)
are retained. The corrected export embeds both body shaders and the
grip shader, with one shared skin. The [reload check](../../reports/survivor_player/20261230T221926867966Z/console.log)
covered 136,500 vertex samples, all gesture endpoints and inventory
aliases. The legacy Pinch changed after Cradle. Published slots are
independent.

* [Fitted hands at five angles](../../reports/survivor_player/20261230T221729567776Z/sheet.jpg)
  shows the construction controls on the left of each pair and the GLB
  shapes on the right. Godot rendered the same textures and lights twice.
* [Local front and remote back](../../reports/survivor_player/20261230T223248465377Z/actors.jpg)
  shows the same body, clothes and hands on two independent players.
  The [first Trail portrait](../../reports/survivor_player/20261230T223142251269Z/trail.jpg)
  showed the trouser legs through the boot fronts. The boot attachment
  now follows the cuff and ankle in the [Trail](../../reports/survivor_player/20261230T223248465377Z/trail.jpg)
  and [Woven](../../reports/survivor_player/20261230T223248465377Z/portrait.jpg)
  portraits. The [calibration yard](../../reports/survivor_player/20261230T224138921122Z/console.log)
  also passed.
* [Selection](../../reports/survivor_player/20261230T223719046668Z/console.log)
  resolved the default to Survivor with Original available. The
  [replica replay](../../reports/survivor_player/20261230T224104236891Z/console.log)
  checked independent poses with shared geometry and the legacy clips.
* [World replay](../../reports/survivor_player/20261230T223156683287Z/console.log)
  exercised Survivor, Original, Survivor, native prediction with passive
  presentation and local control again. The 48,000 pose samples had no
  net object or memory growth. The save digest stayed unchanged.

For the same 96 measured frames with local movement, a replicated actor
and a paused inventory portrait, the [first](../../reports/survivor_player/20261230T215738991266Z/console.log)
and [second](../../reports/survivor_player/20261230T215755138769Z/console.log)
baseline paired the lab player with the previous R11 display. The
[combined bake](../../reports/survivor_player/20261230T221913413036Z/console.log)
and [repeat](../../reports/survivor_player/20261230T222847225698Z/console.log)
used the shared survivor. Creation times below exclude resource loading.
The combined package took 398–407 ms to open on these two runs.

| Measure | Earlier pair | Full survivor pair |
|---|---:|---:|
| Actor and portrait setup | 599–786 ms | 237–251 ms |
| Net objects | 267 | 253 |
| Net setup bytes | 18,241,188 | 7,040,227 |
| Peak engine memory | 286,856,509 B | 284,613,322–285,145,291 B |
| Main calls, 96 samples | 12.19–12.61 ms | 12.19–12.35 ms |
| Draw calls per frame | 29 | 14 |
| Primitives per frame | 54,475 | 92,092 |
| GPU time per frame | 0.59–2.41 ms | 1.06–2.94 ms |

The [final clothing repeat](../../reports/survivor_player/20261230T223248465377Z/console.log)
kept 14 draws and 92,092 primitives. Package loading took 385 ms,
actor setup 169 ms and GPU work averaged 1.04 ms per frame.

The user accepted the higher geometry cost and mixed GPU timing for
the full default. This is a fixed scene test. Crowded multiplayer
rendering, arbitrary clothing combinations in motion and item-specific
contact quality need independent review.

## Multiplayer firearms

**Migration, 2026-12-31.** Selecting a firearm used to replace
the remote body and hide the predicted Survivor. The
[former equip](../../reports/survivor_player/20261230T225515481509Z/actors.jpg)
and [former reload](../../reports/survivor_player/20261230T225515481509Z/reload.jpg)
show R11. [The shared presenter](../../addons/addon_character_calibration/anatomy/firearm.gd)
now applies one pair of fitted hand slots and the existing limb solver
to first-person and remote targets. Original requires a saved or explicit
selection. The existing world retains its compatibility node for the
legacy provider and persistent signal connections.

The [equipment export](../../reports/survivor_player/20261230T230256049480Z/console.log)
validated 40 action clips and the two separate carbine parts. Rebuild
with [the same sampler](../../authoring/survivor_controls/README.md#multiplayer-weapon-motion).
A [replica replay](../../reports/survivor_player/20261230T230816709924Z/console.log)
covers the explicit legacy branch as well. A type inference error stopped
[the first updated world test](../../reports/survivor_player/20261230T230809489828Z/console.log).
[The corrected test](../../reports/survivor_player/20261230T230931585159Z/console.log)
exercised all three weapons in the network driver, cancelled reloads,
returned to the pickaxe and preserved the save, capsule and camera.

The [first render](../../reports/survivor_player/20261230T230756846579Z/actors.jpg)
showed limited finger coverage on the rifle handguard. After correcting
the support angle, [the first eye check](../../reports/survivor_player/20261230T230929379130Z/first.jpg)
still selected third-person tracks. Matching the session's initial camera
exposed [both stocks in the sightline](../../reports/survivor_player/20261230T231050867520Z/first.jpg).
The correction moves all targets together relative to the eye. The
[corrected sightlines](../../reports/survivor_player/20261230T231504177369Z/first.jpg)
show the carbine, Ranger and PX9 in that order. The check covers model
visibility and the sampled sightlines. Individual fingertip contact on
every magazine frame still needs visual review.

| Three replicas, 134 measured frames | Earlier pair of runs | Survivor pair of runs |
|---|---:|---:|
| Setup | 1,101–1,211 ms | 845–926 ms |
| Net setup objects | 694 | 543 |
| Net setup bytes | 20,918,411 | 10,204,084–10,210,856 |
| Peak engine memory | 302.5–302.6 MB | 222.1 MB |
| Script time in sampled calls | 114.5–123.8 ms | 52.9–63.1 ms |
| Render CPU per frame | 0.26–0.32 ms | 0.21–0.24 ms |
| GPU per frame | 1.47–3.25 ms | 1.37–1.65 ms |
| Draw calls per frame | 76.3 | 49.3 |
| Rendered primitives per frame | 61,003 | 150,855 |

[Baseline A](../../reports/survivor_player/20261230T225515481509Z/console.log)
and [B](../../reports/survivor_player/20261230T225733476802Z/console.log)
used the same fixed input as [Survivor A](../../reports/survivor_player/20261230T230929379130Z/console.log)
and [B](../../reports/survivor_player/20261230T231504177369Z/console.log).
All four recorded zero net object growth in the loop. The approved
full Survivor increases geometry. Timing ranges overlap. These are local
render comparisons. A live host and guest with packet delays and repeated
interest changes remain a separate check before claiming live network
coverage.

After the shared aim layer gained rigid targets, the
[final eye and remote capture](../../reports/survivor_player/20261230T231640588294Z/console.log)
passed 32 checks including intermediate aim and clear sightlines.
Script calls took 48.9 ms in total across 134 frames. GPU work averaged
1.23 ms per frame.
[Both remote views](../../reports/survivor_player/20261230T231640588294Z/actors.jpg)
and [the magazine frame](../../reports/survivor_player/20261230T231640588294Z/reload.jpg)
were byte-identical to the prior repeat. [Action checks](../../reports/survivor_player/20261230T231514949664Z/console.log)
passed all 6,584 assertions. [Selection](../../reports/survivor_player/20261230T231541155771Z/console.log)
and [the final world replay](../../reports/survivor_player/20261230T231937202079Z/console.log)
passed on a private desktop.

### Multiplayer PX9 sightline

In the predicted Survivor view, the [earlier PX9](../../reports/survivor_player/20261231T005102793364Z/pistol.jpg)
covered the aiming point. The shot centre is row 540 at 1920 × 1080.
Both [control A](../../reports/survivor_player/20261231T005102793364Z/console.log)
and [control B](../../reports/survivor_player/20261231T005159161026Z/console.log)
put the front post at row 533. The [updated view](../../reports/survivor_player/20261231T005425519028Z/pistol.jpg)
blends a 4.8 mm drop into the existing eye offset. The pistol, magazine and
hands move together. Hip placement, camera FOV and remote targets stay fixed.

[Repeat A](../../reports/survivor_player/20261231T005330273610Z/console.log)
and [repeat B](../../reports/survivor_player/20261231T005346022444Z/console.log)
matched the remote and reload image hashes from both controls.
Across 72 aimed ticks the draw count stayed at 1,584 with 2,622,672
primitives. Script time went from 19.35–19.72 to 18.47–19.71 ms,
render CPU from 11.44–11.93 to 10.92–11.96 ms and GPU from
64.31–116.57 to 91.40–102.27 ms. Each aimed loop ended at zero
net object and memory growth. Peak engine memory was 223.33 MB or less.

Run `py -3 -B authoring/survivor_controls/check.py player-firearms --isolated-render`
in TerraForest. The [39 checks](../../reports/survivor_player/20261231T005425519028Z/console.log)
sample the centre column before resizing. The front post reached row 542
loaded and 540 with the slide locked open. The [cue replay](../../reports/survivor_player/20261231T005440658666Z/console.log)
passed 6,584 checks. The [read-only world replay](../../reports/survivor_player/20261231T005449854741Z/console.log)
checks the network driver locally. A live two-client session remains untested.

## Survivor item handling

**Partial local study, 2026-12-29.** The [fitted GLB](../../authoring/lab_survivor/README.md#starting-a-new-weapon-grip)
is the hand reference. An accurate saved input can still be deformed
badly by an item's own controls. The lab, GLB and weapon scripts remain
unchanged by this investigation. Reproduce in the [independent studio](../../authoring/survivor_controls/README.md#item-handling-study).
Godot 4.7.2 Steam used a private desktop and no saved world. The
[manifest](images/manifest.json) records file hashes and rejected views.

### What follows the hand into a new grip

The [lab comparison](../../reports/survivor_controls/handling/20261229T121501401432Z/identity.jpg)
shows both hands at one scale and five angles. Read each pair across the
back, palm, thumb, little finger and tips. Mesh positions, both UV sets,
colour and indices matched the lab for the empty 05B and the closed
Slide inputs. Both Feed position arrays agreed at full blend. This
comparison precedes the game camera and animated arm shader.

The weapon review starts from those GLB layouts. VORAN uses Relaxed on
the left and Cup on the right. KORVEN starts from Cup on both sides.
[Measured sections](../../reports/survivor_controls/handling/20261229T121501401432Z/profiles.csv)
near the tip of the index and little finger have equal-area diameters
14.54 and 13.08 mm on the open layouts, including the sampled weapon
grips. On the shaft they are 11.67 and 9.40 mm. The ring finger reads
14.65 mm on the open layout and 15.55 mm on the shaft. The weapon poses
preserve their own input sections. The two fitted layouts differ.
A separate finish difference also exists. The closed mesh has 48
negative V nail flags in UV2. Relaxed and Cup have zero. The [shader](../../addons/addon_character_calibration/anatomy/grip.gdshader)
uses that flag for roughness. This does not measure nail shape or colour.

The [weapon adapter](../../authoring/ranged_weapons/weapon_hand.gd)
rotates a patch of palm with the supporting thumb, twists thumb sections
and bends the wrist toward a prop-space forearm direction. It does not
resolve that direction from the shoulder and elbow. On the KORVEN left,
local palm relief toward the thumb fell from 10.70 mm in Cup to 5.81 mm.
This two-point depth check describes a contour. It cannot establish
lost volume. Review the thumb tip direction and the broad pad from thumb
to wrist in the actual player camera. An [intermediate grip](../../reports/survivor_controls/handling/20261229T120451538380Z/console.log)
put VORAN right at 1.34 times the combined wrist limit, KORVEN right
at 1.41, and had 268 stock intersections. The weapon team reproduced
the defect and adjusted its grips. The revised direct check cleared
86 tests with stable source hashes. The right wrists now reach 0.998
and 0.989 of the combined limit. Both support wrists passed too. The
KORVEN left contour reading remained at 5.81 mm.

The [current check](../../reports/survivor_controls/handling/20261229T121501401432Z/run.json)
reads the assembled hands. The earlier [first](../../reports/survivor_controls/handling/20261229T114322652474Z/identity.jpg)
and [second](../../reports/survivor_controls/handling/20261229T115019449886Z/identity.jpg)
comparisons replayed specific pose settings that could drift as the
weapon study changed. A [failed assembly](../../reports/survivor_controls/handling/20261229T115255470812Z/console.log)
hid the prop before contact collection. The check now runs contact
on visible triangles before isolating the hands. It confirms the
input mesh and reports wrist warnings separately. Before adopting
poses, use one shared calibration for the actual fitted thumb hinges,
palm and arm chain, then review the thumb pad, wrist contour, contacts
and grip through motion. Keep per-item contact and timing data separate
from hand anatomy. See the [control regression](../../reports/survivor_controls/20261229T115255485166Z/console.log).

### Sixteen item trials

The [reel](../../reports/survivor_controls/handling/20261229T114414071380Z/handling.mp4)
shows the body and a second close camera for 51.2 seconds, 1,024 frames
at 20 fps. These are independent holds and transfers. They skip strikes,
digging, gravity-driven bucket motion and item releases. The
[tools](../../reports/survivor_controls/handling/20261229T113948290490Z/tools.jpg)
and [supplies](../../reports/survivor_controls/handling/20261229T113948290490Z/supplies.jpg)
sheets show four keys each. Review the
[second key](../../reports/survivor_controls/handling/20261229T113948290490Z/details.jpg)
from another angle. The torch overlaps the face in projection and the
bucket tilts with the hand. Inspect both shaft hands and the remaining
right hands [bare](../../reports/survivor_controls/handling/20261229T114150790565Z/paired.jpg)
and [loaded](../../reports/survivor_controls/handling/20261229T114150790565Z/loaded.jpg).
The shaft study uses the closed reference grip with fixed stations.
It omits sliding and the shovel D handle.

The [60 Hz sweep](../../reports/survivor_controls/handling/20261229T114126757060Z/console.log)
passed 102,366 checks across 3,072 samples with 4,289 solves and 17,285
seating iterations. Peak limb length error was 0.00012 mm and the largest
mount error was 0.00213 mm. [Key readings](../../reports/survivor_controls/handling/20261229T114126757060Z/poses.csv)
include the wrist and elbow angles. Across 3,960 sampled digit profiles,
peak length change reached 0.296 mm against a 0.30 mm limit. These tests
cover movement relative to each chosen grip. They cannot establish fit
or consistent anatomy across different meshes.

- [Prop contacts](../../reports/survivor_controls/handling/20261229T114126757060Z/contact.csv)
  flagged crossings in 68 of 128 hand and key combinations. Fourteen
  objects had a flag, including both hands on each long tool. The tin
  and tray had none. Accessories, gaps and continuous contact remain
  unverified. These counts apply to the studio holds only.
- [Body strain](../../reports/survivor_controls/handling/20261229T113948290490Z/skin.csv)
  found 11,549 changes over 50% in 2,046,592 edge samples. The worst
  pelvis edge reached 4.23 times its bind length during low axe guard.
  The left upper arm reached 2.03 times during pickaxe lift. Check
  weights, sleeve folds and crouch silhouette from both sides.

Two [load](../../reports/survivor_controls/handling/20261229T112420751499Z/console.log)
[failures](../../reports/survivor_controls/handling/20261229T112952399198Z/console.log)
preceded the [first sweep](../../reports/survivor_controls/handling/20261229T113318295395Z/console.log).
The pickaxe met a thigh and both axe and shovel brought an elbow inside
the torso. Raising the holds and guiding the elbows outward corrected
those rejections. Changing the ready axe direction cleared the
[remaining profile failures](../../reports/survivor_controls/handling/20261229T113436530824Z/console.log)
without changing the tolerance. The [first close camera](../../reports/survivor_controls/handling/20261229T113501084302Z/details.jpg)
was blank. Both cameras now share the scene explicitly.

On 208 one-handed poses the solver took 52.83 and 55.88 ms, then
76.90 ms with additional inspection. Wrist checksums agreed, retained
memory delta was zero. The [sweep process](../../reports/survivor_controls/handling/20261229T114126757060Z/run.json)
used 15.89 CPU seconds and peaked at 624,717,824 working-set bytes.
GPU and temporary allocation costs remain unmeasured. Keep this study
local and disabled. Recheck actual displayed poses, finger clearance,
palm profile, wrist and elbow alignment, cloth strain and matched cost
before adopting any hold in gameplay.

### Single hand source and offline preparation

[The extraction test](../../authoring/survivor_controls/README.md#removing-runtime-hand-fitting)
turns the current fitted GLB into one temporary MeshLibrary for a cold
reload. The GLB is authoritative. Only the lab comparison runs the old
fit. No player or world reads the stage. The receipt pins the inputs and
the temporary output. Regenerate on a source change.

The [first reload](../../reports/survivor_hand_fit/20261229T121744560536Z/surface.csv)
found a right power-grip normal discrepancy and different Pinch colours.
The lab uses the alpha channel for finger flex. Its reflected hand arrays
can share that channel across requests. On both runs asking for Cradle
between two Pinch requests changed the second Pinch. The stored Pinch
matches the initial state and retains its own weights regardless of the
other gestures. During extraction preserve the stored shaft normal's
16-bit octahedral cell to avoid a second truncation.

The [reloaded resource](../../reports/survivor_hand_fit/20261229T122930662983Z/run.json)
occupies 4,417,550 bytes. [607 checks](../../reports/survivor_hand_fit/20261229T122930662983Z/console.log)
passed on 38 surfaces with eight morphs, 136,500 vertex samples and 34
inventory lookups. [Vertex positions, topology, colours and both UV sets](../../reports/survivor_hand_fit/20261229T122930662983Z/surface.csv)
agree exactly. Maximum normal vector difference was 0.000130. The
first lighting attempt [failed to parse](../../reports/survivor_hand_fit/20261229T123155166701Z/console.log).
The explicit ArrayMesh type fixes that test.

The entire reference selection took 47.84 and 34.51 ms in the headless
check. Reloading all surfaces took 27.30 and 19.44 ms with 7.20 MB
retained each time. This includes a repeated gesture diagnostic on the
reference side. Process peak was 667,365,376 bytes. Compare startup with
only the empty pair before migrating. A full catalogue timing cannot
settle the cost to an ordinary player.

#### Lighting and startup comparison

The [shader sheet](../../reports/survivor_hand_fit/20261229T123540926081Z/sheet.jpg)
has five lab views on the left and the same five views from disk on the
right. Each pass sampled 270 frames, 270 draw calls and 1,514,960 primitives.
The two lab passes were pixel-identical. All three disk passes differed
from their references by a mean absolute 0.03015 on a 0–255 scale, maximum 9.
The measurements below are summed viewport times in milliseconds.

| Run | Lab CPU A / B | Disk CPU | Lab GPU A / B | Disk GPU |
| --- | ---: | ---: | ---: | ---: |
| [First](../../reports/survivor_hand_fit/20261229T123540926081Z/console.log) | 33.801 / 36.849 | 37.839 | 52.467 / 98.543 | 81.866 |
| [Second](../../reports/survivor_hand_fit/20261229T125029376124Z/console.log) | 37.013 / 31.037 | 31.277 | 87.519 / 43.700 | 41.034 |
| [Third](../../reports/survivor_hand_fit/20261229T125107861446Z/console.log) | 34.566 / 40.843 | 30.966 | 33.717 / 40.228 | 78.626 |

Initial empty pair preparation took 14.5–25.9 ms from disk and 31.2–88.3 ms
in the lab. Timing order is fixed. Retained memory dropped during disk
loading, so these samples cannot separate delayed frees from allocations.
Temporary allocations remain unknown. GPU time is mixed. Keep the existing
player path until controlled startup, gameplay and memory checks pass.

### Support thumb review

The KORVEN support hand's Cup hinges measure 22.602 and 43.308 degrees.
The weapon team replaced the assumed 33 and 42 degree offsets. The
[initial local pad](../../reports/survivor_hand_fit/20261229T122058784481Z/support.jpg)
raised relief from 5.81 to 10.47 mm. Before is left, trial is right.
The 132-frame sweep had 31 unique relative positions. No digit moved
during the sculpt and all [support checks](../../reports/survivor_hand_fit/20261229T122058784481Z/console.log)
passed. Only the Python launcher changed during this first capture.
A [broader trial](../../reports/survivor_hand_fit/20261229T123340689969Z/support.jpg)
looked rounder but [failed 11 checks](../../reports/survivor_hand_fit/20261229T123340689969Z/console.log)
at the thumb socket. Reject it. Keep the GLB and shared hand asset
free of unapproved changes.

The [revised pad](../../reports/survivor_hand_fit/20261229T123540913883Z/support.jpg)
pins the socket and feathers the brush away from the first crease.
It reached 9.16 mm without shifting any finger. The [motion check](../../reports/survivor_hand_fit/20261229T123540913883Z/console.log)
on the existing rifle sequence passed 69,344 checks, 132 frames and
31 unique relative placements with no input changes. The first-person
difference is subtle and the thumb tip is still upright. Review the
static silhouette and hand contact against the reference before accepting
a pose. The current review covers the left support hand on the scoped
rifle. It does not certify the other grips or their animations.

### Little-finger side of the palm

The block below the KORVEN support fingers is visible in the original
relaxed and Cup surfaces. The same strip occurs in the base and all
32 open poses after reflection. The [December 27 fix](#outer-palm-and-book-support)
restored little-finger volume and the outer palm profile. Its
[measurement](../../tests/character_calibration.gd) samples the palm at
538, 695 and 849. The [loaded hand](../../reports/survivor_controls/handling/20261229T121501401432Z/profiles.csv)
still has a 12.43 mm little pad in 05B, Cup and KORVEN. The ridge lies
two vertices around the cross-section from the middle landmark. At
656, 693 and 730 the contour turns 52.3°, 58.5° and 66.3° in the GLB
and 52.4°, 58.7° and 66.8° after posing. The weapon reveals the corner
that the earlier width check missed.

The [first offline trial](../../reports/survivor_hand_fit/20261229T125851313557Z/heel.jpg)
rounded the outer edge but moved the palm's bearing surface. The
[dominant grip check](../../reports/survivor_hand_fit/20261229T125851313557Z/console.log)
failed with 4.52 mm clearance at the bottom of the rifle grip. Both
unchanged passes measured 3.95 mm. The initial crop also cut off part
of the palm. Reject that trial.

The [narrower contour](../../reports/survivor_hand_fit/20261229T130248248378Z/heel.jpg)
keeps the handle side fixed. Width, contact and the little pad survived
in the [static check](../../reports/survivor_hand_fit/20261229T130248248378Z/console.log).
The weapon team's fitted review and pairing scripts changed during that
capture. Repeat on stable inputs. The close-up also exposed vertical
streaks in the palm texture. At the little knuckle several neighbouring
points sample the same column of the GLB's palm texture.

The [first texture pass](../../reports/survivor_hand_fit/20261229T131112855483Z/heel.jpg)
on stable inputs spread the palm samples along the contour. A corner
remained near the finger root. Extending the taper to the last free row
and spreading the existing skin texture across the back as well produced
two identical JPEGs. The weapon review code changed during both
[the initial capture](../../reports/survivor_hand_fit/20261229T131340474972Z/run.json)
and [the repeat](../../reports/survivor_hand_fit/20261229T131444698640Z/run.json).
The [shared study](../../authoring/survivor_controls/palm_edge.gd) acts
once before posing, in memory. Keep the GLB and the player unchanged.

The [final comparison](../../reports/survivor_hand_fit/20261229T131529895119Z/heel.jpg)
has the same file hash with [stable inputs](../../reports/survivor_hand_fit/20261229T131529895119Z/run.json).
Saved is on the left, trial on the right. The original six collapsed
texture intervals now have positive width. The three loaded turns
measure 26.0°, 26.6° and 28.1°. At most 3.07 mm moved. The patch covers
238 faces. The 12.43 mm little pad, 15.39 mm flare and 4.61 mm relief
are unchanged. All 71,313 digit and seam samples across 33 open shapes
held still. The separate closed shaft and feed were untouched. Both
[default weapon fits](../../reports/survivor_hand_fit/20261229T131529895119Z/console.log)
passed. The rifle's bottom gap remained 3.95 mm. A crease is still
visible by the finger root. The study has no reference mask. It cannot
establish silhouette agreement or approve other grips or movement.

In this offline check KORVEN tested 7,448 triangles. Narrow comparisons
fell from 1,781 to 1,765. VORAN tested 5,992 triangles and 1,916 narrow
comparisons throughout. Assembly took 1.12 / 1.34 s then 2.18 s for
KORVEN and 1.30 / 2.01 s then 2.28 s for VORAN. The respective trial
assemblies retained 5,984,106 and 4,739,366 bytes. Peak working set
was 1,145,417,728 bytes for the process. Assembly time rose. No isolated
GPU or transient allocation measurement is available for this sculpt.
Keep this local pending review and measurement.

### Shared thumb, wrist and forearm

The [retained swap](../../reports/survivor_hand_release/20261230T081627801071Z/run.json)
installed [survivor.glb](../../authoring/lab_survivor/survivor.glb) on 2026-12-30.
Its SHA-256 is `aa1b99408b9987e8efe1ff7dc8c86a004b2f7bb024ad51be5ec76d4cbba87b2f`.
The full fitted hand packet has SHA-256
`4f8097f294c990475b85b631f982bebd2a44920e5f703c5faeefd75df67f0c09`.
The previous source remains recoverable. Only the installed file is
active. [Reloading the installation](../../reports/survivor_hand_release/20261230T081659910994Z/console.log)
passed 70,295 checks. Its [five-angle sheet](../../reports/survivor_hand_release/20261230T081643777782Z/identity.jpg)
and [60 profiles](../../reports/survivor_hand_release/20261230T081643777782Z/profiles.csv)
match the staged extraction byte for byte.

The [marked KORVEN view](../../reports/survivor_hand_release/20261230T081021289040Z/form.jpg)
is reproduced in the left column. The centre changes just the grip from
K17 to K18. The right uses that same K18 pose on the staged GLB. The
first row uses the original camera. The other rows show the joint,
unlit skin, forearm, nail side and fingers behind the guard. Compare
the two right columns to separate a hand edit from a change of pose.

| Reported problem | Cause and correction | Limit |
|---|---|---|
| Tube-shaped thumb | The open surface lost the eight signed thumbnail samples. The shaft layout retained them. Carry the detailed skin region and nail to the open thumb, remove the shaft pressure tint, narrow the neck and model the knuckles. The middle diameter changed from 23.7 to 22.9 mm. | The end pad and last seven sections stayed fixed. The nail can still turn edge-on. |
| Flat palm below the thumb | Add the thenar pad in wrist space and taper it toward the sockets. In the empty pair the height difference between the centre and the thumb side at 34 mm rose from 6.01 to 9.83 mm. | This ray measures the open palm only. In a rotated grip it can hit a different surface. |
| Black bands at the wrist | The [unlit view](../../reports/survivor_hand_release/20261229T153504031278Z/skin.jpg) retains the painted wrinkle strip. Feather its weight at the wrist. The average open weight from −13 to +5 mm fell from 77.5 to 21.8 on a 255 scale. | Keep normal skin detail, both original textures and signed seam copies. |
| Straight forearm and distant grip | Offset the muscle contours, tendons and wrist landmarks. Space the arm skin coordinates by distance on each side so the hairs follow the surface. | In K18 the first thumb ring remains about 8.9 mm from the guard while the pad nearly touches it. Closing the window requires different support seating and arm direction. Preserve the hand shape. |

The [first comparison](../../reports/survivor_hand_release/20261230T074915969264Z/form.jpg)
made the wrist swell too abruptly. The [second](../../reports/survivor_hand_release/20261230T075307480698Z/form.jpg)
reduced it and restored the nail. [The final preview](../../reports/survivor_hand_release/20261230T075753618968Z/form.jpg)
also redistributed the forearm texture. The right column of the direct
proof uses the actual GLB without the preview adjustment. All three raw
first-person images and 9,261 support-hand samples agree byte for byte
with the preview. The [offline design](../../authoring/survivor_controls/hand_form.py)
does no work during game or weapon playback.

The [isolated thumb study](../../reports/survivor_hand_release/20261229T154023931285Z/console.log)
checked 35 inputs on both sides, including zero and signed bends. Moving
the entire distal section together reduced maximum nail-region error
from 0.4321 to 0.000024 mm. This hinge is an authoring control. The
shared skin, nail flags and rest surfaces are in the file.

#### Grip checks

The [old static pair](../../reports/survivor_hand_release/20261230T080654185550Z/identity.jpg)
failed. F66 has 82 hand-to-hand crossings on the fuller surface. K12
reported zero crossings but the earlier failure also marked the second
pose invalid. The [new review](../../authoring/survivor_controls/hand_identity.gd)
counts each weapon separately. No intersection limit changed.
Use the team's F267 and K18 controls for comparing the
[previous file](../../reports/survivor_hand_release/20261230T080947816316Z/identity.jpg)
with [the staged GLB](../../reports/survivor_hand_release/20261230T080903799779Z/identity.jpg).
The first two rows are the unbent pair. The other pairs are empty,
closed pick, feed, Cup, VORAN and KORVEN. From left to right inspect
both faces, both edges and the fingertips. Each file passed 90 checks.
The [staged contacts](../../reports/survivor_hand_release/20261230T080903799779Z/console.log)
have no weapon or hand-to-hand intersections on either grip. Those
are static checks. Neither pose is visually approved or part of the GLB.

The [independent rebuild](../../reports/survivor_hand_release/20261230T080702435735Z/console.log)
matched the staged file. It preserved all 13,699 channel identities and
time samples, the body, camera, tool and joint tracks, 8,496 shaft
triangles across both endpoints, and the original recovery data.
The [native input check](../../reports/survivor_hand_release/20261230T080928872955Z/console.log)
measured a maximum centre or length drift of 0.00000096 mm. No new
disjoint triangle pairs crossed. The eight inherited warnings in the
[native input table](#native-grip-inputs) remain. Use a clean bind for new work.

The [hand playback audit](../../reports/survivor_hand_release/20261230T081105744859Z/console.log)
compared 48,848,540 positions. The outer fold remained at 32.99° left
and 37.43° right. No tested outer face reversed. The largest difference
from an ideal uncompressed wrist fit was 7.35 mm on the forearm at
ShovelDig frame 93, previously 7.38 mm. The four RMS errors range
from 0.060 to 0.222 mm. Keep the existing action timing and review
the shovel pose before replacing any player movement.
[Godot import](../../reports/survivor_hand_release/20261230T081000092798Z/console.log)
passed 70,622 checks on the staged file. It loaded all 133 clips on
the 57-bone rig. The [imported meshes](../../reports/survivor_hand_release/20261230T081000092798Z/imported.jpg),
[body poses](../../reports/survivor_hand_release/20261230T081000092798Z/body.jpg)
and [first-person actions](../../reports/survivor_hand_release/20261230T081000092798Z/first.jpg)
use only the saved scene. The [lighting sheet](../../reports/survivor_hand_release/20261230T081048864170Z/sheet.jpg)
compares the old extraction on the left with the new one on the right.
Both produced repeatable images on 270 views. Differences between
the two extractions are expected.

#### Installed regression checks

The [recapture](../../reports/survivor_hand_release/20261230T082000973474Z/console.log)
rebuilt the entire 263,620,656-byte file from the rig in memory, including
123 takes. Its SHA-256 matches the installed GLB exactly. An earlier
[attempt on the predecessor](../../reports/survivor_hand_release/20261229T153739429406Z/console.log)
rounded an embedded numeric value when passing the hand description
through a second JSON encoding. The capture now carries a digest of
the original hand packet and verifies the bytes before reusing its
directory. The [corrected predecessor capture](../../reports/survivor_hand_release/20261229T154053140538Z/console.log)
also matched that earlier source byte for byte.

On the installed file the [thumb hinge](../../reports/survivor_hand_release/20261230T081718495025Z/console.log)
passed 423 checks with a maximum nail error of 0.000024 mm. The
[control suite](../../reports/survivor_hand_release/20261230T081737042602Z/console.log)
passed 213,299 checks. Its 115-row audit matched the previous run. The
[item study](../../reports/survivor_hand_release/20261230T081858004419Z/console.log)
passed 102,366 checks across 3,072 frames and 64 key poses. Grip drift
peaked at 0.00213 mm. All elbow, wrist, crouch and grip readings matched
the previous file. The largest change to a pad reading was under
0.00006 mm. The separate [contact review](../../reports/survivor_hand_release/20261230T081858004419Z/contact.csv)
still flags the same 68 of 128 hand and object combinations. Those
warnings do not pass a final fit review.

The two [previous](../../reports/survivor_hand_release/20261229T153608022465Z/console.log)
[control runs](../../reports/survivor_hand_release/20261229T153633101933Z/console.log)
and two [installed](../../reports/survivor_hand_release/20261230T081913400260Z/console.log)
[replays](../../reports/survivor_hand_release/20261230T081937730559Z/console.log)
each submitted 29,721 draws and 88,685,578 primitives over the
180-tick segment. This includes the live rig. The isolated hand
comparison below measures the effect of replacing the surface.

#### Cost and activation

The [reloaded extraction](../../reports/survivor_hand_release/20261230T080838670875Z/console.log)
matched both GLBs to their respective derivatives, including 38
surfaces, 16 combined morph endpoints and 34 item mappings. The older
runtime pinch still changes after cradle. This warning is separate from
the saved meshes, whose weights stayed fixed.

[Interleaved viewport timings](../../reports/survivor_hand_release/20261230T081150098837Z/cost.csv)
used 38 mesh bindings, 24 blend requests, 270 sampled views, 270 draws
and 1,514,960 primitives per pass. The first two unchanged runs spent
34.85 / 37.73 ms on viewport CPU and 60.48 / 55.16 ms on GPU. After those
two, four paired passes per file gave the following totals per pass.

| Measured work | Prior extraction | Revised extraction |
|---|---:|---:|
| Viewport CPU, median and range (ms) | 36.78 (32.81–48.28) | 41.27 (32.29–51.36) |
| Viewport GPU, median and range (ms) | 65.00 (57.62–66.67) | 58.15 (39.46–71.21) |
| Mesh and blend submission, median (µs) | 1,910 | 1,856 |
| Retained engine bytes / net objects | 644 / 0 | 644 / 0 |
| Peak engine bytes in shared process | 182,707,975 | 182,707,975 |

The [process](../../reports/survivor_hand_release/20261230T081150098837Z/run.json)
used 13.84 CPU seconds and peaked at 750,948,352 sampled working-set
bytes. Timing evidence is mixed and the transient allocation count
is unavailable. This is an authoring asset change only. Before migrating
the lab, measure cold and repeated loads, callbacks, allocations, GPU and
CPU cost on the actual player. Recheck crouch, elbow approach, sleeve,
trigger and support grips, then require visual acceptance and stable
cost before removing the old fitting code or committing.

### Shared palm surface and hand playback

The [earlier retained swap](../../reports/survivor_hand_release/20261229T150437992994Z/run.json)
installed the [shared GLB](../../authoring/lab_survivor/survivor.glb)
with digest `b3006ed3a996f7e9e1a38b34abccda53514496e91e519fe7416644be8ab4939c`.
The previous file was verified separately as
`5c1c2ca0a444ade174f79dd1fa6ab72e80305849923cbea9d725f3d202d975f2`.
Only the active file is an authoring input. The retained original is
a recovery copy. The staged resource is a derivative for measurement,
outside the addon. The playable lab remains unchanged.

The [original playback](../../reports/survivor_hand_release/20261229T144540871448Z/console.log)
and [baked playback](../../reports/survivor_hand_release/20261229T145133204883Z/console.log)
measure all 262 affected faces at 3,438 left and 2,062 right open-hand
samples. In 1,441,000 face checks the largest fold went from 73.116°
on both sides to 32.987° on the left and 37.430° on the right. The
sharpest remaining example was frame 8 of the first-person punch.
Against the intended fitted shape, playback preserved at least 99.13%
of face area and all face orientations. Total audit wall time was
51.34 s before the edit and 50.38 s after it.

The [active file reimport](../../reports/survivor_hand_release/20261229T150747341584Z/console.log)
passed 70,295 checks. [Direct hand extraction](../../reports/survivor_hand_release/20261229T150814222756Z/identity.jpg)
from the installed GLB produced the same JPEG and
[60 finger profiles](../../reports/survivor_hand_release/20261229T150814222756Z/profiles.csv)
as the staged reload, byte for byte. The static study reads
`fitted.gd` directly. No palm sculpt or lab fitting runs to obtain a hand.

#### Native grip inputs

The [input audit](../../reports/survivor_hand_release/20261229T150959919393Z/console.log)
checked 35 endpoints in both files. All 175 digit centre lengths
are identical across the change. The new surface introduced zero
additional pairs of intersecting disjoint triangles. No such pair
involves the edited strip. Twenty-seven inputs preserved lengths to
0.01 mm within their layout and passed the strict crossing test.
These include Cup, Round, Corner, ThinEdge, PowerGrip and the supplies.
Length here means the sum of short links between section centres.

| Previous and current input | Pairs in strict intersection | Largest centre length change vs layout |
|---|---:|---:|
| Relaxed | 21 | <0.001 mm |
| Cradle / Pinch / Support | 39 / 33 / 43 | <0.001 mm |
| Point / LeftPoint | 21 / 21 | 23.260 / 23.264 mm |
| Fist | 762 | 17.368 mm |
| Feed at full weight | 281 | <0.001 mm |

The counts describe the unposed endpoints, including concealed faces.
They do not measure penetration depth or visibility during an action.
Keep the archive and existing animation targets intact. Do not start
a new grip from an already intersecting endpoint. Recheck all controls
and model contacts on the final pose. In particular a wrist within its
allowed angles can obscure a distorted thumb.

#### Static KORVEN support hand

The [first independent assembly](../../reports/survivor_hand_release/20261229T151705877394Z/console.log)
omitted the trial's native primary hinge mode. The primary thumb crossed
the palm and the test refused the pair. Enabling the same measured
hinges as the registered caller on the trial only resolved it. Keep
the reported K13 baseline unchanged.

[Same-camera views](../../reports/survivor_hand_release/20261229T151907757436Z/wrist.jpg)
and [per-stage strain](../../reports/survivor_hand_release/20261229T151907757436Z/wrist.csv)
compare K13 on the left with K17 on the right. K13 starts at Cup.
K17 uses Round for support and Corner for the primary grip. The first
camera reproduces the reported oblique view. In rows four and five
the prop and material are removed. Compare the readings to each
grip's actual GLB input. The net turn measures how the thumb skin
rotates about its centre line after allowing for the bend.

| Left hand | K13 | K17 |
|---|---:|---:|
| Lean toward the front of the prop | −3.27° | 21.85° |
| Lean in the reported camera | −10.51° | 6.93° |
| Net axial skin rotation | 76.22° | −0.48° |
| Longest relative thumb edge | 1.639 | 1.295 |
| Smallest relative palm triangle | 17.97% | 52.08% |
| Ray distance from first thumb centre to nearest visible skin | 70.03 mm | 27.08 mm |

The local section radii and centre intervals stayed within 0.0001 mm
of each input on both hands. The earlier hand passed these local checks
despite severe strain between sections. K17 passed the static web and
edge limits, with little margin on a web edge at 1.395 against 1.40.
The remaining highlight, contact and silhouette still need visual
review. Neither weapon pose is baked into the character.

#### Playback and reload measurements

The [last row of the previous trial](../../reports/survivor_hand_fit/20261229T131529895119Z/heel.jpg)
still ended in a corner at the little-finger socket. The attachment is
part of the source hand. A weapon pose cannot round that edge. The first
[extended contour](../../reports/survivor_hand_release/20261229T133813697259Z/heel.jpg)
takes the arc through the last palm row. Reject that version because
some skin triangles reversed direction. The [skin and clay comparison](../../reports/survivor_hand_release/20261229T134435221801Z/heel.jpg)
also distributes the skin coordinates by distance. The left column is
the previous file. The right is the authored contour. The final row
separates the shape from the creases in the skin. This is a material and
shape comparison without a reference mask.

The [registered static check](../../reports/survivor_hand_release/20261229T134435221801Z/console.log)
measured 60.31° to 24.97° at the outer palm edge and 47.86° to 32.85°
where it meets the little finger. The maximum movement was 3.226 mm.
The little pad, flare and relief stayed at 12.43, 15.39 and 4.61 mm.
All 71,313 digit and seam samples held. The closed hand and its Feed
endpoint are unchanged. The [stage](../../reports/survivor_hand_release/20261229T135156837330Z/run.json)
checks 262 affected faces per shape across 33 shapes. The smallest
area ratio over all shapes was 0.583. None flipped. The registered F66
and K12 tests check geometry. They do not approve either weapon's pose.

The [independent rebuild](../../reports/survivor_hand_release/20261229T135441694467Z/console.log)
matched the serialized file. It checked 13,699 animation channels,
8,496 shaft triangles and 2,771,952 split positions and normals on the
editable and attached open hands. The largest vector difference was
0.0000001. The source joint and tool tracks, action data and earlier
checkpoints are intact. The four open corrective tracks have new
weights for the reshaped surface at the same sample times.

[Reloading the GLB](../../reports/survivor_hand_release/20261229T142448940213Z/heel.jpg)
without a brush matched the prior in-memory trial in every view. The
middle 386 rows of each 800 × 500 tile were byte-identical after JPEG
decoding, excluding 64 rows above and 50 below. The hard ledge became
a rounded edge. A finer skin line and some facets in the silhouette
remain. The three loaded turns changed from 52.36°, 58.67°, 66.80°
to 25.97°, 26.64°, 28.11°. Both registered weapons kept zero digit
drift and no new intersections.

The [offline static assemblies](../../reports/survivor_hand_release/20261229T142448940213Z/console.log)
took 1.618 / 1.479 s then 2.048 s for KORVEN and 0.974 / 1.910 s then
1.672 s for VORAN. KORVEN checked 7,448 triangles. Its narrow comparisons
fell from 1,858 to 1,842. VORAN checked 5,992 triangles and 3,660 narrow
comparisons throughout. The final assemblies retained 5,979,518 and
4,334,942 bytes. The process took 20.73 CPU seconds with a peak working
set of 1,242,603,520 bytes. The KORVEN time rose. These assembly timings
include offline fitting for the props. No such assembly is needed to
read the saved palm.

The [fresh Godot import](../../reports/survivor_hand_release/20261229T142755029666Z/console.log)
passed 70,622 checks on the full scene. It recovered one skeleton with
57 joints, 56 weighted bones and 133 clips. Inspect [both hands from
five directions](../../reports/survivor_hand_release/20261229T142755029666Z/imported.jpg),
the [body actions](../../reports/survivor_hand_release/20261229T142755029666Z/body.jpg)
and the [first-person actions](../../reports/survivor_hand_release/20261229T142755029666Z/first.jpg).
All 870 sampled camera-space wrist and prop translations matched
exactly. Over 5,022 joint samples on 62 body takes, position error
was below 0.000002 mm and rotation error below 0.04°. Full import
and capture used 8.92 CPU seconds and peaked at 1,612,644,352 bytes.
The player does not import this full authoring scene at startup.

The [original](../../reports/survivor_hand_release/20261229T140330767751Z/console.log)
and [new channel audit](../../reports/survivor_hand_release/20261229T135655151936Z/console.log)
evaluated 48,848,540 wrist-space positions each. Both include the
forearm. Each chart's peak still occurs at the same sample.

| Surface | RMS error in mm, both files | Peak in mm | Location | Previous / new peak in the outer strip, mm |
|---|---:|---:|---|---:|
| Open left | 0.06214 | 3.238 | Pour 57 | 0.10736 / 0.10736 |
| Open right | 0.10159 | 3.626 | Use229 38 | 0.08247 / 0.08229 |
| Shaft left | 0.08282 | 5.269 | AxeChopMiss 43 | 0.18183 / 0.18183 |
| Shaft right | 0.22239 | 7.383 | ShovelDig 93 | 0.57406 / 0.57406 |

The [first reload test](../../reports/survivor_hand_release/20261229T143101534410Z/console.log)
counted ten family contact IDs again as dedicated supplies. That made
the lab build unrelated bag poses for items such as the manual. The
[matched test](../../reports/survivor_hand_release/20261229T143918176647Z/console.log)
counts each named family once. It checks all 34 inventory keys,
including aliases, independently. Both tests read the same resource.
The [mesh comparison](../../reports/survivor_hand_release/20261229T143918176647Z/surface.csv)
is identical across runs. All 1,240 matched checks passed. These cover
38 surfaces, eight distinct morphs and 286,020 vertex samples across the
two comparisons and the unchanged shaft controls. Maximum normal vector
difference was 0.000130. The old lab still changes the Pinch weights when
Cradle is requested in between. The saved gestures have separate weights.

The 4,420,624-byte resource took 2.284 s to build offline. Matched lab
preparation took 36.535 / 36.386 ms with 7,217,664 / 6,536,172 bytes
retained. Two full reloads took 13.674 / 16.537 ms with 7,189,184 /
7,188,020 bytes retained. The headless process peaked at 686,030,848
bytes. The reference work includes a repeated gesture diagnostic.
Keep initial empty-pair loading separate from these catalogue numbers.

The [staged identity check](../../reports/survivor_hand_release/20261229T144142770915Z/identity.jpg)
passed [90 checks](../../reports/survivor_hand_release/20261229T144142770915Z/console.log).
The [measurements](../../reports/survivor_hand_release/20261229T144142770915Z/profiles.csv)
start from the actual pose, including the 2,170-point PowerGrip for
VORAN's right hand. The first pair is the unbent lab reference. Hand
identity and contact clearance alone cannot establish natural joint motion.

The [new lighting sheet](../../reports/survivor_hand_release/20261229T145034386632Z/sheet.jpg)
pairs five lab views with five from the extracted meshes. Each of four
passes submitted 270 draws and 1,514,960 primitives. The lab passes
matched pixel for pixel. Both disk passes differed from the old player
by a mean absolute 0.286 levels on a 0–255 scale. The [peak per surface](../../reports/survivor_hand_release/20261229T145034386632Z/lighting.csv)
reached 75 on the revised open contour and at most 9 on the unchanged
shaft and Feed, consistent with the earlier packing difference.

| [Order](../../reports/survivor_hand_release/20261229T145034386632Z/console.log) | Empty pair preparation, ms | Sum of viewport CPU, ms | Sum of viewport GPU, ms | Engine peak, bytes |
|---|---:|---:|---:|---:|
| Lab A | 96.183 | 34.516 | 62.459 | 191,400,871 |
| Lab B | 40.642 | 37.650 | 52.650 | 191,554,687 |
| Disk A | 20.395 | 40.856 | 29.058 | 191,652,271 |
| Disk B | 20.261 | 43.778 | 27.015 | 191,656,175 |

Process peak was 764,719,104 bytes. The fixed order includes first-use
cost and delayed frees. Temporary allocations were not measured.
Empty pair loading improved, viewport CPU increased and earlier GPU
times varied. Keep the extracted library out of normal play. Recheck
interleaved, warmed draws and real item transitions before replacing
any live construction code.

The 7.383 mm peak is 176 mm up the forearm at bind vertex 279. It
predates this sculpt. Keep the action inputs intact. The optional
[thumb control](../../authoring/survivor_controls/README.md#separate-thumb-and-palm-trial)
is a separate static test. Its poses are outside the saved asset.

On the [original F171 and K14 check](../../reports/ranged_weapons/20261229T143226148621Z/console.log)
all six zero-angle calls returned byte-identical data. The four posed
hands had zero seam error and maximum link drift of 0.00006 mm. VORAN
came close to the test limits. Its support hand stretched an edge to
1.391 times the initial length and the primary hand retained 51.26%
of its smallest relative face area. The shaft socket stayed 0.240 mm
above the bend boundary. These are measurements of the separate static
trial on the preceding GLB. Keep contact and silhouette approval with
the weapon review.

## Survivor pose controls

**Partial, local authoring work, 2026-12-29.** Awaiting user review.
The GLB accurately preserves actions in which a wrist can bend sharply
even with correct arm lengths. The right hand in `AxeChopMiss` at tick
44 diverges 113.55° from the lower arm. The highest camera-space
reading is 67.35° for `FP_ShovelDig` at tick 94. These measure the hand
frame's longitudinal axis against the elbow-to-wrist vector. Use them
to find poses worth inspecting. They do not measure clinical joint angles.

The independent [Pose Studio](../../authoring/survivor_controls/README.md)
reads the fitted survivor and constrains new poses and transitions.
The original asset, ranged workbench, player and lab are unchanged.
Reproduce with **Ready**, **Set start**, **Reach**, **Build path**.
Scrub to the end and increase the right forward distance to 58 cm.
The elbow stays bent and the editor keeps the previous pose. To inspect
the thumb problem, use **Ready**, **Source**, **Set start**, **Curl**
and **Build path**, then repeat starting with **Open**.

### Studio evidence

Local changes over cc336bfd, Godot 4.7.2 Steam, private desktop, no
world or seed. The [studio](../../reports/survivor_controls/20261229T110834523125Z/studio.jpg)
shows the reach with wrist guides and the checked timeline. The
[body sheet](../../reports/survivor_controls/20261229T110834523125Z/body.jpg)
shows rest, ready, reach and lift across the top. Below are front and
side views of the crouch, reach and carry. The
[hand sheet](../../reports/survivor_controls/20261229T110834523125Z/hands.jpg)
shows the left and right source hands, then the left and right power
grips. Each row has back, palm, two edges and a view from the fingertips.
The [render checks](../../reports/survivor_controls/20261229T110834523125Z/run.json)
verify the actual skin transforms and sockets in all eight views.

The [first sheet](../../reports/survivor_controls/20261229T105334844257Z/body.jpg)
was cropped. A [second framing](../../reports/survivor_controls/20261229T105430943158Z/studio.jpg)
still clipped the boots. A fixed viewport and revised framing addressed
both. [Early tests](../../reports/survivor_controls/20261229T105827574089Z/console.log)
had bad boundary fixtures and unused viewport resources. The
[next run](../../reports/survivor_controls/20261229T105917230438Z/console.log)
exposed lost small rotations near the elbow. Explicit shortest-arc
rotations restored alignment. A [slider test](../../reports/survivor_controls/20261229T110247147998Z/console.log)
attempted to set its existing rounded value so it never emitted a change.
The updated check drives a distinct curl value and verifies the joint.

The [first recording](../../reports/survivor_controls/20261229T110411281210Z/console.log)
stopped at a thumb-to-palm crossing during a direct source curl. Ten
[intermediate poses](../../reports/survivor_controls/20261229T110521782987Z/console.log)
also failed. New poses start in Relaxed. The source remains available
with the direct curl blocked. Keep the guard active when revisiting
the inherited thumb web and prove the full path in both directions
before accepting that transition.

The [motion preview](../../reports/survivor_controls/20261229T111105414199Z/preview.mp4)
shows 634 samples at half speed, with holds and cuts between studies.
The [earlier stream](../../reports/survivor_controls/20261229T110911549698Z/console.log)
failed at the encoder's frame-count limit. Check duration before sending
the stream. The [manifest](images/manifest.json) records original paths
and hashes. All generated media remain in the pinned report folders.

### Studio verification and remaining work

The [motion audit](../../reports/survivor_controls/20261229T111313893420Z/motion_audit.csv)
checks 54 body actions and 61 foreground actions with arm packets.
Of 9,668 body arm samples, 874 exceeded the elbow review interval
and 857 exceeded 55° wrist deviation. Of 10,544 foreground samples,
662 and 253 respectively crossed those limits. Counts can overlap.
No segment was off by 1 mm. Saving accurate lengths alone cannot
rule out a visually broken wrist.

The [headless suite](../../reports/survivor_controls/20261229T111313893420Z/console.log)
checked 2,673 mirrored wrist targets at three crouch depths. Of these,
905 passed the body solver and 1,768 were blocked. All 30 ordered
transitions between the six body presets passed at 60 Hz. A deliberate
crossing of the inner reach limit failed between two valid endpoints.
The new tests also cover both hands independently through curl and
release from Open, Relaxed and Point.

Two unchanged runs of the existing 636 hand checks measured
[1.452 s](../../reports/survivor_controls/20261229T104723760133Z/console.log)
and [1.182 s](../../reports/survivor_controls/20261229T104739759897Z/console.log)
for 20 grip evaluations. The expanded run reproduced their clearances
and 287,528 retained bytes in 2.159 s. The three timed 240-solve body
batches took 43.672, 46.754 and 49.491 ms, with identical summed wrist positions.
The [process receipt](../../reports/survivor_controls/20261229T111313893420Z/run.json)
records 89.05 s of total CPU and 596.7 MiB sampled peak
working set. These are offline checks with concurrent work. The extra
body solves have no previous equivalent. Render GPU time and transient
allocation counts remain unmeasured. Keep the studio local, disabled
in play and uncommitted pending matched cost checks.

Inspection of the studio cannot establish a finished game animation.
The feet are planted, body clearance is approximate and the closed
hands are independent. Next test an actual two-hand prop across the
axe miss and shovel dig in both cameras. Compare joint paths, tool
contact, shank clearance, wrist seams, visual approval and cost against
the existing actions before considering any rebake or runtime adoption.

## Fitted survivor source

See the [latest first- and third-person replays](#fitted-hands-and-material-impacts)
for contact variants, joint and cloth motion, hand shading and the
[weapon grip source](../../authoring/lab_survivor/README.md#starting-a-new-weapon-grip).

**Local authoring checkpoint, 2026-12-29.** The previous fitted file
used borrowed cameras and tools for the foreground review. The
[current survivor](../../authoring/lab_survivor/survivor.glb) carries
its own FirstPerson camera, inventory models, gesture and body tracks,
and the complete earlier GLB. Open the asset and play FP_PickWide
from the camera, then switch to an external view for PickWideLow.
See [coverage and limitations](../../authoring/lab_survivor/README.md#what-the-checkpoint-covers)
and [verification](../../authoring/lab_survivor/README.md#recovery-and-verification).
The packaged player and gameplay controls remain unchanged.

The following isolated captures render only the imported GLB, using
a fixed background and review lights. Each sheet shows original
TerraForest work by the contributors with OpenAI Codex. The source
[provenance](../../authoring/lab_survivor/README.md) applies.

* [First person](../../reports/checks/20261228T225957871756Z/view.jpg) shows Wide Grip,
  Diagonal, axe chop, shovel dig and shovel thrust at rest, lift, contact
  and recovery. The framing preserves the low supporting hand on both picks.
* [External view](../../reports/checks/20261228T225957871756Z/tools.jpg) shows the
  same order with crouched recovery at right.
* [Actions](../../reports/checks/20261228T225957871756Z/actions.jpg) shows B Grounded
  punch and shove, hatchet, torch, hammer and bucket scoop.
  [Supplies](../../reports/checks/20261228T225957871756Z/belt.jpg) shows the bottle,
  apple, tin, manual and letter.
* [Hands](../../reports/checks/20261228T225957871756Z/hands.jpg) shows left and right
  relaxed and closed from five angles. [Skin](../../reports/checks/20261228T225957871756Z/survivor.jpg)
  shows the body, relaxed right hand, closed grip and fist.

The first [import](../../reports/checks/20261228T224649662037Z/console.log)
lost up to 30.53 mm of wrist travel at the default sampling rate.
60 Hz restored the recorded positions. The [next review](../../reports/checks/20261228T224829458466Z/actions.jpg)
retained the prior prop across clips, and nonuniform book scale rotated
incorrectly. Distinct inactive keys and a separate scale node fixed both.
The [next sheet](../../reports/checks/20261228T225040389697Z/actions.jpg)
still lacked the bucket shell and wood textures. The [initial body sheet](../../reports/checks/20261228T225329609507Z/tools.jpg)
revealed that all five original Low actions lacked a tool selection.
The expanded tests check the inactive props, body poses and foreground
transforms. Two script typing errors and an incomplete encoder stopped
development runs before publication.

The [first joint comparison](../../reports/checks/20261228T225638665191Z/console.log)
caught the pelvis carrying over from the prior crouch to StudioGaze.
The Godot import now retains constant joint reset tracks at 60 Hz.
The [staged file](../../reports/checks/20261228T225821601162Z/run.json) and
[clean review](../../reports/checks/20261228T225957871756Z/run.json) produced
the same 69,395,472 bytes. The [reopened GLB](../../reports/checks/20261228T230154195749Z/run.json)
matched a fresh capture byte for byte, including the 86 new takes.
The 555 foreground transform samples matched
the recorded positions exactly. The 3,726 body samples across 46 takes
matched within 0.000002 mm and 0.00070 rad. The five standing strokes
in both views followed identical paths before contact and separate
hit and miss recoveries. The closed mesh's editable body index is
resampled, while the foreground retains the exact grip topology.

The two unchanged [control A](../../reports/checks/20261228T223632267437Z/console.log)
and [control B](../../reports/checks/20261228T223701912235Z/console.log)
runs and the final runs replayed the same 180 ticks before importing.
Each produced 29,721 draw calls, 88,685,578 primitives, matching
travel and wrist traces and 1,780,841 retained setup bytes. The tick
loop retained one object and 5,080 bytes. Transient allocations remain
unmeasured.

| Run | Million CPU cycles | Render CPU ms | GPU ms | Peak bytes before export |
|---|---:|---:|---:|---:|
| Control A | 178.77 | 67.65 | 382.52 | 184,090,896 |
| Control B | 178.05 | 66.87 | 247.22 | 184,090,880 |
| Stage | 202.74 | 74.06 | 394.51 | 184,799,116 |
| Review | 188.82 | 76.65 | 456.30 | 184,799,120 |
| [Saved source](../../reports/checks/20261228T230154195749Z/console.log) | 175.35 | 64.33 | 164.72 | 184,799,116 |

The export and review are offline. The review reached 699,781,422 bytes
including the comparison buffers. Reopening the file peaked at
648,326,283 bytes. The player still uses its packaged
library. Performance evidence is mixed. Keep this local and retest
equipped costs and visual parity before any change in game or commit.
The independent studio arm fit is retained as authoring data. The
foreground shader and live procedural movement still need separate
parity checks before the game could switch to the captured tracks.

### Fitted hands and material impacts

[First person](../../reports/checks/20261229T083750770312Z/first-person.mp4) · [Third person](../../reports/checks/20261229T083750770312Z/third-person.mp4) · [Matched frames](../../reports/checks/20261229T083055032917Z/framing.jpg) · [Measurements](../../reports/checks/20261229T083750770312Z/console.log)

**Local source, 2026-12-29.** The left pane shows the live calibration player
and the right pane shows the GLB with its own animations and materials.
Use the pair at 10.6 s to compare the axe on wood, stone and a body.
The late soil catch is at 28.3 s. The movies show the sampled motion
under the same light without target actors, collision effects, HUD or audio.

The [asset](../../authoring/lab_survivor/survivor.glb) stores 133 clips,
including 61 first-person actions. The original 96 captured takes retained
the same keys, lens, vest, arm and capsule data. The 27 extra takes cover
low misses and alternate contacts, including a stone rebound, hard shovel
stop and a thrust turning into a scoop. The live third-person pick uses the
same stop for resisted contacts. The GLB preserves that choice.

The [fitted hand reader](../../authoring/lab_survivor/README.md#starting-a-new-weapon-grip)
returns the actual wrist-space geometry. The original MeshLibrary has 2,126
vertices per hand. The fitted open hand has 3,087. The fitted shaft grip
has 2,170. Their indices are incompatible. The separate ranged hand study
still uses the construction layout. No ranged pose or runtime was changed.

The new hand materials use signed palm charts and nail roughness baked to
embedded textures. Wrist and elbow folds, finger trail, sleeve drape and
vest corrections play as standard glTF morphs. The [first fit](../../reports/checks/20261229T081917987387Z/console.log)
left a 16.59 mm local peak at a hard bend. The [first comparison](../../reports/checks/20261229T082411132512Z/console.log)
also rejected an authoring method name that conflicted with RefCounted.
The reviewed export adds residual shapes for rare bends and uses
`grip_reference`. Across both fitted shaft meshes, the worst local elbow
deviation from the shader calculation was 7.38 mm during ShovelDig, frame
93. The largest wrist deviation was 1.47 mm on AxeChopMiss, frame 44.
The four hand surfaces measured 0.06 to 0.23 mm RMS. No added bend
moved the rigid gripping fingers. Corrected clothing surfaces measured
below 0.56 mm peak local error. These are local geometry checks, separate
from the playback transforms and from the rendered appearance.

[Stage](../../reports/checks/20261229T082714471072Z/run.json) · [Review](../../reports/checks/20261229T083147798116Z/run.json) · [Import](../../reports/checks/20261229T084027911003Z/run.json) · [Hand views](../../reports/checks/20261229T083147798116Z/hands.jpg)

Across 3,661 source frame pairs at 60 Hz, 5,332 wrist samples agreed
within 0.001 mm in position and the slide weights agreed to six decimals.
For a visual cross-check, both H.264 streams decoded completely at 1440 × 624.
Crop the two 720 × 480 panes starting at y=56, halve each dimension with
area filtering, exclude four columns on each side and average absolute RGB
differences over each active cut, omitting holds and the repeated slow cut.
Averaging the common cuts equally, differences fell from 0.546 to 0.323
across 16 first-person cuts and from 0.357 to 0.299 across 15 third-person
cuts (8-bit channels). All common cuts improved. These figures include
compression and background. They do not measure vertex alignment or prove
that shading is identical.

**Cost remains open.** The previous [stage](../../reports/checks/20261229T075036699751Z/console.log)
and [review](../../reports/checks/20261229T074901848326Z/console.log) took 53.2–54.4 seconds
of wall time through encoding with a Godot peak of 966 MB. With the larger
inventory, the same procedures measured 164.9–170.2 seconds and 1,608 MB.
These totals include sampling. They exclude the encoder worker's memory.
The file grew from 123,941,720 to 259,140,824 bytes including recovery data.
[Control one](../../reports/checks/20261229T080910570113Z/console.log) and
[control two](../../reports/checks/20261229T081014100026Z/console.log) took
4.89–5.40 seconds for 16 framing pairs, peaking at 275 MB. The new
[framing pass](../../reports/checks/20261229T083055032917Z/console.log) took
6.02 seconds for 19 pairs and peaked at 342 MB. The unchanged player preflight
still drew 29,721 calls and 88,685,578 primitives over 180 ticks. Stage
and review recorded 71.7–74.6 ms CPU, 208–307 ms GPU and 520–5,080 retained
bytes versus the preceding 59.2–67.4 ms CPU, 291–376 ms GPU and 520–5,080
retained bytes. Timing varied across shared-machine runs. The preflight loads the existing player. Transient allocations and
separate import GPU costs remain unmeasured. Keep this local and outside
gameplay pending performance qualification.

### Fitted grip and waist comparison

[First person](../../reports/checks/20261229T075915552151Z/first-person.mp4) · [Third person](../../reports/checks/20261229T075915552151Z/third-person.mp4) · [Matched views](../../reports/checks/20261229T075807057932Z/framing.jpg) · [Measurements](../../reports/checks/20261229T075915552151Z/console.log)

**Local source only, 2026-12-29.** The left pane uses the calibration
mannequin. The right pane runs the saved GLB's camera, materials, meshes
and actions. The live character and packaged library are unchanged.
Both views repeat Wide Grip at half speed, then show Diagonal, a miss,
the crouched pick, standing and crouched axe and digging, shovel thrust,
unarmed actions, the tool rack and the field manual. The cameras show
the same tick under matched lighting. Contacts are sampled responses.
The captures omit gameplay audio, impacts in the world and the HUD.

The previous performance resampled shaft grips onto the open body
mesh. The performed takes now share the actual open and closed meshes
between optical wrists and bone attachments. Feed and the wrist and
elbow bends have separate tracks. The rig retains all 57 bones and
34 editable hand poses plus a fitted-mesh switch. All 8,496 grip
triangles matched at both slide endpoints. The 78 existing frame arrays,
46 joint arrays and six travel tracks were unchanged. The updated GLB
contains 106 clips, including 45 foreground actions, and preserves the
earlier 101-clip file by hash. See [recovery](../../authoring/lab_survivor/README.md#recovery-and-verification).

A clean import of the previous performance [retained the colours but
disabled vertex albedo](../../reports/checks/20261228T232217328096Z/console.log).
The exporter now groups surface colours over the original texture maps
and stores indexed flat swatches for the manual and other supplies.
This costs more surfaces. Shading, nail highlights, elbow creases and
skinned clothing still approximate the live shader. The optical stance
is sampled with the camera. It does not adapt to new ground or player
inputs. The game still owns depth protection.

[First comparison](../../reports/checks/20261229T073954357126Z/framing.jpg)
caught the wrong knee height. The next [stance check](../../reports/checks/20261229T074420087703Z/framing.jpg)
confirmed the Working setback, but the [standing dig](../../reports/checks/20261229T074114450722Z/view.jpg)
exposed an open waistband. [Motion preflight](../../reports/checks/20261229T074705406418Z/console.log)
blocked that version. The final [vest](../../reports/checks/20261229T074901848326Z/view.jpg)
follows the full belt-to-collar transform, including shear. Compare the
standing dig at 14.3 s with the crouch at 16.6 s. The first
[diagnostic](../../reports/checks/20261228T232132505852Z/console.log)
failed on a duplicate local name and was rerun after correcting it.

[Review](../../reports/checks/20261229T074901848326Z/run.json),
[stage](../../reports/checks/20261229T075036699751Z/run.json) and
[rebuild](../../reports/checks/20261229T075547612962Z/console.log) used isolated render
desktops. The independent captures produced the same 123,941,720 bytes.
The importer passed 630 optical transform comparisons and 4,131 body
joint comparisons across 51 takes. The 60 Hz replay contains 1,361 pairs across
16 first-person actions and 1,296 pairs across 15 third-person actions.
The largest wrist-origin error was below 0.001 mm. The fitted attachments
also matched to about 0.001 mm, with no slide difference at the reported
precision in 3,324 samples. These measurements cover the wrist and feed
tracks. They cannot establish identical pixels or the feel of live input.

The [first render](../../reports/checks/20261229T075403986578Z/console.log)
left a bucket water disc on the comparison actor during the manual cut.
The comparison releases the rehearsal's sample before changing equipment
and checks that it is hidden. No runtime or GLB change was needed.
The corrected replay took 49.36 seconds through paired readback with
a 398.3 MB peak in Godot, excluding the external encoder.

The two unchanged framing runs ([A](../../reports/checks/20261228T231856672910Z/console.log),
[B](../../reports/checks/20261228T231934227496Z/console.log)) each rendered
13 pairs in 5.01 and 4.98 s with 246.4 MB peak static memory in Godot.
The [16-pair stage review](../../reports/checks/20261229T075255125906Z/console.log) used 5.01 s and 274.5 MB. This includes readback,
with three extra pairs. Comparing just the original 13 JPEG pairs with
the corrected framing sheet and a four-pixel horizontal inset on each pane, mean absolute RGB error
fell from 1.390 to 0.559 on an 8-bit scale. It fell in all 13 pairs.
This includes the shared background and JPEG error.

Both H.264 movies decoded to the expected frame counts at 60 Hz
(1,883 first-person and 1,798 third-person frames). To compare motion,
crop the 1440 × 480 picture below the 56-pixel title, average down to
720 × 240, discard four columns at each side of each pane and compare
8-bit RGB values. Average each normal-speed action across its original
ticks, skipping cut holds. The mean across the 14 common first-person
actions fell from 1.662 to 0.532. The 15 third-person actions went from
0.913 to 0.357. All 29 decreased. The newer encodes have a larger bit
budget. Compression and the background affect these visual scores.
Use the geometry checks above for anatomical comparisons.

The unchanged 180-tick lab preflight described below still submitted
29,721 draws and 88,685,578 primitives. Review and stage used 166.09
and 185.03 million CPU cycles, 59.17 and 67.38 ms render CPU, 375.97
and 290.80 ms GPU and a 184.93 MB peak before export. They retained
one object and 5,080 and 520 bytes, respectively. The final rebuild measured 227.97 million
cycles, 87.87 ms render CPU, 569.56 ms GPU, 520 retained bytes and a
184.93 MB peak before export. The separate review and stage
offline authoring runs took 53.15 and 54.41 s through encoding and
peaked at 965.8 MB during verification. The asset now has 298 glTF
primitives across all meshes and extra recovery data. GPU timings vary
and transient allocation counts remain unknown. These results do not
qualify the file for gameplay, a commit or a push. Player review is open.

Reproduce the two movies with the protected command below. Add
`--review-staged` only to `--rig-source-framing` to test an unpublished
candidate. The following section records the earlier comparison.

### Live player and saved GLB in motion

[First person](../../reports/checks/20261228T231220797288Z/first-person.mp4) · [Third person](../../reports/checks/20261228T231220797288Z/third-person.mp4) · [Framing pairs](../../reports/checks/20261228T231133729224Z/framing.jpg) · [Measurements](../../reports/checks/20261228T231220797288Z/console.log)

**Earlier 101-clip comparison, 2026-12-29.** The yard mannequin on the left
runs its own body, hand, gesture and equipment code. The right side
loads the saved GLB directly and seeks its AnimationPlayer at 60 Hz
with constant tracks retained. The capture uses the same scene light,
view angle and action clock. It does not feed live joint transforms
to the saved actor. The first-person actor is oriented to match the
lab's optical frame. The GLB animates its own camera offsets. A
crouched foreground uses the corresponding standing optical track.

The first stroke repeats at half speed, then the comparison moves
through the diagonal pick, a miss, crouch, axe, shovel, unarmed actions,
hatchet, torch, hammer, bucket and manual. Each cut briefly holds the
first and last frame. The marker shows the prescribed contact tick.
These silent motion samples do not simulate damage, actual collisions,
particles or transactions. The frames and recordings are review
captures of existing TerraForest assets. See the [source credits](../../authoring/lab_survivor/README.md#recovery-and-verification).

The two panes are aligned at 60 source ticks per second. The
first-person comparison contains 1,149 pairs across 14 actions and
third person contains 1,296 pairs across 15 actions. Across these
2,445 pairs the largest sampled wrist origin discrepancy was under
0.001 mm. This measures joint positions only. It does not test finger
contact, mesh deformation, shader equivalence or input-driven transitions.
The saved pickaxe and axe keep the timing of the swing. Check the
supporting fingers on the crouched axe near 13 seconds. The GLB shows
a different grip silhouette there. The live downward view includes the
legs during the shovel dig. The foreground GLB omits them. Shading also
differs on the hand, trousers, boots and field manual. Resolve these
differences and repeat the comparison before considering migration.

Capture took 47.25 seconds with 119,696,667 bytes of paired JPEG data
in memory and a measured 361,217,291 byte peak in Godot during capture.
This includes readback and paired rendering and excludes the external
encoder. Use the separate gameplay measurements above for the preflight
baseline. These movies provide visual evidence only. Both the GLB and
the calibration runtime retained their original hashes. The player
has not reviewed these movies yet.

A [name conflict](../../reports/checks/20261228T230827485947Z/console.log)
stopped the first test. Reject the [early pairs](../../reports/checks/20261228T230938677096Z/framing.jpg)
because the exporter's skeleton follower changed live limb visibility
and the lab's vest fit was disabled. The corrected test bypasses the
exporter's sample collection, enables the fitted vest and keeps the
live mannequin visible throughout.

Reproduce from TerraForest using the existing GLB comparison allowance
and the protected runner. For the framing sheet substitute
`--rig-source-framing` for `--rig-source-motion`.

```powershell
py -3 -B tools/run_godot_check.py humanoid_rig --godot "$env:GODOT_EXE" --isolated-render --timeout 600 --require "HUMANOID failures=0" -- --rig-source-motion
```

### Previous 05B checkpoint

The construction hands had no skeleton or clips. The first fitted
snapshot retained 34 targets per hand and 20 animations. The following
comparisons document that earlier file and its borrowed equipment.

[Survivor and textured close-ups](../../reports/checks/20261228T222000129328Z/survivor.jpg)
show Idle, relaxed, shaft grip and fist in reading order.
[Paired hands](../../reports/checks/20261228T222000129328Z/hands.jpg)
show relaxed left and right, then closed left and right. Columns are
back, palm, thumb edge, little edge and fingertips. The narrow opening
in the closed hand receives the shaft.
[Tool attachment review](../../reports/checks/20261228T222000129328Z/tools.jpg)
shows Wide Grip, Diagonal, axe chop, shovel dig and shovel thrust from
top to bottom. Columns show standing ready, wind-up and contact, then
crouched recovery. The review attaches the actual lab models to the
imported ToolSocket. These are isolated Godot renders of original
TerraForest CC0-1.0 work by TerraForest contributors with OpenAI Codex.

[First-person reconstruction](../../reports/checks/20261228T222558102981Z/view.jpg)
uses the saved wrist meshes, texture inputs, finger weights and arm
transforms. Rows follow the same tool order. Columns show ready, the
fifth tick, contact and recovery. The supporting hand is close to the lower
edge on the pickaxe. The pose was preserved for a future handling study.
An earlier [reader review](../../reports/checks/20261228T222451164126Z/console.log)
stopped on a script type error. The rerun verified both open and closed
meshes and sliding positions before rendering. The final
[saved-file check](../../reports/checks/20261228T222710452411Z/console.log)
also compared the reconstructed fist, points, support, pinch and cradle
against the exact positions of their live targets. This repeated replay
took 180.68 million cycles, 72.34 ms render CPU and 415.94 ms GPU before
decoding, with the same draw and primitive counts. Offline peak with
the independent reader was 322,710,377 bytes.

The first [import](../../reports/checks/20261228T221333917707Z/console.log)
failed an index-based bind comparison. The check now resolves every
imported bind by name or bone, verifies its parent, rest and inverse
transform and requires all 56 deform joints. The first
[paired sheet](../../reports/checks/20261228T221819526992Z/hands.jpg)
had the yard floor behind the dorsal views and poor palm lighting.
The revised sheet shortens the far plane and adds fill. The revised
source also captures the left-hand pinch, support and cradle directly.

[Stage](../../reports/checks/20261228T222056430884Z/run.json) and
[reopened file](../../reports/checks/20261228T222222146733Z/run.json)
match the review SHA-256. The 3,087 source vertices per relaxed hand
matched the imported positions to within 0.000061 mm, including vertices
merged on import. The exact construction rebuild returned 47,094 triangles
and the original digest. The editable shaft morph interpolates the original
ring layout onto 05B. Inspect its web and fingertip contact on future edits.
Base PBR materials do not reproduce the live skin shader.

The unchanged [first](../../reports/checks/20261228T220616238450Z/console.log)
and [second](../../reports/checks/20261228T220651750014Z/console.log)
180-tick replays used 179.22 and 171.62 million cycles. The saved-file
run measured 189.35 million before its offline import. Render CPU totals
were 66.93, 62.57 and 71.08 ms. GPU totals were 356.63, 402.39 and
375.50 ms. All three drew 29,721 calls and 88,685,578 primitives with
matching travel and wrist traces. Setup retained 1,780,841 bytes each.
Gameplay peaks were 183,537,499, 184,088,732 and 184,090,208 bytes.
The offline check reached 314,549,129 bytes including the encoder pipe
buffers and both imports. Transient allocations remain unmeasured. Keep
the gameplay paths unchanged and this work local. Before replacing the
runtime source, compare actual equipped hand loading, memory, frame cost
and material parity in both views. The standalone checkpoint does not
resolve the player's pickaxe pose concern or select a winning stroke.

## Wide grip pickaxe

**Opt-in lab comparison, 2026-12-28.** The player found the load and
grip unconvincing on Diagonal. In the [standalone yard](../../addons/addon_character_calibration/infected/README.md#wide-grip-pickaxe)
click to resume, release the button and press F10 between swings to compare
Wide Grip with Diagonal. V switches view and Ctrl crouches. The dedicated
pickaxe presets now skip the axe preset's automatic F7 and start at stone.
The original Diagonal versus Original preset remains available separately.

[Watch both views at 60 fps with sound](../../reports/checks/20261228T195148528365Z/pickaxe-wide-grip.mp4).
Diagonal is on the left and Wide Grip on the right. Standing stone at
0 and 3 s, misses at 6 and 8.5 s, crouched stone at 11 and 13.5 s.
Each pair starts in first person. The side view uses the full body.
The boulder appears behind the head during the side-view miss.
[See the follow-through from the front](../../reports/checks/20261228T195532034962Z/pickaxe-follow-through.mp4)
in a separate 60 fps take (5f35f209 modified).
The same input and contact cues run on both sides. Audio plays once
from the right, with six swing cues and four impacts. Godot 4.7.2 Steam
60731026 modified, private Vulkan desktop. No retiming.

[Paired poses](../../reports/checks/20261228T194942965664Z/pick-wide.jpg)
show Diagonal above Wide Grip at each phase. [Grip close-ups](../../reports/checks/20261228T195123915649Z/wide-grip.jpg)
show the original hands and seven sampled instants from five angles
with and without the tool. Some axial views include the steel in front
of the palm. The overhead lift takes the head above the first-person frame.

The [grip](../../addons/addon_character_calibration/anatomy/haft.gd)
places the left palm at the flare and the right closer to the head.
In both views spacing starts at 30 cm (previously 16.3), opens to
34.6 cm, measures 31.8 cm on tick 34, closes to 13.3 cm at the strike
and returns to 30 cm. The [body](../../addons/addon_character_calibration/anatomy/pickaxe.gd)
turns from the hips, shifts onto the lead foot and yields at the knees.
The model, shaft length, contact ray, recovery window and sounds are unchanged.

The [first attempt](../../reports/checks/20261228T194314579794Z/console.log)
had a 227 mm elbow jump and a speed discontinuity on misses.
The [next pose](../../reports/checks/20261228T194541246810Z/pick-wide.jpg)
cropped most of the lower hand at rest. Bringing the shoulder forward
and lowering the elbow [exposed the grip](../../reports/checks/20261228T194808593796Z/pick-wide.jpg)
but bent the left wrist on the lift. The final heel roll reduced the
largest first-person elbow step to 35.2 mm. The left wrist on a
third-person miss still peaks at 77.3° and needs live review.

Run the [protected test](../../tests/pick_drive.gd) in TerraForest.

```powershell
py -3 -B tools/run_godot_check.py infected_civilian --godot "$env:GODOT_EXE" --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-surfaces-axe-wrist-diagonal-load
```

Append `-ref` for Diagonal, `-sheet` for paired poses, `-grip` for
hand views, `-film` for the two views or `-angle` for the alternate miss.
Eight strokes per run cover standing and crouched stone, free swing and A
in both views. The final checks exercise the startup choice and F10.
All versions matched hit and cue ticks. One strike on tick 47 took
30 stone or 42 health. Misses did no damage. The first-person point
steps into stone were 54, 62, 72, 83, 94, 105 and 116 mm per tick.
The previous last step was 229 mm. Six ticks after the mark Wide Grip
travelled 18 mm from contact on stone, 72 mm on A and 496 mm on a miss.

| Run (848 ticks, 424 render samples) | Tick cycles (millions) | Thread / elapsed ms | Render CPU / GPU ms | Draws / primitives | Retained / peak bytes |
|---|---:|---:|---:|---:|---:|
| [Diagonal 1](../../reports/checks/20261228T193156889344Z/console.log) | 1625 | 500 / 658 | 189 / 241 | 58656 / 178204250 | 795168 / 203615945 |
| [Diagonal 2](../../reports/checks/20261228T193955502550Z/console.log) | 1621 | 672 / 655 | 192 / 976 | 58656 / 178204250 | 795200 / 204413357 |
| [Wide Grip at capture](../../reports/checks/20261228T195109605621Z/console.log) | 1722 | 750 / 700 | 209 / 704 | 58770 / 178491922 | 795360 / 204873845 |
| [Diagonal preset](../../reports/checks/20261228T195408280556Z/console.log) | 1294 | 516 / 515 | 152 / 639 | 58656 / 178204250 | 792032 / 204946543 |
| [Wide Grip preset](../../reports/checks/20261228T195407541852Z/console.log) | 1234 | 484 / 489 | 148 / 701 | 58770 / 178491922 | 792064 / 204946511 |

The preset runs reproduced all eight point hashes for their respective
versions. Each run retained 14 additional objects. The last two runs
overlapped and timing varied. Draws and primitives increased and transient
allocations remain unmeasured. Keep the candidate local, uncommitted and
off in normal play pending player review and an isolated repeat with
allocation data and no cost regression. Some admissions stopped before
launch during independent Hollow Yew fixture updates. The protected
runner now measures that fixture separately at admission.

## Diagonal pickaxe

**Lab candidate, 2026-12-28.** The player found the current pick flat and
the up and down travel too small. The [yard preset](../../addons/addon_character_calibration/infected/README.md#diagonal-pickaxe)
starts paused at the stone with Diagonal selected. Click to resume.
Press F10 between swings to compare with Original, V for the actual
body and Ctrl to crouch. No world or default handling change.

[Watch both swings with sound](../../reports/checks/20261228T192613981631Z/pickaxe-diagonal.mp4).
Original on the left, Diagonal on the right. First-person stone at
full speed, half-speed replay at 2 s, miss at 6 s, crouch at 8 s,
then the side view standing and crouched at 10 and 12 s. Both sides
use the same input. Audio comes from the right side, with the original
pitch on replay. Godot 4.7.2 Steam, 60731026 modified, isolated Vulkan.
[Five views of each grip](../../reports/checks/20261228T192548981043Z/diagonal-grip.jpg)
show the fingers with and without the tool. The head obscures some
fingers end-on.

The [haft](../../addons/addon_character_calibration/anatomy/haft.gd)
banks the swing over the right shoulder and slides the upper hand
down earlier. The lower hand pulls across the body ahead of the point.
The [full body](../../addons/addon_character_calibration/anatomy/pickaxe.gd)
loads the rear leg, turns the chest and transfers weight over the lead
boot. Both hands follow the same rigid shaft. Only contact at the
original physics tick can award damage or resistance.

[Early tracking](../../reports/checks/20261228T191128314883Z/console.log)
caught a 266 mm elbow jump. The [first comparison](../../reports/checks/20261228T191324443957Z/pick-diagonal.jpg)
hid the point behind the handle. The [next pass](../../reports/checks/20261228T192304064555Z/pick-diagonal.jpg)
exposed it but put the fist too close to the eye. Revising the elbow
direction and timing of the slide addressed both. An early sheet check
failed to parse an untyped image. The first large sheet exceeded its
limit. The corrected test uses a smaller image within the same allowance.
The [filmed pass](../../reports/checks/20261228T192534412620Z/console.log)
still folded the right wrist to 92.9° on a high third-person hit.

Run the [protected check](../../tests/pick_drive.gd) from TerraForest.

```powershell
py -3 -B tools/run_godot_check.py infected_civilian --godot "$env:GODOT_EXE" --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-surfaces-axe-wrist-diagonal
```

Append `-original` for the reference, `-grip` for hand views, `-sheet`
for sampled phases or `-film` for the paired replay. Each measured run
covers 848 simulation ticks and 424 render samples in eight strokes.

The [final run](../../reports/checks/20261228T193156889344Z/console.log)
raises the head relative to the hands at high aim. The peak right wrist
angle on Zombie A is now 72.9°. The five filmed paths have identical
point hashes before and after this correction. The largest left elbow
step was 53.3 mm. Support hand rotation stayed below 29° per tick.
The measured first-person approach to stone changed from 19.6° to
57.6° off vertical in the camera plane, and from 4.4° to 38.0° in
the standing body plane. The last seven first-person point steps
were 62, 73, 87, 109, 141, 183 and 229 mm. Six ticks after the mark
the point was 25 mm from contact on stone, 78 mm on A and 639 mm on
a miss. The cue and damage ticks stayed the same in both views.
One hit on tick 47 removed 30 stone or 42 health. Misses did no damage.
Both grips remained seated and F10 switched both ways while idle.

| Run | Tick cycles (millions) | Thread / elapsed ms | Render CPU / GPU ms | Draws / primitives | Retained / peak bytes |
|---|---:|---:|---:|---:|---:|
| [Original 1](../../reports/checks/20261228T190446383877Z/console.log) | 1468 | 687.5 / 596.8 | 1202.2 / 919.9 | 58621 / 178070422 | 794976 / 196173782 |
| [Original 2](../../reports/checks/20261228T190932810873Z/console.log) | 1411 | 421.9 / 588.3 | 177.6 / 1055.6 | 58621 / 178070422 | 794944 / 196173782 |
| Diagonal | 1625 | 500.0 / 657.8 | 188.8 / 240.7 | 58656 / 178204250 | 795168 / 203615945 |

All runs retained 14 extra objects. Tick cycles, visible and shadow
draws combined, primitives and peak memory rose. Render times varied
widely. Temporary allocations remain unmeasured. Keep this opt-in and
uncommitted pending live comparison, profiling of the two arm solves
and a repeat showing no cost regression with allocation counts.
Separate capacity checks blocked some launches before Godot started.
Only the measured concurrent building and ranged work is counted
separately under the [approved limit](../../docs/DEVELOPMENT_RETENTION.md).

## Two-handed shovel

**Playtested lab checkpoint, 2026-12-28.** The player approved
`baseline/two-handed-shovel-lab-20261228` as a one-time exception for the
shovel checkpoint and tag push. During play the player saw incomplete
or misplaced debris while turning or moving. This is open at the checkpoint.

The previous slot 5 used a
one-handed swing. In the [first](../../reports/checks/20261228T175438755819Z/console.log)
and [second](../../reports/checks/20261228T175610283543Z/console.log)
reference runs the same aim hit thin air over the ground and scored
42 standing or 26 crouched on Zombie A. A shovel needs separate digging
and thrust paths while retaining the same contact decision in both views.

[Watch both views with sound](../../reports/checks/20261228T182054184474Z/shovel.mp4).
Godot 4.7.2 Steam, 1cea3134 modified. Left is the protected first-person
view. Right is a side camera on the actual third-person body. Standing
dig at 0 s, thrust at 4.6 s, crouched dig at 7 s, thrust at 11.6 s.
[Paired grips](../../reports/checks/20261228T181228586006Z/shovel-grips.jpg)
show both source hands, rest and six fitted poses viewed from five angles.
The D crossbar sits inside the right fist and the left hand slides on the
shaft. The blade obscures part of the near hand in some axial views.

Run the [standalone preset](../../addons/addon_character_calibration/infected/README.md#two-handed-shovel).
The [motion](../../addons/addon_character_calibration/anatomy/spade.gd)
seats both palms on the existing model, presses through the surface,
levers a load up and tips it to the right. The [soil patch](../../addons/addon_character_calibration/anatomy/soil_bed.gd)
lowers its triangles locally, releases clods from the bowl and plays
entry, scrape and spill sounds. The aim at press selects the approach.
The live aim at contact selects what it strikes. The thrust omits the
downward blade sweep. The lab uses the usual hit feedback and vocals.

The [initial pair](../../reports/checks/20261228T180316289434Z/spade.jpg)
left the standing second cut 155 mm high. A [rejected take](../../reports/checks/20261228T180521432138Z/spade.jpg)
changed the start distance and produced two unexpected head hits as the
actor closed. The right wrist also folded by over 150°. The
[next pass](../../reports/checks/20261228T180851580928Z/spade.jpg)
still bent to 111° on the low pry. The [revised pass](../../reports/checks/20261228T181221031056Z/spade.jpg)
reduced that bend and seated the soil in the protected view. The movie
includes a further draw back of the thrust and adjusted crouch reach.

The [first movie](../../reports/checks/20261228T181527946848Z/shovel.mp4)
still had the rack's pitched blade. At the player's request the lab now
refits the steel locally on equip and restores the original on release.
The [profile and face comparison](../../reports/checks/20261228T181958507552Z/shovel-head.jpg)
shows the centreline through the D-grip, ferrule and tip. The foremost
vertex moved from 139.5 mm off-axis to 0.99 mm. The bowl keeps its
transverse curve. The initial head capture failed to parse a camera
expression. After correcting that test, [the first profile](../../reports/checks/20261228T181853289367Z/shovel-head.jpg)
showed a gap at the underside rib. The final version seats the rib.

The [updated check](../../reports/checks/20261228T181941754784Z/console.log)
recorded two scoops on ticks 59 and 179 per work lane. Each thrust
landed on tick 46 and took 26 HP with one vocal reaction. Both grip
errors stayed under 0.002 mm. Left and right wrist peaks were 54.8°
and 69.4° or less. Planted feet and the waist stayed joined. The
[miss and switch check](../../reports/checks/20261228T181520565420Z/console.log)
covered four misses, interruption, re-equipping and soil reset before
the mesh refit. The head and movie checks run on an isolated desktop.

| Same input over 1,680 ticks and 420 sampled draws | Reference 1 | Reference 2 | Straight shovel |
|---|---:|---:|---:|
| Tick CPU (ms) | 1,156 | 1,031 | 1,688 |
| Render CPU / GPU (ms) | 152 / 1,184 | 141 / 1,484 | 203 / 813 |
| Draw calls / primitives (millions) | 50,103 / 168.81 | 50,103 / 168.81 | 52,157 / 177.46 |
| Retained bytes / object delta | 689,270 / 13 | 689,270 / 13 | 706,034 / 11 |
| Peak bytes | 193,100,690 | 193,450,174 | 194,357,862 |

The yard now renders active dirt and resolves eight additional contacts.
Concurrent building checks and the change from 94398225 to 1cea3134
for separate water work limit timing comparisons. CPU and draw work
increased and temporary allocations remain unmeasured. Keep the trial
disabled by default. Recheck equip, moving debris, repeated soil mesh
updates, off-centre attacks, live travel and switches in isolation.
Require player review and stable cost evidence before promotion.

From TerraForest with GODOT_EXE set, use the protected check below.
Append `-ref`, `-guards`, `-grip`, `-sheet`, `-head` or `-film` to the last
argument for each comparison, subject to report admission.

```powershell
py -3 -B tools/run_godot_check.py infected_civilian --godot "$env:GODOT_EXE" --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-surfaces-axe-spade
```

### Moving shovel debris

**Local lab correction, 2026-12-28.** The published checkpoint
`c255cabf` predates the fix. Start a successful dig, then sidestep,
turn or raise the view as the blade lifts. Repeat crouched and in both
camera views. Changing aim *before* contact can still cause a real miss.

Physics sampled the tool before the grips were fitted for the next
frame. Walking could therefore emit dirt from the walking pose.
The throw also used the heading at contact, 0.87 seconds before
release, and a 0.45 second timer cut off high throws. The yard now
releases dirt once after the grips are fitted, using the rendered bowl
and current right direction. Airborne clods keep their world path
and fade near the slab. The low spray at contact is still brief.

Append `-guards` to the command above. The [test](../../tests/shovel_study.gd)
covers standing still, walking, turning, looking up and crouch-walking
through a turn in each view. [Baseline 1](../../reports/checks/20261228T183832209072Z/console.log)
and [baseline 2](../../reports/checks/20261228T183934335991Z/console.log)
both measured up to 997 mm of separation, 73.49° of direction error
and 171 of 190 clods disappearing with more than 122 mm of clearance
on the prior tick. [Trial 1](../../reports/checks/20261228T184056667867Z/console.log)
and [trial 2](../../reports/checks/20261228T184253420411Z/console.log)
measured 0 mm, under 0.001° and zero early losses. All ten releases
occurred on tick 87. Four deliberate misses and four switches passed.
The [contact rerun](../../reports/checks/20261228T184410958788Z/console.log)
kept eight digs on ticks 59 and 179, four thrusts on tick 46 and all
four hurt cues across both stances and views. It recorded 1,516 ms
of tick CPU, 208 / 900 ms render CPU / GPU, 52,168 draws, 177,501,700
primitives, 706,034 retained bytes, 11 extra objects and a peak of
195,507,343 bytes.

| 1,680 ticks and 420 sampled draws | Baseline 1 | Baseline 2 | Trial 1 | Trial 2 |
|---|---:|---:|---:|---:|
| Visible clod updates | 4,849 | 4,849 | 6,503 | 6,503 |
| Tick CPU (ms) | 1,734 | 1,359 | 1,203 | 1,500 |
| Tick cycles (millions) | 3,624 | 3,467 | 3,191 | 3,176 |
| Render CPU / GPU (ms) | 177 / 961 | 171 / 1,113 | 165 / 1,031 | 174 / 1,108 |
| Draw calls | 68,189 | 68,178 | 68,177 | 68,178 |
| Primitives | 229,340,882 | 229,301,416 | 229,359,882 | 229,361,250 |
| Peak bytes | 195,496,158 | 195,496,158 | 195,507,387 | 195,507,371 |

All runs retained 110,488 bytes with an object delta of −1. The longer
flights draw more geometry. The trial reuses launch velocities and spin
bases. Tick cycles fell, but timing varied, peak memory rose slightly
and transient allocations remain unmeasured. Keep this uncommitted in
the opt-in lab. Recheck live turns at variable frame intervals, draw
work and allocation churn before promotion.

### Soil picked up mid-swing

**Playtest follow-up, 2026-12-28.** The player still saw loads vanish
while continually turning and moving. The first five movement cases
above always began with the shovel pointed at soil. To reproduce the
remaining issue, begin a thrust beyond the bed, strafe and steer down
onto the bed before contact. Also hold attack through one successful
dig, aim away during recovery and steer back during the next thrust.

The surface at impact correctly changed and the shovel removed soil.
The initial aim still selected the shorter recovery. The load disappeared
from the blade after 43 ticks (0.72 s), before release
at 0.87 s. Flight changes alone could never recover that load.

The expanded `-guards` check uses the character's look input with
lateral movement, a held repeat, and a crouched walk looking steeply
down in both views. [Reproduction 1](../../reports/checks/20261228T185047743962Z/console.log)
and [reproduction 2](../../reports/checks/20261228T185218705677Z/console.log)
each lost four visible loads after 18 cuts. The correction retains
the original approach and contact mark and gives any confirmed soil
cut the existing 84-tick scoop recovery. A miss cannot load the blade.
The [local correction](../../reports/checks/20261228T185349381835Z/console.log)
released all 18 loads with no dropped loads or early losses among
342 clods. On both cameras the two redirected strikes made contact
on ticks 22 and 142 and released on ticks 74 and 194 respectively
(zero-based). The test includes four deliberate misses and four switches.

| 2,928 ticks and 732 sampled draws | Reproduction 1 | Reproduction 2 | Trial |
|---|---:|---:|---:|
| Visible clod updates | 8,776 | 8,776 | 11,468 |
| Tick CPU (ms) / cycles (millions) | 1,938 / 5,533 | 2,438 / 5,994 | 2,250 / 6,330 |
| Render CPU / GPU (ms) | 308 / 1,724 | 287 / 1,831 | 309 / 1,473 |
| Draw calls / primitives | 114,742 / 387,544,340 | 114,752 / 387,582,438 | 114,744 / 387,483,876 |
| Retained bytes / object delta | 110,268 / −2 | 112,396 / −1 | 110,268 / −2 |
| Peak bytes | 195,507,371 | 195,507,371 | 195,503,843 |

The [standard contact check](../../reports/checks/20261228T185526364311Z/console.log)
retained eight ordinary digs, four 26 HP thrusts and four hurt cues
at the original marks standing and crouched in both views. Over 1,680
ticks it recorded 1,438 ms tick CPU, 243 / 847 ms render CPU / GPU,
52,179 draws, 177,541,890 primitives, 706,066 retained bytes, 11 extra
objects and 195,503,831 peak bytes.

The corrected case completed four extra throws and used more CPU
cycles. Transient allocations remain unmeasured. Keep the fix local
and opt-in pending another live playtest and isolated cost review.

## Two-handed grips

**Playtested lab checkpoint, 2026-12-28.** The player approved
`baseline/two-handed-grips-lab-20261228` under a one-time exception for
the opt-in grip changes. The exception covers this tag and its push only.
At 97d2f571, swing the pickaxe at stone and the long axe at timber,
then miss with each. The supporting hand stayed on the shaft while its
wrist folded sharply on the descent and follow-through. The old attachment
test missed this. The [new test](../../tests/pick_drive.gd) follows each
wrist axis relative to its own forearm through every tick.

[Watch the paired replay with sound](../../reports/checks/20261228T172157570631Z/two-handed-grips.mp4).
B Grounded, 97d2f571 modified, isolated yard. The left panel uses the
checkpoint grip and the right uses the trial. Pickaxe starts at 0 s, axe
at 12 s. Each sequence shows a live eye-view strike, half-speed contact
and miss, then a real-time third-person grip. Close-ups track the lower
socket in a studio with both hands, sleeves and tool posed from the
actual draws. The replay uses the yard sound events once per pair at
their original pitch, timed to the displayed action.

The [supporting hand](../../addons/addon_character_calibration/anatomy/haft.gd)
feeds the existing slide, braces and loosens during recovery. The
[arm fit](../../addons/addon_character_calibration/anatomy/pickaxe.gd)
keeps the previous reach correction, then rotates the lower wrist about
the handle within arm reach. The elbow follows that hand. A missed cut
gets additional roll. The full body uses its own elbow direction.

| Peak left wrist angle | First person before / trial | Third person before / trial |
|---|---:|---:|
| Pickaxe on stone | 58.7° / 42.8° | 90.8° / 58.3° |
| Pickaxe miss | 63.9° / 44.9° | 110.6° / 58.3° |
| Axe on wood | 90.7° / 47.1° | 127.6° / 52.7° |
| Axe miss | 90.7° / 62.6° | 115.6° / 52.7° |

Across 912 ticks the [reference](../../reports/checks/20261228T172003095942Z/console.log)
and [trial](../../reports/checks/20261228T172042858290Z/console.log)
matched all eight trajectory hashes (tool, right wrist position and eye
position), cue times, resistance and right wrist peaks. Lower socket
error stayed below 0.002 mm. [Pickaxe](../../reports/checks/20261228T172312262760Z/console.log)
kept its acceleration, stone stop and Zombie A hit. [Axe](../../reports/checks/20261228T172340708540Z/console.log)
kept all 12 standing and crouched contacts and four vocal responses.
The [stance and switch test](../../reports/checks/20261228T172436888386Z/console.log)
matched all ten actions across 1808 ticks while crouching and aiming down.

The [pickaxe](../../reports/checks/20261228T172238934283Z/wrist-pick.jpg)
and [axe](../../reports/checks/20261228T172238934283Z/wrist-axe.jpg)
sheets compare both sides at equal scale, from back, palm, thumb,
little edge and tips. Unbent source and empty rest come first, then six
grips with the object hidden and shown. The tool can obscure finger
contact in the end views. The source profile, mirror and seam checks
passed. The [first angle](../../reports/checks/20261228T171746801620Z/wrist-preview.jpg)
hid the third-person hand behind a sleeve. The initial [release](../../reports/checks/20261228T171547452945Z/console.log)
also peaked at 66.8° on the axe miss. The [revised release](../../reports/checks/20261228T171931243411Z/wrist-preview.jpg)
starts earlier. The movie restores both sleeves with a closer angle.
See [capture hashes](images/manifest.json) and [source notes](../../addons/addon_character_calibration/PROVENANCE.md).
The first [script parse](../../reports/checks/20261228T171532129293Z/console.log)
and [preview indexing](../../reports/checks/20261228T171725994453Z/console.log)
failures preceded the passing runs.

Run `py -3 -B tools/run_godot_check.py infected_civilian --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-surfaces-axe-wrist`.
Append `-ref` for the old grip, `-pick`, `-chop` or `-guards` for
gameplay, `-sheet` for paired grips, `-preview` for frames and `-film` for
the comparison. To play, add `--wrist-study` to the [lab command](../../addons/addon_character_calibration/infected/README.md#two-handed-axe).
Omit that switch for the checkpoint.

| 912 ticks, 304 measured draws | Mcycles | Thread / elapsed ms | Render CPU / GPU ms | Calls / primitives | Retained bytes / net objects | Static peak bytes |
|---|---:|---:|---:|---:|---:|---:|
| [Unchanged 1](../../reports/checks/20261228T171153861914Z/console.log) | 1139 | 500 / 452 | 102 / 817 | 48219 / 136416668 | 1068445 / 11 | 191364583 |
| [Unchanged 2](../../reports/checks/20261228T171228354873Z/console.log) | 1383 | 438 / 548 | 124 / 795 | 48219 / 136416668 | 1068381 / 11 | 191364599 |
| Reference without geometry trace | 1225 | 422 / 489 | 111 / 771 | 48219 / 136416668 | 1033753 / 11 | 192610028 |
| Revised without geometry trace | 1307 | 563 / 519 | 112 / 1106 | 48209 / 136374188 | 1033785 / 11 | 192610012 |

The [isolated sample and fit loop](../../reports/checks/20261228T172426568055Z/console.log)
alternated two warmed references, trial, reference and trial. Per 2688
pick poses it took 12.7–13.6 ms before and 15.3–16.3 ms after.
Per 2880 axe poses it took 17.0–17.4 ms before and 20.4–27.1 ms after.
All batches retained zero bytes and objects at a 192942171 byte static
peak. That run overlapped other validation, so exclude its viewport
timing from the table. The additional grip work, variable GPU cost and
unknown transient allocations still block wider use. Keep the grip opt-in.
Profile the second wrist transform and repeat on an idle machine.
Review the axe miss and the unchanged leading wrist, especially in
third person, before considering either grip finished.

## Two-handed axe

**Open for playtest, 2026-12-28.** The player approved a one-time
lab-only checkpoint and push with the performance questions below
still open. They reported left-hand distortion while swinging both
the axe and pickaxe. A small grip error proves attachment to the shaft.
Check the wrist angle and the forearm silhouette separately throughout
each swing before accepting the support hand.

In the original material-contact
yard, select B Grounded and the sliding axe with F7. Switch to V before
swinging. The two-handed tool unmounted. The generic third-person action
hit ten ticks earlier and counted a standing chest blow as a headshot.
The [first replay](../../reports/checks/20261228T165244201979Z/axe-views.mp4)
fixed the timing but lost both hands on the lift.

Use the [standalone trial](../../addons/addon_character_calibration/infected/README.md#two-handed-axe).
The [paired replay with sound](../../reports/checks/20261228T165614217888Z/axe-views.mp4)
shows timber and Zombie A standing, then the same sequence crouched.
First person is on the left. The right uses the third-person body
from the side and cuts to the playable chase camera for the second
chop. Both views replay the same inputs. Audio follows the first pass.

The [yard](../../addons/addon_character_calibration/anatomy/yard_study.gd)
keeps the same axe on V and enables F7 from the chase view. The
[grips](../../addons/addon_character_calibration/anatomy/haft.gd)
and [body](../../addons/addon_character_calibration/anatomy/pickaxe.gd)
share a 40-tick drive and 50-tick recovery. A predicted target shapes
the third-person arc. The live ray and Zombie A contact check at the
physics mark retain authority. The chest check uses the same under-jaw
exclusion as first person. Movement during the swing can change the
actual contact. A target at maximum gameplay reach can also be beyond
the physical blade. Check moving targets, slopes, obstructions, close
and distant strikes, and repeated camera and equipment changes in play.

Run `py -3 -B tools/run_godot_check.py infected_civilian --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-surfaces-axe`
with the configured Godot executable. Use `-base` twice, then no suffix.
The [test](../../tests/pick_drive.gd) runs 1,680 measured physics ticks
and 420 render samples. Each camera landed two 30-point chops per post
and one 26-point torso hit per opponent. Both stances produced the same
ticks and vocal reactions. Grip error stayed below 0.003 mm. The tested
third-person cuts reached the logged contact points within 1 mm.
First person checks the projected edge against the sight line.

| Private check | Mcycles | Thread / elapsed ms | Render CPU / GPU ms | Calls / primitives | Retained bytes / net objects | Static peak bytes |
|---|---:|---:|---:|---:|---:|---:|
| [Control 1](../../reports/checks/20261228T164119208466Z/console.log) | 2,165 | 703 / 864 | 137 / 1,331 | 52,999 / 159,603,866 | 756,652 / 11 | 200,378,559 |
| [Control 2](../../reports/checks/20261228T164455135043Z/console.log) | 2,658 | 1,266 / 1,078 | 168 / 1,039 | 52,999 / 159,603,866 | 756,548 / 11 | 188,094,648 |
| [Earlier lift](../../reports/checks/20261228T165346129024Z/console.log) | 2,140 | 875 / 851 | 125 / 1,484 | 53,436 / 159,982,368 | 765,244 / 11 | 190,394,744 |
| [Revised lift](../../reports/checks/20261228T165707672136Z/console.log) | 2,286 | 859 / 907 | 136 / 1,082 | 53,501 / 160,187,332 | 765,232 / 11 | 190,634,420 |

Render work and retained memory increased with the visible axe, changed
poses and different hit results. The final timings overlap baseline
noise. Separate mesh and reaction costs at matching poses and measure
transient allocations before promotion. Keep the trial opt-in.

The [first sheet request](../../reports/checks/20261228T164609474937Z/run.json)
stopped at storage admission. The [first run](../../reports/checks/20261228T164729192796Z/console.log)
failed crouched head clearance at 124 mm. After correcting the lean
and shaft angle, the [paired views](../../reports/checks/20261228T164902391618Z/axe-views.jpg)
cleared 209 mm in third person. The [five-angle grip review](../../reports/checks/20261228T165110729792Z/axe-grip.jpg)
shows each hand at matched scale, bare and on the handle. The first
[framing revision](../../reports/checks/20261228T165523453164Z/axe-lift.jpg)
still placed the lower socket outside the image for five ticks. The
[revised lift](../../reports/checks/20261228T165552436404Z/axe-lift.jpg)
keeps it visible through all 53 samples. The [switch and posture check](../../reports/checks/20261228T165802082576Z/console.log)
cancelled a swing on V, restored the hatchet on F7 and matched the
camera-relative poses of all ten actions across 1,808 ticks. Use `-sheet`, `-grip`,
`-framing`, `-guards` and `-film` for those checks and the replay.
See the [source notes](../../addons/addon_character_calibration/PROVENANCE.md).

## Camera-relative hands

**Local lab check, 2026-12-28.** Crouch and aim at the floor during a
miss. The previous left wrist could fold as the elbows braced against
the crouched shoulders. The two-handed tool also steered around the
knees during recovery. The floor is an air result in this encounter.
Depth protection alone cannot change a wrist pose.

Start the [Working trial](../../addons/addon_character_calibration/infected/README.md#working-crouch-and-pickaxe)
with `-- --zombie-a --grounded-voice --material-contact --body-study --single-pass-arms`.
Click to resume. Hold Ctrl and aim down, swing, stand during recovery
and try V between swings. Omit `--single-pass-arms` to check the split
camera. Omitting `--body-study` restores the previous yard.

The [arm solve](../../addons/addon_character_calibration/mannequin.gd)
uses a shared standing reference in camera space. The left hand follows
the solved right grip there. Shoulder bracing, lap clearance and vertical
turn lag no longer change the authored hand motion in this trial. Both
[unarmed handling](../../addons/addon_character_calibration/anatomy/unarmed_study.gd)
and the [straight punch](../../addons/addon_character_calibration/anatomy/right_straight.gd)
use the same reference. The view moves with the stance. The vest, foot
placement, traversal, damage rays and third-person posing stay in body
or world space. Keep horizontal sway, breathing and impact recoil.

The [paired frames](../../reports/checks/20261228T162316817828Z/hand-poses.jpg)
compare level and crouched downward views at matching times. Left pairs
show the pick through recovery. Right pairs show punch, hatchet, axe
and shovel. The tool can cross the leg silhouette as it swings. Screen
overlap must never pull the wrist out of its pose.

Run `py -3 -B tools/run_godot_check.py infected_civilian --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-surfaces-hands`
with the configured Godot executable. Use suffix `-base` twice, then no
suffix for the corrected solve. The [test](../../tests/pick_drive.gd)
replays 1,808 ticks across punch, pick, hatchet, axe, hammer, assembly,
shovel, torch, shove and bucket. It compares the final camera-relative
arm, hand and item transforms plus the hand shader rotations. The second
pass blends crouch and aim to 86° down, then returns. The greatest
pickaxe attachment displacement fell from 350.6 mm to below 0.003 mm.
Use `-sheet` for the visual check. Exclude image capture from timing.

| Private run | Mcycles | Thread / elapsed ms | Render CPU / GPU ms | Calls / primitives | Retained bytes / net objects | Static peak bytes |
|---|---:|---:|---:|---:|---:|---:|
| [Control 1](../../reports/checks/20261228T161712178382Z/console.log) | 2,444 | 922 / 966 | 116 / 814 | 52,592 / 164,702,176 | 2,131,958 / 53 | 215,890,199 |
| [Control 2](../../reports/checks/20261228T162053223947Z/console.log) | 2,738 | 1,141 / 1,116 | 128 / 904 | 52,592 / 164,702,176 | 2,131,990 / 53 | 216,086,960 |
| [Trial](../../reports/checks/20261228T162201639853Z/console.log) | 2,800 | 1,219 / 1,117 | 128 / 955 | 52,583 / 164,685,644 | 2,131,942 / 53 | 216,111,859 |
| [Repeat](../../reports/checks/20261228T162617676816Z/console.log) | 2,612 | 1,063 / 1,041 | 119 / 1,091 | 52,583 / 164,685,644 | 2,131,962 / 53 | 216,111,859 |

Both corrected runs reduced the number of submitted primitives slightly.
GPU time rose above both controls. CPU measurements varied and net object
counts do not establish transient allocations. Recheck the changed screen
coverage and shadow work at fixed GPU clocks before normal use.

The [contact run](../../reports/checks/20261228T162411800590Z/console.log)
uses suffix `-contact`. It checks 32 strokes against air, stone, wood
and Zombie A, including damage, surface audio timing, blood bursts,
vocal reactions and recovery. The [view-switch check](../../reports/checks/20261228T162532143077Z/console.log)
uses suffix `-third`. Its third-person contact, grip, boot and clearance
measurements match the earlier [single-pass run](../../reports/checks/20261228T153434343946Z/console.log)
on all three paths. The player approved a one-time snapshot and push
of this standalone lab and its dependencies on 2026-12-28. This supersedes
the earlier commit holds below for the included lab work only. World
activation stays unchanged. Live review, matched render timing, temporary
allocation measurement and tests of supplies and other hosts remain open.
See [provenance](../../addons/addon_character_calibration/PROVENANCE.md).

## Working crouch and pickaxe

**Local study, 2026-12-28.** The original yard already protected hands and
tools from the trousers with a depth adjustment. The earlier side camera
showed the first-person pose. Switching to V revealed a separate problem.
The third-person action used a generic swing, with the left grip point up
to 751 mm from the shaft axis. Its contact came 13 physics ticks late
and the point missed the two granite targets by 393 and 450 mm.

Use the [standalone trial](../../addons/addon_character_calibration/infected/README.md#working-crouch-and-pickaxe).
The [motion comparison](../../reports/checks/20261228T153907827904Z/pick-views.mp4)
shows the downward free stroke at 0 s, two granite hits at 4 s and a
steeper hit through the chase camera at 8 s. The right side uses the V
pose throughout. The first two segments observe it from the side.
Both columns replay identical inputs independently. Audio comes from the
first playthrough. [Paired frames](../../reports/checks/20261228T154010166321Z/pick-views.jpg)
show rest, lift and contact. Review remains open.

The [yard](../../addons/addon_character_calibration/anatomy/yard_study.gd)
borrows the [arm camera](../../addons/player_runtime/first_person_view.gd).
The [stance](../../addons/addon_character_calibration/anatomy/crouch.gd)
shares foot spacing with a setback in the eye view. The [pickaxe](../../addons/addon_character_calibration/anatomy/pickaxe.gd)
shifts weight over the boots, bends both knees, turns the shoulders and
solves the elbows to the existing [sliding grips](../../reports/checks/20261228T114119121880Z/hands-haft.jpg).
The [handle](../../addons/addon_character_calibration/anatomy/haft.gd)
keeps both seats on the same tool. The initial ray shapes the third-person
arc. The regular physics ray resolves damage once at contact. Changing aim
or moving during the swing can still separate these points. First-person
reach is a visual projection and its mesh tip stays closer to the eye.

The [scripted comparison](../../tests/pick_drive.gd) uses
`py -3 -B tools/run_godot_check.py infected_civilian --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-surfaces-body`
with the configured Godot executable. Append `-base` for the original,
`-depth` for the new body with one pass, `-sheet` or `-depth-sheet` for
the poses and `-film` for the paired replay. Require the six BODY lane
lines and private desktop receipt. Each timing run samples 1,440 ticks
at 60 Hz and 360 draws at 720 × 480. The extra pass renders on the
180 first-person samples. Exclude captures and encoding from comparisons.

Both views hit on ticks 67 and 172 in the repeated strike. The single low
hit landed on tick 67. Sample health finished at 60, 0 and 30 in both
views. Maximum third-person point error was 7.5 mm rounded up, boot
drift was zero, and both palm sockets stayed within 0.01 mm of their
moving seats. The torso root stayed at the belt and the collar stayed
470 mm from it. The free tip cleared the floor by 23 mm. The shaft came
no closer than 155 mm to the head marker. These are marker checks,
with no guarantee of clearance between every cloth or finger surface.

Earlier evidence stays available for review. Admission blocked
151359086614Z and 151549472210Z before launch. The first baseline
151741472234Z reset before recovery finished. Both corrected controls
allow time for the longest action. The [first side view](../../reports/checks/20261228T152426479396Z/pick-views.jpg)
folded the rear knee too far. The [second](../../reports/checks/20261228T152714613259Z/pick-views.jpg)
left too little room for the handle on a steep miss. Moving the stroke
forward exposed [12 mm of floor penetration](../../reports/checks/20261228T152850405658Z/console.log).
The final free arc starts higher. Exclude 153336231274Z, which ran the
default civilian suite before the depth control dispatch was corrected.
See [provenance](../../addons/addon_character_calibration/PROVENANCE.md).

### Cost of the two camera paths

| Private run | Thread Mcycles | CPU / elapsed ms | Render CPU / GPU ms | Draws / primitives | Retained bytes / net objects | Static peak bytes |
|---|---:|---:|---:|---:|---:|---:|
| [Original 1](../../reports/checks/20261228T151840484998Z/console.log) | 2,056 | 875 / 833 | 136 / 974 | 55,873 / 173,900,906 | 721,351 / 5 | 215,595,862 |
| [Original 2](../../reports/checks/20261228T151937200781Z/console.log) | 2,047 | 844 / 811 | 137 / 914 | 55,873 / 173,900,906 | 721,351 / 5 | 215,595,846 |
| [New body with depth](../../reports/checks/20261228T153434343946Z/console.log) | 1,942 | 813 / 780 | 129 / 883 | 55,677 / 173,270,374 | 285,543 / 5 | 215,826,487 |
| [New body with arm camera](../../reports/checks/20261228T153817924241Z/console.log) | 2,012 | 734 / 800 | 168 / 1,047 | 64,737 / 201,422,464 | 312,743 / 6 | 216,395,752 |

Render totals add both viewports. The separate pass alone recorded
48.8 ms render CPU, 173.3 ms GPU and 9,960 calls in 180 samples. Thread
time covers the scripted physics and presentation sections, excluding
pre-draw synchronization. It has coarse granularity. Peak memory is
process-wide. Temporary allocations remain unmeasured. The second camera
cost more render work here. Keep this study opt-in and uncommitted.

The [single-pass sheet](../../reports/checks/20261228T153524473019Z/pick-views.jpg)
shows the same planted stance, hand clearance and third-person action.
The [initial arm camera](../../reports/checks/20261228T153149055822Z/pick-views.jpg)
lost the arm and tool shadows on the floor in the
[first replay](../../reports/checks/20261228T153104882882Z/pick-views.mp4).
All six third-person frames matched the depth control outside the captions.
The [repeat timing](../../reports/checks/20261228T153615084649Z/console.log)
also predates the shadow fix. The revised pass uses
shadow-only instances on the body layer while the eye camera is active.
Recheck playability, moving aim and allocation traces before promotion.

## First-person crouch comparison

**Local trial, 2026-12-28.** The previous vest fit still left both knees
13 mm higher than the belt, with the thighs almost horizontal and the
boots level with each other. See the [original downward view](../../reports/checks/20261228T143212704514Z/crouch-look-down.jpg).

Start the standalone calibration yard with
`-- --zombie-a --grounded-voice --material-contact`. Use the fitted
survivor, hold Ctrl and look down. Cycle F9 between swings. Leaving
the encounter restores Original. Keep the rig and world selection as-is.

| F9 choice | Hip height | Left / right thigh angle below horizontal | Stance |
|---|---:|---:|---|
| Original | 515 mm | −1.7° / −1.7° | Feet side by side |
| A Tactical | 610 mm | 9.2° / 18.0° | Higher hips, staggered boots, forward lean |
| B Natural squat | 460 mm | −2.1° / −2.1° | Wide knees, both soles down |
| C Survivor | 561 mm | 4.0° / 24.6° | Weight left, right knee down, heel lifted |

Compare [pickaxe](../../reports/checks/20261228T145157189582Z/crouch-pickaxe.jpg)
and [two-handed axe](../../reports/checks/20261228T145235209137Z/crouch-axe.jpg).
Each sheet pairs the 86° downward view with the same live mesh from
the side at rest, lift and strike. The observer temporarily reveals
the head and eyes. No simulation step separates the cameras. The
screenshots stop at the strike. The later return correction begins
after it. The comparison swings are misses, so the blade does not
bind in a target. Separate runs check recoil on actual contacts.

The [revised 18-second replay](../../reports/checks/20261228T145751612372Z/crouch-poses.mp4)
shows both cameras at 30 Hz. A starts at 0 s, B at 6 s and C at 12 s.
Each pickaxe swing lasts three seconds including rest and recovery,
then the axe gets the same interval. At full downward aim the blade
still passes close to the leading boot in A and C. Review that crossing
and the elbow against the knee from both sides before choosing a stance.

The [stance data](../../addons/addon_character_calibration/anatomy/crouch.gd)
blends into the regular stride and stair plants. The
[fitted body](../../addons/addon_character_calibration/mannequin.gd)
solves each knee from its own boot and hip, keeps the vest anchored and
braces both elbows from the shoulders at steep pitch. The first
[pickaxe review](../../reports/checks/20261228T144600963141Z/crouch-pickaxe.jpg)
put the elbows behind the shoulders. The [first replay](../../reports/checks/20261228T145400982919Z/crouch-poses.mp4)
then revealed the shaft passing through the lap after a miss.
The [return controls](../../addons/addon_character_calibration/anatomy/haft.gd)
now turn the tool forward when crouched and looking down. They change
neither the model nor the contact time, ray, damage, sound or grip seats.

Run `py -3 -B tools/run_godot_check.py infected_civilian --godot <exe> --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-surfaces-crouch-poses`
from TerraForest. Append `-base` for the control, `-pick` or `-axe`
for a sheet and `-film` for paired motion. Storage admission stopped
144047010413Z, 144437491904Z, 144726102453Z, 145314989757Z and
145710571882Z before launch. The [separate accounting](../../docs/DEVELOPMENT_RETENTION.md#player-views-and-h01)
keeps every attempt inside the same 10 MiB study.

### Matched stationary swings

The [test](../../tests/pick_drive.gd) measures 1,080 ticks, six swings
and 270 viewport samples without image readbacks in the cost pass.
All rows submitted 51,435 draws and 155,540,520 primitives. Each retained
ten objects. Times are totals in ms and memory columns are bytes. IDs
are from 20261228 under `reports/checks`.

| Pass | Thread cycles M | CPU | Elapsed | Render CPU | GPU | Retained | Peak |
|---|---:|---:|---:|---:|---:|---:|---:|
| Original 144323601124Z | 1437.8 | 531.25 | 579.48 | 129.56 | 702.51 | 421992 | 215342578 |
| Original 144520558106Z | 1389.3 | 515.63 | 551.57 | 116.47 | 621.90 | 421992 | 215342530 |
| Before return correction 145456214846Z | 1809.9 | 734.38 | 716.52 | 122.17 | 610.11 | 423052 | 215554190 |
| Revised 145837234574Z | 1707.2 | 640.63 | 680.26 | 108.64 | 781.71 | 423100 | 215558946 |

Both original runs and the first comparison summed the same wrist
positions. The steeper return now changes the wrist sum as expected.
The maximum rearward wrist coordinate over ticks 6–24 after the strike
is 51 mm in the player's frame. Belt anchor error and boot translation
were zero during each stationary swing. The closest sampled vest vertex
was 164 mm from the camera, down from 278 mm in the original.

After timing, each stance registered six interpolated impacts against
the granite and timber samples with pickaxe, long axe and hatchet.
The [recoil checks](../../reports/checks/20261228T145837234574Z/console.log)
found no belt drift and a minimum 168 mm of sampled vest clearance.
The test also switched views, stood up, and returned to Original.

CPU and GPU totals exceed the control range. Temporary allocations
remain unmeasured. Keep these stances local and opt-in until a live
review and a matched performance pass justify promotion. Before that,
check sustained movement, stance changes against walls and the separate
F2 rig. The belt check measures shared origins, so it cannot rule out
every fabric intersection.

## Crouched tool camera

**Local trial, 2026-12-28.** Enter the standalone yard with
`-- --zombie-a --grounded-voice --material-contact`. Crouch with Ctrl.
Look down about 36 degrees and swing the pickaxe. Look nearly straight
down and lift the hatchet or long axe, then strafe during the swing.

The [original views](../../reports/checks/20261228T141741333916Z/crouch-tools.jpg)
show the vest crossing the camera on row two at contact. Look between
the trousers and vest on the last row at lift. The
[revised views](../../reports/checks/20261228T142239413267Z/crouch-tools.jpg)
use the same camera and poses. Read across for rest, lift, strike and
an observer view of the same first-person mesh during lift. The head
is shadow-only in first person, including in these observer views.
Both sheets are original captures of project assets from
[the isolated yard replay](../../tests/pick_drive.gd).

The optical arm solver uses a virtual upright hip to keep grips stable.
The rigid vest used that shoulder direction but kept its full height
as the knees folded. Swings rotated its lower edge around the shoulder
instead of the waist. The [survivor fit](../../addons/addon_character_calibration/mannequin.gd)
now keeps the hem level over the interpolated pelvis and maps the
shoulder line to the turning sleeve sockets. This compresses and tilts
the visible cloth as the player crouches. The camera, leg and arm
solves, original hand geometry, timing and contact rays are unchanged.
Only the [material yard encounter](../../addons/addon_character_calibration/anatomy/yard_study.gd)
opts in. Keep the world, F2 skeleton and third-person gait separate.

From TerraForest run
`py -3 -B tools/run_godot_check.py infected_civilian --godot <exe> --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-surfaces-crouch`.
Append `-sheet` to the final argument for the five illustrated cases.
Use the plain runs to compare costs. The original sheet predates the
last three stress cases. Readbacks and the observer camera add work.

At 60 Hz with a 720 × 480 view, both controls measured 164 of 1,191
frames with vest vertices inside the 23 mm near-plane region. Maximum
distance between the belt and vest origins was 119 mm. The revision
measured zero on both counts. The nearest of 3,163 sampled vest vertices
was 145 mm from the rendered eye, up from 1.5 mm. The probe checks
vertices and can miss intersections between them. The accumulated
left and right wrist positions matched across the runs. In a separate
interpolated check, holding the pickaxe against stone and both axes
against timber gave six hits, 29 mm maximum vertical camera feedback,
177 mm minimum sampled clearance and a stationary waist attachment.
Switching to third person and back restored each respective fit.

| Run | Thread cycles, millions | Thread CPU, ms | Elapsed, ms | View CPU / GPU, ms | Draws / primitives | Retained bytes / objects | Godot peak, bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [Control 1](../../reports/checks/20261228T142031911328Z/console.log) | 2175 | 750 | 898 | 150 / 578 | 47287 / 145523570 | 1942615 / 40 | 214374711 |
| [Control 2](../../reports/checks/20261228T142126940426Z/console.log) | 1770 | 781 | 713 | 113 / 908 | 47287 / 145523570 | 1942647 / 40 | 214374711 |
| [Revised](../../reports/checks/20261228T142435029833Z/console.log) | 1729 | 563 | 694 | 110 / 540 | 47147 / 145143330 | 1942551 / 40 | 214404452 |

The measured loop excludes geometry probes and the additional held hits.
Visible geometry changed. Peak memory rose by 29,741 bytes, timings
varied between controls and temporary allocation counts are unknown.
Keep this trial local and uncommitted. Check it in live play under low
ceilings and on stairs, review waist and sleeve proportions through turns
and repeat matched measurements before promotion.

## Material contacts

### Sound when wood breaks

**Local lab revision, 2026-12-28.** The short kindling snap played
under the final chop and could be hard to hear. Equip the hatchet,
face the standing log and hold left mouse for two hits. The second hit
now plays a [1.4 s break](../../addons/addon_character_calibration/anatomy/foley/timber_break.wav)
once when durability reaches zero. The first 60 ms leave space for the
tool, followed by cracking wood, tearing fibers and falling pieces.
The long axe lowers the break by 4%. T stops the tail on reset.
The [source and edit](../../addons/addon_character_calibration/anatomy/foley/NOTICE.txt)
use a new OpenAI Sound take and four existing Stillwood recordings.
The world mixer, ordinary strikes, stone and opponent sounds are unchanged.

Run the protected command below with `--civilian-surfaces-repeat`.
The 1,784 measured ticks include two finishing cuts. The separate
destruction check exhausts one full post per item. The
[revised run](../../reports/checks/20261228T141120638478Z/console.log)
registered 54 wood contacts, eight final sounds of 67,200 frames and
zero ghost contacts. A further 92 offline channel mixes of the source
recordings and the in-game pitch and gain settings peaked at −1.68 dBFS.
This excludes other voices and the live mixer. The Godot test observes
the cue signal with playback muted.

| Run | Thread cycles, millions | Thread CPU, ms | Elapsed, ms | View CPU / GPU, ms | Retained bytes / objects | Godot peak, bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Control 1](../../reports/checks/20261228T140619233434Z/console.log) | 2647 | 1063 | 1093 | 176 / 267 | 2301027 / 116 | 208568968 |
| [Control 2](../../reports/checks/20261228T140948317050Z/console.log) | 2468 | 813 | 994 | 164 / 306 | 2301283 / 116 | 208568952 |
| [Timber break](../../reports/checks/20261228T141120638478Z/console.log) | 2597 | 1203 | 1038 | 172 / 318 | 2299619 / 116 | 208670475 |

All three runs drew 55,055 calls and 174,600,928 primitives. The lab
window remained open. The earlier [storage refusal](../../reports/checks/20261228T140802585712Z/run.json)
occurred before Godot launched. The [separate accounting](../../docs/DEVELOPMENT_RETENTION.md#player-views-and-h01)
now includes the measured Town & Yard verification images.
Elapsed time and cycles fell inside the control range, but CPU, GPU and
peak memory were higher. Keep the trial uncommitted pending live listening
and controlled timing with mixer work and temporary allocations measured.

### Held attacks, wood sounds and the fallen body

**Local lab revision, 2026-12-28.** The previous log used a single
synthesized hit for every tool. The yard acted on a press and ignored
the held button. An impulse could move the ragdoll, but the blood effect
required a health change. At floor level the fist could also fall short
of the joint used to approximate the target.

Use the [material trial](../../addons/addon_character_calibration/infected/README.md#material-contacts).
Hold left mouse on the post with each item and release during recovery.
The [yard](../../addons/addon_character_calibration/anatomy/yard_study.gd)
restarts each attack only after the previous gesture finishes. Switching
items, pausing, leaving the encounter or resetting it cancels the hold.
[Wood playback](../../addons/addon_character_calibration/anatomy/pick_stone.gd)
rotates the existing Stillwood chops, knocks and hammer taps with small
pitch changes. This first version used a kindling snap on the final cut. The long axe
has a deeper cut than the hatchet. Stone keeps the previous sounds.

Aim down at the fallen torso, then swing over it. The ray checks the
nearest physical link or obstacle at contact. Fists use the 1.65 m work
ray to reach the floor. Tools still stop at the 1.81 m combat limit on
a body. [Body contact](../../addons/addon_character_calibration/infected/lab_actor.gd)
applies one impulse and places spray at the surface. The hatchet takes
a stain. A body cannot take further damage or play another hurt voice.

Run the protected command below with `--civilian-surfaces-repeat` as
the final argument, or `--civilian-surfaces-repeat-sheet` for the
[first-person comparison](../../reports/checks/20261228T134943498713Z/repeat.jpg).
The upper two rows show wood and the lower two show the fallen body.
Read across each pair of rows for the fist, pickaxe, hatchet, long axe,
hammer, assembly tool, shovel and torch. The shots use the lab assets
and [scripted presses](../../tests/pick_drive.gd) in an isolated yard.
The hand and tool can obscure a burst in a single frame.

Both unchanged runs registered eight wood hits, seven body impulses
and zero bursts over 1,784 measured ticks. The fist fell short.
The [first revision](../../reports/checks/20261228T134810435732Z/console.log)
registered 16 wood hits, seven impulses and seven bursts. It failed
the hatchet assertions. Moving the player to the next position can
shift the body. The [sheet run](../../reports/checks/20261228T134943498713Z/console.log)
measured a 178 mm aim error before the hatchet stroke. The harness
now aims once after settling, with no tracking during the swing.
The [release check](../../reports/checks/20261228T135342217777Z/console.log)
confirmed eight bursts and no hit when swinging above the body. It
also exposed a missing swish on the second long axe lift. The cue now
rearms during each lift even without an idle frame between gestures.

| Held attacks, then single body taps | Thread cycles, millions | Thread CPU, ms | Elapsed, ms | View CPU / GPU, ms | Draws / primitives | Retained bytes / objects | Godot peak, bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [Control 1](../../reports/checks/20261228T134416208950Z/console.log) | 2088 | 797 | 828 | 145 / 1143 | 54901 / 174151454 | 2281911 / 116 | 207903584 |
| [Control 2](../../reports/checks/20261228T134700147592Z/console.log) | 2039 | 719 | 806 | 142 / 1367 | 54901 / 174151454 | 2281939 / 116 | 207903600 |
| [Before lift sound fix](../../reports/checks/20261228T135342217777Z/console.log) | 2108 | 969 | 847 | 142 / 850 | 55055 / 174600928 | 2301171 / 116 | 208429188 |
| [Revised](../../reports/checks/20261228T135850854676Z/console.log) | 2331 | 1016 | 933 | 159 / 974 | 55055 / 174600928 | 2301283 / 116 | 208568968 |

Both revised runs resolved 16 cuts or knocks and eight body strikes.
Each confirmed body contact produced one burst with zero extra hurt
voices. One press repeated at 36, 84, 71, 94, 60, 17, 84 and 66 ticks
in rack order at 60 Hz. A released tap, pause, item switch and round
reset did not start an extra attack. The last run also confirms both
long-tool swishes precede their impacts by eight ticks. The check uses
the lab button handler and inspects audio cues with playback muted.
Player review of the live mix and mouse feel remains open.

The additional strokes, effects and corrected aim change the work.
Thread cost and peak memory rose in the repeat test. GPU timings vary
and net objects do not measure temporary allocations. Keep the revision
local, opt-in and uncommitted. Repeat with the same successful contact
count and aim points, profile audio loading separately and count
transient allocations before promotion.

The [32-stroke regression run](../../reports/checks/20261228T135717372825Z/console.log)
matched all 35 non-cost SURFACE lines of the previous trial, including
contact ticks, cue ticks, damage, obstruction, range, breakage, reset
and the world work checks. It used 4,245 million cycles, 1,484 ms
thread CPU, 1,717 ms elapsed and 277 / 1,402 ms view CPU / GPU. It
retained 1,970,715 bytes and 49 objects, with a 253,682,359-byte
Godot peak and the same 99,021 draws and 310,879,884 primitives.
A concurrent pack check limits timing comparisons.

### Initial material comparison

**Local lab trial, 2026-12-28.** In the approved pickaxe baseline the
hatchet, long axe, other tools and hands can hit Zombie A but ignore
the granite. A punch and a Grounded hatchet each used a separate body
query. The only surface test required the two-handed pickaxe.

Run the [material trial](../../addons/addon_character_calibration/infected/README.md#material-contacts)
with `-- --zombie-a --grounded-voice --material-contact`. Compare the
same swing into clear air, granite, the wooden post and Zombie A. Try
each side of the reach limit. T restores the samples. Keep the approved
`--pickaxe` preset available for comparison.

Each strike calls [resolve_contact](../../addons/addon_character_calibration/anatomy/yard_study.gd)
once at its animation mark. The work ray caps the existing occlusion-tested
body sweep. The winner alone receives the hit. Material selection drives
the rebound, bind, sound and debris. In this first comparison, only a
damaging hit could draw blood or provoke a vocal response. Both samples use native
durability and the [world rules](../../addons/player_runtime/world_attack.gd)
for reach and base damage. The lab has no inventory or terrain transaction.
World harvesting, multiplayer authority, repair and shovel digging stay
with their existing owners.

Use the protected runner from TerraForest with
`py -3 -B tools/run_godot_check.py infected_civilian --godot <exe> --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-surfaces`.
Append `-before` for the pick-only comparison, `-drive` for the pick timing
and working-end probes or `-sheet` for the first-person proof with voice
and blood checks. Fixed seed 417, 60 Hz, 720 × 480. Thirty-two strokes
use 3,072 measured ticks. Compare the plain runs for cost. Sheet runs
include additional readbacks, audio and captions.

| Run | Thread cycles, millions | Thread CPU, ms | Elapsed, ms | View CPU / GPU, ms | Draws / primitives | Retained bytes / objects | Godot peak, bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [Control 1](../../reports/checks/20261228T131518360556Z/console.log) | 4323 | 1844 | 1728 | 284 / 2075 | 96205 / 308557472 | 2133667 / 49 | 248870530 |
| [Control 2](../../reports/checks/20261228T131645908050Z/console.log) | 4364 | 1578 | 1731 | 278 / 1964 | 96205 / 308557472 | 2133647 / 49 | 251105794 |
| [First contact trial](../../reports/checks/20261228T131900739007Z/console.log) | 4369 | 2109 | 1755 | 285 / 2068 | 99003 / 310827884 | 1967439 / 49 | 251859514 |
| [Revised contact trial](../../reports/checks/20261228T133128320603Z/console.log) | 4605 | 1844 | 1829 | 291 / 1870 | 99021 / 310879884 | 1967839 / 49 | 253159566 |

Both controls hit Zombie A eight times, missed in air eight times and
registered one granite hit. The trial added the seven missing granite
hits and eight wood hits. [First sheet](../../reports/checks/20261228T132325807575Z/surfaces.jpg)
shows the eight strikes in rows, with granite, timber, Zombie A and air
across. The last column aims over the log. This view exposed faint
sparks and a low shovel. The [first working-end check](../../reports/checks/20261228T132638548445Z/console.log)
measured the shovel 237 mm below the sight after the arm solve. The
[pick check](../../reports/checks/20261228T132114856415Z/console.log)
matched all 32 non-cost DRIVE lines from the approved version.

The [revised comparison](../../reports/checks/20261228T133003140678Z/surfaces.jpg)
uses the same columns. Look for the short amber streaks on granite and
the shovel blade near the sight on row seven. The white assembly tool
now makes a short forward tap on row six. Frames show four ticks after
contact, one tick for that short tap. The [alignment check](../../reports/checks/20261228T132922505192Z/console.log)
measured the shovel 13 mm right and 10 mm below the sight at the mark.
The assembly tool went from 157 mm right to 18 mm. These measurements
use a point 26 mm inside each mesh's upper bound in model space after
the live elbow and wrist solve. The tool attachment and hand fit are
unchanged. All 32 pickaxe DRIVE records still match the approved run.

The [isolated check](../../reports/checks/20261228T133003140678Z/console.log)
confirmed one damage event for each hit, no damage in air, one surface
sound at contact and blood and vocal reactions only on the eight Zombie A
hits. The damage adapter applied all 16 nonfatal world block strikes with
14 tool wear events. The range test covered both sides of each work limit
and a wall between the player and granite. Breaking both samples disabled
their collision. T restored them. The world fixture also checked 3,136
target requests, seven zombie impacts and the separate repair limits.
No world save was created.

The [first harness](../../reports/checks/20261228T131345997875Z/console.log)
and [sheet timing revision](../../reports/checks/20261228T132855810582Z/console.log)
failed to parse before running actions. Both required explicit boolean
types. These retained attempts provide no gameplay or timing evidence.

The final plain run reproduced all 32 outcomes. Each attack hit on
the same tick across materials. The added log and surface effects
changed draw work. Elapsed time increased from 562–564 to 595 µs per
measured tick. Cycles increased 5.5% over the higher control, with 15
new surface hits. These are whole-yard costs. Isolate contact and
debris work on identical scenery before attributing the difference.
Thread CPU timing varies and transient allocation counts remain unknown.
Keep this trial local
and uncommitted. Repeat with matched GPU conditions, count temporary
allocations and test strafing, moving targets, third person and interrupted
swings before considering promotion. Live weight and sound still need
player review. Comparison frames use original TerraForest lab assets
and CC0-1.0 choreography as recorded in the [source notes](../../addons/addon_character_calibration/PROVENANCE.md).

## Pickaxe downswing

**Approved lab checkpoint, 2026-12-28.** The player chose the 38-tick
stroke as the new baseline after playing it. Some refinement remains
open without a specific remaining fault. Keep this version available
at `baseline/pickaxe-lab-20261228` for direct comparison. The one-time
exception covers this checkpoint and its lab dependencies only. It
does not promote the trial into world equipment or resolve performance.

**Shorter release, 2026-12-28.** The player still felt the pick
slow down to line up the blow in the 50-tick F8 trial below. Seven
ticks before contact the working hand was moving only 12 pixels per
tick. The lower hand was moving 6 pixels. The speed at the sight
crossing alone missed the earlier hesitation.

Launch `res://addons/addon_character_calibration/yard.tscn` with
`-- --zombie-a --grounded-voice --pickaxe`. Click to resume at the
stone with the F8 pick already selected. Swing into air, strike the
granite and press T for a round with Zombie A. This is a local
first-person lab trial. The fixed grip, axe, hatchet, torch and world
tools retain their previous timing.

The first-person sliding pick now lands at 38 ticks (633 ms), down from
50 (833 ms), and returns in 84 ticks total, down from 102. In
`anatomy/haft.gd` the main pull starts around tick 25, with a continuous
change in speed through the shoulder, sliding grip and blade.
Keeping the butt closer during the shoulder turn reduces the reach
correction. The stone rebound flows into withdrawal after 46 ms, down
from 130 ms. On Zombie A the point sinks immediately, then the player
starts levering it out after 90 ms, down from 195 ms. Audio data and
pitch are unchanged. The rush still leads contact by eight ticks and
the pull sound follows a flesh hit by twelve.

The [first shorter stroke](../../reports/checks/20261228T124430486757Z/console.log)
lost speed at the arm reach limit, turned 12.4° on a miss and pulled
the pick too far out of stone at 100 ms. Reject those frames. One
[blocked repeat](../../reports/checks/20261228T124357032190Z/run.json)
hit the shared storage ceiling before launch. The
[separate accounting](../../docs/DEVELOPMENT_RETENTION.md#player-views-and-h01)
keeps the series inside its 2 MiB limit.

In the corrected 720 × 480 view the front and rear grips accelerate
from 24.9 and 7.3 to 51.3 and 45.4 pixels per tick in the last
100 ms. The pick point travels 212 mm in the closing tick, up from
124 mm. A miss continues 203 mm in the next tick, changing direction
by 10.9°. After 100 ms the point has moved 615 mm in air, 22 mm on
granite and 79 mm on Zombie A. The head still rises 39 cm above and
12 cm behind the eye. Both grips stayed within 0.002 mm of the shaft
seats. The stone takes 30 damage and the staged head hit deals 42 HP.

Reproduce from TerraForest with
`py -3 -B tools/run_godot_check.py infected_civilian --godot <exe> --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-drive`.
Append `-before` for the preceding 50-tick stroke or `-sheet` for
the [three first-person sequences](../../reports/checks/20261228T124848935152Z/pick-drive.jpg).
Each group of three rows shows one action from left to right, first air,
then granite and then Zombie A. The fourth frame in each middle row
is the sight crossing. The grid comes from the project's own Godot
scene and is pinned through review. Readback affects timings.

| Run | Tick cycles M | Thread ms | Elapsed ms | View CPU / GPU ms | Draws / primitives | Net bytes / objects | Godot peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|
| [50 ticks](../../reports/checks/20261228T122740594743Z/console.log) | 537.68 | 250.00 | 223.68 | 68.81 / 396.56 | 21266 / 66699188 | 659827 / 2 | 197683811 |
| [50 ticks repeated](../../reports/checks/20261228T123435825506Z/console.log) | 705.04 | 281.25 | 282.86 | 85.76 / 374.29 | 21266 / 66699188 | 659859 / 2 | 198223981 |
| [Rejected](../../reports/checks/20261228T124430486757Z/console.log) | 526.81 | 140.62 | 215.95 | 65.24 / 102.00 | 21266 / 66674876 | 659899 / 2 | 198245183 |
| [38 ticks](../../reports/checks/20261228T124709305006Z/console.log) | 450.65 | 203.12 | 178.48 | 57.98 / 383.50 | 21266 / 66674876 | 660003 / 2 | 201521455 |
| [50 ticks replay](../../reports/checks/20261228T124758161509Z/console.log) | 562.41 | 218.75 | 223.44 | 69.73 / 372.86 | 21266 / 66699188 | 659971 / 2 | 201521483 |
| [38 ticks with grid](../../reports/checks/20261228T124848935152Z/console.log) | 508.29 | 234.38 | 208.05 | 67.37 / 327.85 | 21266 / 66674876 | 660115 / 2 | 201924349 |

The timed section repeats 360 ticks and 180 viewport samples. The
shorter stroke changes visible work by +4 draws in air, +12 at the
stone and −16 against Zombie A. The 38-tick run took 496 µs elapsed
per tick vs 621 µs on the 50-tick replay. GPU time was higher than
the replay and inside the range of the first two controls. The 32
extra retained bytes were on the stone lane. Transient allocations
remain unmeasured. Before wider use, check moving and obstructed
strikes and repeat matched profiles.
The extra check outside the timed section skips the contact draw,
presents intervening ticks twice and verifies one strike and recovery.

### Previous 50-tick trial

The following records the earlier timing. The current `-before`
option reproduces that trial. The first F8 path predating the physics
clock remains available in the isolated `--civilian-flow` study.

**F1 trial, 2026-12-28.** The player felt the sliding pick brake
just before a strike. Its tip was speeding up in 3D while the projected
front grip slowed from 15.2 to 12.6 pixels per tick, then jumped from
13.5 to 30.4 on a miss. Damage arrived one tick after the sight crossing.

In [the yard](../../addons/addon_character_calibration/infected/README.md#sliding-grip)
use B Grounded, 1 and F8, or launch `yard.tscn` with
`-- --zombie-a --grounded-voice --pickaxe`. Resume with a click.
Swing into empty space, then hit granite and use T to face Zombie A.
F8 switches back to the fixed grip. The new path affects only the
sliding pick in the encounter. Mining and weapons in the world are unchanged.

The end of the pull in `anatomy/haft.gd` holds the handle higher and
rolls the steel through the sight, preserving the lift and finger travel.
On a miss the hands continue down as the point turns under. The original
sounds, stone rebound and flesh resistance are reused. `pickaxe.gd` and
`yard_study.gd` now advance this action once per physics tick.
`unarmed_study.gd` starts the view recoil from contact. An
[early grid](../../reports/checks/20261228T122116121435Z/pick-drive.jpg)
failed both hit alignment checks when the view jumped on that frame.
[One admission](../../reports/checks/20261228T122526767303Z/run.json)
stopped before launch due to concurrent city-block captures.
The [approved accounting](../../docs/DEVELOPMENT_RETENTION.md#player-views-and-h01)
keeps the pickaxe receipts within 2 MiB.

In the 720 × 480 view, the final six ticks now take the front grip
from 14.3 to 30.1 pixels per tick, the rear from 9.7 to 26.2 and the
point from 39.2 to 50.5. Point travel reaches 124 mm per tick in 3D.
The first free tick takes the front grip another 30.7 pixels.
After 100 ms the point has moved 53 cm in air, 1 mm against granite
or 8 cm on the Zombie A hit. The head still rises 39 cm above and
12 cm behind the eye. Both hands stay within 0.002 mm of their seats.
The pick still deals 30 stone damage or 42 HP on this head strike.

Run `py -3 -B tools/run_godot_check.py infected_civilian --godot <exe> --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-drive`.
Use `-before` for the preceding F8 pick or `-sheet` for the grid.
The timed section covers three strokes, 360 ticks and 180 draw samples.
The press on index 10 reaches the sight on index 59, the 50th action
tick. The rush leads by eight ticks and the flesh pull follows by 12.
The revised test also skips every other draw including contact, with
two presentations on intervening ticks, outside the measurements.

The [reviewed first-person grid](../../reports/checks/20261228T122847881249Z/pick-drive.jpg)
shows three rows each for air, granite and Zombie A, read left to
right. Contact is the fourth image in each middle row. The lift and
return stay on the right. The hands drop below the view on the miss.
Both grids are local Godot captures of the original project assets,
retained through player review. Grid readback affects timings.

| Run | Tick cycles M | Thread ms | Elapsed ms | View CPU / GPU ms | Draws / primitives | Net bytes / objects | Godot peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Prior 1](../../reports/checks/20261228T121836977093Z/console.log) | 605.18 | 250.00 | 249.63 | 70.06 / 245.29 | 21264 / 66696560 | 658963 / 2 | 293302934 |
| [Prior 2](../../reports/checks/20261228T121920507114Z/console.log) | 645.36 | 234.38 | 258.63 | 73.13 / 227.17 | 21264 / 66696560 | 658963 / 2 | 293302918 |
| [Rejected grid](../../reports/checks/20261228T122116121435Z/console.log) | 619.58 | 234.38 | 255.12 | 87.17 / 427.41 | 21266 / 66699188 | 659179 / 2 | 184104011 |
| [Revised](../../reports/checks/20261228T122740594743Z/console.log) | 537.68 | 250.00 | 223.68 | 68.81 / 396.56 | 21266 / 66699188 | 659827 / 2 | 197683811 |
| [Revised grid](../../reports/checks/20261228T122847881249Z/console.log) | 519.54 | 171.88 | 206.19 | 66.39 / 343.72 | 21266 / 66699188 | 659971 / 2 | 197683835 |
| [Prior replay](../../reports/checks/20261228T123003117618Z/console.log) | 513.47 | 203.12 | 202.90 | 60.45 / 439.00 | 21264 / 66696560 | 659823 / 2 | 197683839 |

**Keep local and opt-in.** Both revised runs passed. The two extra
draws and 2,628 primitives are on the granite lane as the strike
moves forward one tick. Timings and peak memory changed substantially
even on the old path. The earlier CPU and GPU samples disagree with
the later control. Rerun alternating non-grid strokes under stable
load, trace transient allocations separately from the retained counts
and check the earlier stone effect before promotion. Player approval,
movement, interrupted swings and nearby obstacles still need review.

## Hatchet and pickaxe follow-up

**Local playtest, 2026-12-28.** The player preferred Heave for the
torch, rejected Crosscut and found the hatchet too far left and low.
The first F8 pick improved the lift but still felt staged. In the
[F1 yard](../../addons/addon_character_calibration/infected/README.md#melee-swing-candidates)
use **2** for the hatchet and **6** for the torch. F6 now cycles Heave,
Overhead and Original. The torch remembers its own choice. Crosscut
is retained only in the earlier isolated comparisons. **1** and **F8**
try the continuous pick stroke. The hand tools preset starts on
Hatchet Heave with F8 already active.

The [comparison with sound](../../reports/checks/20261228T121015817108Z/handling-flow.mp4)
shows the previous handling first, then the revision at six seconds.
The hatchet misses and hits Zombie A, the torch swings, and the pick
hits granite. The stone persists in the background on the second
pass. Both torch paths match over all 80 samples, including orientation.
The head strikes take 42 HP and trigger a vocal reaction on ticks 120
and 480. The 720 × 480 file keeps the check within the shared allowance.

The prior Heave put the cutting edge at 59.3% across and 41.0% down
the 3:2 view, with the wrist already 97.6% across. Rotating around
the grip, lifting it and giving it a little more distance from the
lens puts the edge at 65.2% across and 34.1% down. The wrist now fits
at 93.6% across and 80.1% down. The strike still lands on tick 34
of the Zombie A take. Compare the same framing at home resolution.

The lower hand starts the pull while the pick head is still rising.
The first frame after a miss now continues from 82 to 86 mm of point
travel, previously 69 to 110 mm. Recovery begins before the tool
bottoms out. The original stone response, grip geometry, axe model
and sound assets remain. The pick head still clears the eyes and
comes 12 cm behind them. The largest measured right elbow step was
3.3 cm. Grip error stayed below 0.001 mm in the timed test.

Run `py -3 -B tools/run_godot_check.py infected_civilian --godot <exe> --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-flow`
from TerraForest. Append `-before` for the previous hand tools,
`-sheet` for the motion grid or `-film` for the comparison. Two passes
include a missed hatchet, a landed chop, the torch, then a pick swing
in air or on granite. The timed work covers 720 ticks and 360 viewport
samples. Only the movie repeats granite on both passes.

| Run | Tick cycles M | Thread ms | Elapsed ms | View CPU / GPU ms | Draws / primitives | Net bytes / objects | Godot peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Control 1](../../reports/checks/20261228T120327826015Z/console.log) | 1151.00 | 546.88 | 458.23 | 149.11 / 957.72 | 46064 / 149733168 | 504364 / −3 | 287599878 |
| [Control 2](../../reports/checks/20261228T120420699957Z/console.log) | 919.08 | 359.38 | 363.90 | 116.51 / 939.03 | 46064 / 149733168 | 504320 / −3 | 287599878 |
| [Revised](../../reports/checks/20261228T120927777032Z/console.log) | 915.92 | 390.63 | 364.26 | 122.48 / 871.51 | 46066 / 149741736 | 504716 / −3 | 287641579 |

Preserve the [initial contact assertion](../../reports/checks/20261228T120218284588Z/console.log)
corrected for next-tick stone resolution, the [over-rotated lift](../../reports/checks/20261228T120525681156Z/handling-flow.jpg)
that took the support hand out of frame, the [test parse failure](../../reports/checks/20261228T120659660083Z/console.log)
and the [elbow](../../reports/checks/20261228T120725159943Z/console.log)
and [crest failures](../../reports/checks/20261228T120834129812Z/handling-flow.jpg).
The last pass used separate shoulder load and recovery weights so
the shoulder no longer winds up again on the final frame. Timings
were noisy and the peak and primitive count increased slightly. Keep
the trial local and uncommitted pending live feedback, moving and
obstructed trials, transient allocation data and steady cost evidence.
These are local game renders with original project motion by
TerraForest contributors with OpenAI Codex (CC0-1.0, code 0BSD).

## Sliding grip

**Local F8 trial, 2026-12-28.** The player rejected all three F6
pickaxe actions. The supposed overhead action resembled a small lift.
The lower hand looked glued on. The axe needs more life, too. Preserve
the pickaxe sounds and axe model. The hatchet and torch remain open
for hands-on comparison with F6. No candidate has player approval yet.

Use the [yard controls](../../addons/addon_character_calibration/infected/README.md#sliding-grip).
In F1 with first-person hands, press F8 and select 1 for the pick or F7
for the axe. Compare a miss with a hit. Watch the lower grip slip back to
the flare, close and draw the handle down. The right hand moves down
to meet it and takes the weight back during recovery. The hand spacing
now changes from 32 to 12 cm. On F6 A it stayed at 21.7 cm. The new
pick raises its head centre 40 cm above the eyes and swings it 19 cm
behind, compared with stopping 13 cm in front. The axe loads wider and
cuts across to the left thigh. The pick and axe retain the original
contact ticks, world combat is untouched and F8 starts off.

* [First-person replay with sound](../../reports/checks/20261228T114829045262Z/haft.mp4)
  opens with the pick in air, stone and a head hit. At six seconds
  the axe misses, strikes the torso for 26 HP and strikes the head
  for 42 HP in separate rounds. The three vocal reactions start on
  ticks 300, 537 and 654. Decoded peak is −3.79 dB. The initial
  1056-wide reservation (20261228T114731109970Z) exceeded the shared
  report limit before launch. The 960 × 640 replay fits the allowance.
* [Motion grid](../../reports/checks/20261228T114547044383Z/haft.jpg)
  shows pick, then axe, in groups of four rows. Watch the rise, drive,
  low follow-through and contacts at the end of each group.
* [Paired grips](../../reports/checks/20261228T114119121880Z/hands-haft.jpg)
  compare the unbent pair, 05B, eased left grip with closed right hand
  and both grips with the tool, from five angles. Thumb split error
  was zero. The [first grip](../../reports/checks/20261228T114025574781Z/hands-haft.jpg)
  tore at the thumb because it used the relaxed index offset on the
  closed bake. The corrected shape uses its original split indices.
* Reject the [first pick lift](../../reports/checks/20261228T113840598277Z/haft.jpg)
  for arm clipping and wrist bend. [Spreading the elbows](../../reports/checks/20261228T113956543943Z/haft.jpg)
  still cut the forearm. The [revised pick](../../reports/checks/20261228T114138199406Z/haft.jpg)
  hid too much of the initial lower hand. The [higher grip](../../reports/checks/20261228T114331031380Z/haft.jpg)
  exposed clipping on the axe. Both F8 tools now temporarily use a
  2.3 cm near plane. The [failed switch check](../../reports/checks/20261228T114459885439Z/console.log)
  expected the old setting after F7 had already mounted the axe.
  Check its saved lens on swap and the restored camera on exit.

Use `py -3 -B tools/run_godot_check.py infected_civilian --godot <exe> --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-haft`
from TerraForest. Append `-before` for F6 A, `-sheet` for the grid,
`-grip` for paired hands or `-film` for the replay. The comparison uses
720 deterministic ticks and 360 viewport samples across both tools.
Both have three strokes. The pick hits stone on tick 183 and Zombie A
on 300, the axe hits him on 294. Both head strikes cost 42 HP. Grip
errors stayed under 0.003 mm. The final check also cycled both single
tools through A, B, C and Original and tested the attended preset.

| Run | Tick cycles M | Thread ms | Elapsed ms | View CPU / GPU ms | Draws / primitives | Net bytes / objects | Godot peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Control 1](../../reports/checks/20261228T113529539912Z/console.log) | 1071.85 | 265.63 | 438.19 | 130.60 / 978.57 | 45228 / 141081290 | 686967 / 16 | 281042710 |
| [Control 2](../../reports/checks/20261228T113724724192Z/console.log) | 971.37 | 312.50 | 385.46 | 124.08 / 910.37 | 45228 / 141081290 | 686999 / 16 | 282077521 |
| [F8](../../reports/checks/20261228T114647999240Z/console.log) | 1041.55 | 421.88 | 412.62 | 120.21 / 1210.53 | 43333 / 134201076 | 687207 / 16 | 285285567 |

F8 equip retained 22,632 bytes and five objects. The changed lens and
arm framing change the rendered work. The thread and GPU samples exceed
the controls and the peak is higher. Repeat with stable load, isolate
the blend and projection costs, capture transient allocations, and
test running, low ceilings, crouching and obstructed swings before
promotion. Keep this uncommitted in the yard. All gestures and views
come from the local TerraForest survivor and lab with original motion
by TerraForest contributors with OpenAI Codex (CC0-1.0, code 0BSD).

## Melee swing candidates

**Local comparison, 2026-12-28.** The player found the right-handed
pickaxe stiff and the lift difficult to read. Both control runs show
the leading grip rising just 7.8–8.4 cm on the first swing. The
rear grip rose 3.0–3.5 cm, including movement at rest. The head mostly
rotated around that low hand. The request covers the other melee tools.

* [Pickaxe with sound](../../reports/checks/20261228T111714476898Z/swings.mp4)
  puts Overhead, Crosscut and Heave in six-second sections. Watch how the
  right hand leaves the edge of the frame during the high load, then drives
  the point back through the sight. Each take uses a free swing, granite,
  then a cut to the same Zombie A head strike. Granite and the grunt occur
  on the resolved contact ticks. The vocal reactions started at ticks
  300, 660 and 1020. The video has 540 frames at 30 Hz.
* [Tool comparison](../../reports/checks/20261228T112023044914Z/rack.mp4)
  runs the same three motions left to right with a shared sound track from
  A. The 360 frames show pickaxe, long axe against Zombie A, hatchet,
  hammer, assembly wrench, shovel and torch. All 21 openings put the
  wrist and model centre on the right. Each axe caused 42 damage on
  tick 44 of its motion. The other six comparisons show air swings.
  All seven sections have sound. Neither movie had clipped decoded samples.
* [Axe grips](../../reports/checks/20261228T111509426906Z/axe-grip.jpg)
  compare unbent, rest, closed and loaded hands at the same scale in
  five views. Each half of the last row isolates one wrist. The source
  check passed for winding, normals, finger measurements, atlas and
  weights. The support and guide use the same fitted pair as the pick.
  The head overlaps some of the thumb view. There is no new finger sculpt.

Use the [F1 controls](../../addons/addon_character_calibration/infected/README.md#melee-swing-candidates).
F6 selects the motion, F7 exchanges the lab axe and hatchet, F5 toggles
the voice and T restores the stone and returns to the zombie lane.
Original remains the default. The [arc](../../addons/addon_character_calibration/anatomy/swing_arc.gd)
separates torso rotation, rising wrists and trailing steel. Both grips
stay fixed on the shaft while the elbows follow the palms. Weight
transfer returns to neutral at contact. A miss follows through, the
rock rebounds and a damaging strike binds before removal. The
[long axe](../../addons/addon_character_calibration/anatomy/long_axe.gd)
uses a separate 70.7 cm model and slot 2 damage. Its strike and return
marks are 44 and 94. The pick retains 50 and 102. The hatchet remains
one-handed, the wrench makes a short tap and the shovel thrusts forward.
No changes to world mining, digging, repairs or item definitions.

### Evidence and remaining work

Use the [protected launcher](../../tools/run_godot_check.py) from TerraForest
with admitted space.

```powershell
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-arc
```

Append `-before`, `-sheet`, `-grip`, `-film` or `-tools` to the final mode
for [controls, views and replays](../../tests/swing_study.gd).
Two passes on the previous player and one on the candidates each cover
three 360-tick takes, 540 draw samples and nine swings. Each take
removed 30 stone durability and 42 HP on ticks 183 and 300, with zero
skipped ticks. The films include extra readback, encoding and voice work
and are excluded from this cost table.

| Run | Tick cycles M | Thread CPU ms | Viewport CPU / GPU ms | Draws / primitives | Retained bytes / objects | Godot peak bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Control 1](../../reports/checks/20261228T110917469018Z/console.log) | 1483.75 | 625.00 | 231.18 / 830.95 | 65936 / 207532098 | 696047 / 20 | 273773312 |
| [Control 2](../../reports/checks/20261228T111231595708Z/console.log) | 1537.83 | 671.88 | 177.39 / 1883.32 | 65936 / 207532098 | 691455 / 20 | 275636603 |
| [Candidates](../../reports/checks/20261228T112230467175Z/console.log) | 1851.99 | 750.00 | 214.62 / 1381.39 | 65813 / 207167334 | 696015 / 20 | 278894886 |

Each candidate passed the same reach and timing checks. Grip error
stayed under 0.003 mm, with no change to bone lengths. Measured from
the resting pose on the first swing in camera space, the leading hand
rose 23.7 cm for A, 14.5 cm for B and 21.4 cm for C. The point travelled
37.5, 27.7 and 35.0 cm respectively in the first 100 ms of a miss.
A stone hit limited this to 1.6–1.8 cm and a head hit to 7.0–8.4 cm.
Thread CPU and tick cycles were higher than both controls. Peak memory
rose by 3.3–5.1 MB.

GPU time varied widely. Counts of retained objects omit temporary
allocations. Keep the comparison local, uncommitted and out of normal
play until live player selection, more movement and wall clearance
checks, transient allocation measurement, matched cost checks on the
other tools and a quieter GPU comparison. The top of the lift intentionally
takes the head out of view. Check this at the player's preferred FOV.

The [oversize sheet](../../reports/checks/20261228T111356322034Z/console.log)
failed its JPEG limit. The [smaller draft](../../reports/checks/20261228T111545289027Z/swings.jpg)
predates elbow guidance and weight transfer. It omitted one even tick
per take, leaving the last cell blank. The sheet check now requests
only rendered ticks and validates its count. The [final 54 poses](../../reports/checks/20261228T112314351360Z/swings.jpg)
show three rows per candidate, from carry through contact and recovery.
The first
[axe opening](../../reports/checks/20261228T111916009466Z/console.log)
put the shaft centre to the left on A and C. The revised axe rests
52 mm further right and still lands on the same tick. Keep the comparison
receipts pinned through review under the [retention rules](../../docs/DEVELOPMENT_RETENTION.md).

## Two-handed pickaxe

**Local first-person study, 2026-12-28.** The player wanted a heavier
pickaxe, a distinct stop on stone and Zombie A, and the working end on
the right. The player later rejected this short lift. It remains the
Original control for the [F6 comparisons](#melee-swing-candidates).
In [the yard](../../addons/addon_character_calibration/infected/README.md#two-handed-pickaxe)
use F1, F4 to B Grounded and slot 1. For a paused stone start use
`-- --zombie-a --grounded-voice --pickaxe`. Resume, mine twice, then
press T for Zombie A. Slot 2 remains the one-handed hatchet.

* [12-second replay with audio](../../reports/checks/20261228T110121967973Z/pickaxe.mp4)
  shows the carry and miss, then granite from 0:03 and the two Zombie A hits
  from 0:07. The encoded file contains 360 frames and 12 seconds of 24 kHz
  mono audio. The impact windows were 9–12 dB louder than the miss. Both
  vocal responses began on the damage ticks. No decoded samples clipped.
* [Pickaxe](../../addons/addon_character_calibration/anatomy/pickaxe.gd)
  leads with the right hand and braces the butt with the left, 21.66 cm
  apart on the existing 66.5 cm handle. The paired reach limit pulls
  both wrists back together along the camera axis. The point meets the
  sight on tick 50 and recovery ends at 102. B uses the hatchet's
  under-jaw exclusion so the upper chest can take a torso hit.
* [Stone](../../addons/addon_character_calibration/anatomy/pick_stone.gd)
  has a mesh ray target, native durability and fracture meshes, a fixed
  chip pool and a simulation clock. The second strike drops the rubble
  and removes the target. Its 60 durability is for the exercise. Full
  world boulders, persistent mining, inventory, wear and repairs stay
  outside this lab comparison.
* [Paired review](../../reports/checks/20261228T110040534609Z/pick-grip.jpg)
  shows the unbent reference, 05B rest, fitted pair and each loaded grip.
  Compare back, palm, thumb, little finger and fingertip angles. The two
  bottom rows show the visible rest and opening four ticks of the punch
  and slots 1–7. All eight right wrists and object centres are on the
  right. The pick head partly hides its own forward thumb in profile.
  No new finger sculpt or source change. The mirror, winding, normals,
  atlas, weights and ten digit source checks passed.

Run from TerraForest with admitted space and a protected Windows render.

```powershell
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-pick
```

Append `-before`, `-grip`, `-sheet` or `-film` to the final argument for
the control, hand inspection, motion sheet or sound replay. The
[test](../../tests/pickaxe_study.gd) cut at tick 422 moves the player
from the rock to the lane. The test drives actual swing requests,
contacts, fractures, reactions and sounds. It simulates no approach walk.
The film mixes the same source samples using cue tick and pitch.

### Comparisons and open work

Both [control 1](../../reports/checks/20261228T105835723560Z/console.log)
and [control 2](../../reports/checks/20261228T105911380473Z/console.log)
play the original one-handed animation with the same stone fixture,
aim, two stone contacts, head then chest and 360 viewport samples over
720 ticks. The [right-handed check](../../reports/checks/20261228T105946579554Z/console.log)
also exercises round reset, interruption, re-equipping, leaving B and
leaving F1. HP went from 100 through 58 to 32. The player took no damage.
No lost ticks. The head remained on the right through 720 samples.
Measured wrist socket error stayed below 0.003 mm. The sight error at
contact stayed below 0.001 mm. The first 100 ms of travel measured
27.2 cm free, 0.43 cm on stone and 6.4 cm on a damaging strike.

| 720 ticks | Tick cycles M | Thread CPU ms | Viewport CPU / GPU ms | Draws / primitives | Retained bytes / objects | Godot peak bytes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control 1 | 827.55 | 250.00 | 114.19 / 987.39 | 42772 / 136566872 | 682047 / 11 | 273687232 |
| Control 2 | 766.57 | 453.13 | 110.50 / 893.61 | 42772 / 136566872 | 682047 / 11 | 273687216 |
| Two hands 1 | 835.50 | 328.13 | 130.84 / 951.87 | 42670 / 135251760 | 682047 / 11 | 273690272 |
| Two hands 2 | 913.53 | 328.13 | 120.33 / 667.36 | 42670 / 135251760 | 681983 / 11 | 273690885 |

The [second check](../../reports/checks/20261228T110318625848Z/console.log)
repeated the same contacts after the protected editor import generated
the three Godot sidecars. The editor rejected NUL as a log destination
and skipped the nested ZombieLab project. Import finished with exit 0.
First equip retained 834741–834773 bytes and 38 objects versus 619833 and 35
with the same sample in the control. Viewport CPU rose, GPU varied and
peak memory rose slightly. Object deltas do not measure transient
allocations. Keep the study local and uncommitted. Review the live
feel and check equip cost, transient allocations, pitch, movement and
frame cost on a quiet machine before promotion. No world activation.

### Rejected passes

All IDs below refer to 2026-12-28 UTC receipts in `reports/checks`.
Early one-handed passes at 104017227487, 104042872219 and 104158037998
predate the stone fixture. Setup failures at 103947015242, 104124354333,
104336919371 and 105525124086 exposed type or unindexed mesh handling
errors. The 105214876465 admission failed before launch while the compiler
cache was above budget. It later fell below the same limit.
[First lift](../../reports/checks/20261228T104406591460Z/pickaxe.jpg)
clipped the forearm. The 104652391492 probe showed 104 mm of true
left-hand slip on the lift, plus a separate station redraw at the cut.
[Revised reach](../../reports/checks/20261228T104817719184Z/pickaxe.jpg)
fixed the slip. [First stone](../../reports/checks/20261228T105035089720Z/pickaxe.jpg)
and the 105409232184 timing check still led from the left. The
[early hand sheet](../../reports/checks/20261228T105323646120Z/pick-grip.jpg)
mixed an equipped left hand into the rest row and overlapped the tools.
At 105556750884 and 105642068571 the low swing landed on the head
and thigh respectively. The [first right-handed pass](../../reports/checks/20261228T105749728310Z/pickaxe.jpg)
still counted an upper chest aim as a headshot. Keep these records
through review per the [retention rules](../../docs/DEVELOPMENT_RETENTION.md).

## Shared melee reach

**Local comparison, 2026-12-28.** The player asked for the longer B
reach and contact feedback across punches and tools, including world
combat while preserving digging and repairs.

* In the [F1 yard](../../addons/addon_character_calibration/infected/README.md#first-person-handling),
  try all four F4 choices and slots 1–6. Punches and available shoves
  reach 1.40 m. All six melee tools reach 1.81 m. F5 controls the voice.
  The [actor](../../addons/addon_character_calibration/infected/lab_actor.gd)
  resolves each hit once. [Handling](../../addons/addon_character_calibration/anatomy/unarmed_study.gd)
  plays the cue on contact. Fresh damage produces a scaled burst.
  The [tool](../../addons/addon_character_calibration/anatomy/tool_motion.gd)
  slows on contact and completes on its existing clock.
* In a world, enable **Esc → Player → Longer melee reach (+24 cm)**.
  The [session option](../../addons/player_runtime/session_menu.gd) starts
  off. The host resolves combat for co-op. The [world resolver](../../addons/player_runtime/world_attack.gd)
  permits actors and zombies at 1.89 m with empty hands and 3.74 m with
  tools. The [authority](../../addons/addon_coop_gameplay/gameplay_domain.gd)
  passes repair intent explicitly. Resource probes, mining prefetch
  and repairs keep 1.65 m and 3.50 m. The existing world hit response,
  Stillwood pain and impact audio and optional flesh particles remain
  in place. The lab encounter, voice bank and hand poses stay in F1.

[Contact review](../../reports/checks/20261228T101807432114Z/melee.jpg)
shows the B punch, pickaxe and hatchet above hammer, shovel and torch,
five or six ticks after an impact 1 cm inside the new limit. The earlier
[frames](../../reports/checks/20261228T101649920731Z/melee.jpg) hid much
of the punch spray behind the fist. The revised fan leaves smaller
droplets beside the hand. Large tools still obscure the face. See
the [two-handed trial](#two-handed-pickaxe) for the later pickaxe arc
and separate one-handed hatchet. These are isolated Godot frames from the
[test](../../tests/handling_study.gd). Live feel remains unreviewed.

From TerraForest with an admitted budget, use the protected command
below. Replace the last argument with `--civilian-melee-before` to
compare the old limits or `--civilian-melee-sheet` to inspect impacts.

```powershell
py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- --civilian-melee
```

The fixed fixture ran 3,136 world target requests with 6,272 scene
rays and 3,136 skin probes. It alternates local and supplied contexts.
The [first baseline](../../reports/checks/20261228T101242896304Z/console.log)
and [repeat](../../reports/checks/20261228T101334578023Z/console.log)
returned 448 hits each. The extended segment produced 896. The lab
used 2,142 ticks and 42 attempts across 14 actions. Test each 1 cm
inside the old limit, 1 cm inside the new limit and 1 cm beyond it.
Hits rose from 17 to 28. Each intended miss remained a miss.
The lab added 200 draw calls over 110,148 and 16,080 primitives over
370,743,168 in the revised review. Times are totals in ms.

| Run | World CPU / elapsed | Lab CPU / elapsed | Lab view CPU / GPU | Net lab bytes / objects | Godot peak bytes |
|---|---:|---:|---:|---:|---:|
| Old 1 | 15.6 / 25.5 | 812.5 / 852.6 | 361.4 / 2131.2 | 1814852 / 43 | 319017036 |
| Old 2 | 31.3 / 34.7 | 1125 / 859.8 | 367.7 / 2106.6 | 1814840 / 43 | 319017020 |
| [First extension](../../reports/checks/20261228T101501663630Z/console.log) | 46.9 / 56.5 | 781.3 / 940.7 | 374.4 / 2497.4 | 1845006 / 48 | 319059928 |
| [Review with menu](../../reports/checks/20261228T101807432114Z/console.log) | 46.9 / 44.2 | 1062.5 / 938.3 | 391.3 / 1938.6 | 1845230 / 48 | 322734224 |
| [Approach diagnostic](../../reports/checks/20261228T102103239056Z/console.log) | 31.3 / 31.1 | 875 / 821.2 | 360.0 / 2385.3 | 1840602 / 48 | 321503194 |
| [Final comparison](../../reports/checks/20261228T102449210258Z/console.log) | 31.3 / 33.2 | 1046.9 / 924.4 | 389.0 / 2483.7 | 1840586 / 48 | 322206900 |

The last run spent 10.6 µs per world query and 432 µs per simulated lab
tick. The world resolver and zombie picker use a controlled skin plane
and geometry fixture. They exercised seven hits through the real damage
adapter, including one unarmed strike and six wear charges. The test
also checks flesh material, damage readout, normal and repair contexts,
the live setting and its reset. Net world allocations were 176 bytes and
zero objects in each sequence. This does not measure transient allocations.

The approach diagnostic expected three misses from a 1.67 m start
and failed on C Heavy. The final check measured the head along the
sight line just before contact. A was 1.461 m away, B was 1.419 m
away and C was 1.361 m away after its longer windup. Only C hit.
All three hit from 1.50 m and missed from 1.95 m. All missed when
aimed away. The separate B boundary and wall check also passed.

The extra reactions raise draw and retained object counts. Timing varies
across runs, including higher GPU time in the final lab comparison.
Keep this uncommitted with the normal world option off. Repeat matched
output tests under stable load, check full-resolution frame timing,
world audio and live host/client behavior before changing defaults.

Preserved failed checks include a [test class name collision](../../reports/checks/20261228T101004285017Z/console.log),
a [HUD fixture type error](../../reports/checks/20261228T101053236916Z/melee.archive.json)
and a [type inference error](../../reports/checks/20261228T101649920731Z/console.log)
while wiring the menu. The protected runner rejected that review even
though its lab section finished. The corrected test requires both
sections. See [retention](../../docs/DEVELOPMENT_RETENTION.md) for the
verified compressed logs. No new saved world or scratch was needed.

### Pickaxe follow-up

The [right-handed study](#two-handed-pickaxe) above covers this request
in the F1 yard. The following describes the earlier shared grip.

The [attachment table](../../addons/addon_character_calibration/anatomy/hatchet.gd)
fits a 66.5 cm pickaxe, a 51 cm hatchet and a 74 cm shovel to the same
right-hand socket. In the top middle review frame the pickaxe head
passes across the face while the left hand is absent. Start with the
pickaxe. Preserve its existing contact at tick 50 and recovery by tick
102. Check the [handle sections](../../authoring/lab_survivor/tool_sections.gd)
for a second grip, then review the support palm against the [paired
hand standard](../../docs/PLAYER_VIEWS.md#paired-hand-standard).
Compare a clear miss, a head strike and a stone impact from fixed aim.
Check hand separation, shaft slip, framing and exactly one contact in
each view. Leave the hatchet on its one-handed stroke. The shovel needs
a separate thrust for combat and a scoop and lift for digging.

## Player melee reach

**Earlier B-only trial, 2026-12-28.** The player wanted more reach against
Zombie A. Select B Grounded with F4 in the [first-person yard](../../addons/addon_character_calibration/infected/README.md#first-person-handling).
Aim the punch at the face or the shove at the chest. Press 2 for the
hatchet. Compare against A or C after recovery. T resets the approach.
The [lab actor](../../addons/addon_character_calibration/infected/lab_actor.gd)
gives B an extra 24 cm along the sight line at the contact mark. Fists
and shoves reach 1.40 m and the hatchet reaches 1.81 m. Poses, lateral
tolerance, damage, enemy reach and other tools retain their earlier values.

The [distance check](../../tests/handling_study.gd) holds the target
still through contact and runs the yard afterward. For each action it
checks 1 cm inside and outside the previous and revised limits, an
off-axis miss and an obstructed strike. The old limits give 3 contacts.
The revised limits give 9. Each hit registers once. Head punches take
12 HP, shoves move the target without damage and hatchet hits take
42 HP with one burst. No new media was recorded. Earlier videos show
the poses and timing at the previous distances.

The two unchanged runs each used 864 ticks and 432 viewport samples
at 720 × 480. The old limits produced 478 probes, 338 guards, 44,652
draws and 146,932,378 primitives. Timings cover all 18 attempts and
the resulting reactions. All times are in ms. Memory reports the net
change in Godot bytes and the process-wide Godot peak. All runs ended
with 11 more objects.

| Limits | Million cycles | Thread CPU | Tick elapsed | View CPU | GPU | Net bytes | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Old 1](../../reports/checks/20261228T095141129522Z/console.log) | 888 | 390.6 | 358.3 | 162.2 | 585.6 | 980772 | 268979030 |
| [Old 2](../../reports/checks/20261228T095346891124Z/console.log) | 866 | 203.1 | 344.7 | 187.4 | 867.0 | 985332 | 268979030 |
| [Longer 1](../../reports/checks/20261228T095504879708Z/console.log) | 952 | 375.0 | 383.3 | 140.7 | 721.1 | 980772 | 268985613 |
| [Old, spacing diagnostic](../../reports/checks/20261228T095709305957Z/console.log) | 1119 | 515.6 | 464.9 | 170.2 | 730.8 | 985332 | 268986665 |
| [Longer 2](../../reports/checks/20261228T095853361186Z/console.log) | 1058 | 484.4 | 426.5 | 161.8 | 454.4 | 985332 | 268987045 |
| [Old, final control](../../reports/checks/20261228T100024202241Z/console.log) | 899 | 265.6 | 354.7 | 138.0 | 473.6 | 985332 | 268987073 |

The diagnostic passed the stationary tests. Its follow-up expected
misses from a 1.30 m starting gap. All three profiles hit the leaning
head. The gap between bodies at input differs from the distance to
the target at contact. The final pair kept this hit and added a 1.50 m
start. Only the longer B punch landed at 1.50 m. All missed at 1.67 m
and when turned away. The guard returned to the same rest position.

Both longer runs recorded 431 probes, 354 guards, 44,698 draws and
146,953,842 primitives with six extra reactions. The diagnostic used
336 guards. The final stationary pair took 411 µs per tick at the old
limit and 494 µs with the extension. In the separate 300-tick B approach
test the old and longer runs used 423 and 506 million cycles, 125 and
203 ms of thread CPU, 50 and 61 ms of view CPU and 178 and 217 ms of
GPU time. Both drew 15,365 calls and 51,175,042 primitives. Net bytes
were 3,556 and 3,696 with zero net objects.

Keep the trial local and uncommitted. The functional checks pass.
The extra reactions cost work, timings vary and temporary allocations
are unmeasured. Repeat on a quiet machine with matched hits and misses
to isolate the reach calculation. Confirm opening-strike feel with the
player before wider use. To repeat from TerraForest with an admitted
report budget, set `$engine` to the Godot executable and run

```powershell
foreach ($mode in 'reach-before','reach-before','reach','reach-before','reach') {
    py -3 -B tools/run_godot_check.py infected_civilian --godot $engine --isolated-render --timeout 360 --require "CIVILIAN failures=0" -- "--civilian-$mode"
    if ($LASTEXITCODE) { break }
}
```

## Zombie A vocals

**Local lab trial, 2026-12-28.** The player wanted a voice during
the approach and an audible reaction to each strike. Enter F1 and
turn on F5 in the [yard](../../addons/addon_character_calibration/infected/README.md#zombie-a-vocals).
Wait for Voice On and press T. A quiet comparison remains available
with F5 off in every style. No saved selection or world change.

* [Vocal reel](../../reports/checks/20261228T093338202091Z/zombie-a.wav)
  contains 11 edits from one nonverbal performance. The two short
  reactions are cuts of the longer pain sounds. The [source record](../../authoring/lab_survivor/vocals/source.json)
  includes the Sound prompt, timings and hash. See the [notice](../../addons/addon_character_calibration/infected/vocals/NOTICE.txt).
* [Combat replay](../../reports/checks/20261228T093338202091Z/zombie-a.mp4)
  opens on notice. The miss triggers no pain. Attacks give way to a
  head reaction at 4.48 s, a chest reaction at 6.67 s and a final
  breath at 8.88 s. The [event log](../../reports/checks/20261228T093338202091Z/console.log)
  records 269, 400 and 533 as the damage ticks. The mono replay uses
  the sampled pitch and distance at each tick. Direction and device
  latency still need live review. The later loader and MP3 exporter
  changes preserve the samples and cue rules.
* The [initial check](../../reports/checks/20261228T093052016352Z/console.log)
  showed an idle breath being cut off only 13 ticks later. A longer
  pause after notice [removed that interruption](../../reports/checks/20261228T093239929071Z/console.log).
  Direct activation took 29–36 ms. Loading a script with nested preloads
  on a worker [left 11 objects at shutdown](../../reports/checks/20261228T093550207667Z/console.log).
  The launch audit rejected starting FFmpeg directly from the test.
  The MP3 now goes through the project's bounded Python encoder.

The [gameplay checks](../../tests/zombie_voice.gd) exercise F5, idle
breath, notice, pursuit, attack, two punches, a shove, limb damage,
collapse, final hit, restart, pause and release. A muted bus isolates
the real 3D player during checks. The fixed B hatchet sequence uses
four inputs in 720 ticks and 360 viewport samples. The original and
voiced runs finished with 271 guards, 11 route units, 36,793 draws,
121,324,238 primitives and no lost ticks. One probe varied during
approach. Game-thread and viewport totals in ms exclude the separate
F5 request. Net memory and object counts are changes over the sequence.
Peak is process-wide. Transient allocations and audio thread cost are open.

| Study | Million cycles | Thread CPU | View CPU | GPU | Net bytes / objects | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|
| [Off 1](../../reports/checks/20261228T092521377877Z/console.log) | 1039 | 500.0 | 127.8 | 381.2 | 1304636 / 88 | 269020887 |
| [Off 2](../../reports/checks/20261228T092745912644Z/console.log) | 867 | 406.3 | 110.8 | 582.6 | 1300076 / 88 | 269020887 |
| [Synchronous](../../reports/checks/20261228T093239929071Z/console.log) | 1230 | 468.8 | 142.3 | 847.1 | 1313524 / 88 | 269032597 |
| [F5 1](../../reports/checks/20261228T093747557659Z/console.log) | 1166 | 578.1 | 170.7 | 874.2 | 1300452 / 87 | 269046116 |
| [F5 2](../../reports/checks/20261228T094023128064Z/console.log) | 1382 | 625.0 | 161.9 | 759.8 | 1300176 / 87 | 269046132 |

The [F5 handler](../../addons/addon_character_calibration/anatomy/yard_study.gd)
requests the [emitter](../../addons/addon_character_calibration/infected/lab_voice.gd)
and collects each sample explicitly. Requests took 150 and 149 µs.
The bank was ready in 85 and 34 ms with about 650 kB and 17 additional
objects at activation. The matched runs used more CPU and GPU time
with vocals. Keep the trial local and off by default. Isolate mixer
work, head tracking and first use on a quiet machine. Check direction
and interruption timing on a live device before wider use.

## Visible hatchet hits

**Local F1 trial, 2026-12-28.** The player wanted to see when a blow
lands. Select [B Grounded](../../addons/addon_character_calibration/infected/README.md#one-handed-hatchet)
and use 2 in first person. Compare a swing out of range with head and
chest hits. Look for a short spray from the cut and a wet cutting edge
during recovery. T clears the blade. No world or unarmed changes.

The [effect](../../addons/addon_character_calibration/anatomy/hatchet_contact.gd)
only fires when the hatchet lowers HP. The first draw after contact
samples the fitted edge once. The burst stays in world space while the
opponent moves. One reusable batch of 56 droplets lasts 20 ticks and a
local stain covers more of the bevel on successive hits. This approximates
the near surface from the struck part. It does not create persistent wounds.

* The [capture script](../../reports/checks/20261228T090922068020Z/console.log)
  needed an explicit boolean. The [first pass](../../reports/checks/20261228T090943170031Z/console.log)
  confirmed one miss, three bursts and 60 active ticks.
* The [first sheet](../../reports/checks/20261228T091011852804Z/hatchet.jpg)
  showed an overly bright spray and a faint edge. The [darker pass](../../reports/checks/20261228T091142712550Z/hatchet-contact.mp4)
  made the stain clearer. The last burst still began below the blade.
* [Projecting from the intended pose](../../reports/checks/20261228T091433174586Z/console.log)
  and [allowing more room at the neck](../../reports/checks/20261228T091615039074Z/console.log)
  both failed the registration check by showing a 13.38 px gap.

* The [corrected close-ups](../../reports/checks/20261228T091757623043Z/hatchet-detail.mp4)
  show 0.8 s per strike at normal speed. The final rendered grip sets
  the initial spray position. The [capture](../../reports/checks/20261228T091757623043Z/console.log)
  and gameplay check both measured less than 0.001 px between the
  projected source and edge on all three contacts at 720 × 480.

The [script](../../tests/hatchet_study.gd) used the same four inputs,
720 physics ticks and 360 viewport samples as the two unchanged B runs.
One miss, three hits, 58 / 32 / 0 HP at ticks 269 / 400 / 533, 271
movement guards and 11 route work units were unchanged. The final run
used 460 probes against 459 before. No ticks were lost. Times are totals
in ms. Net object and byte counts cannot measure transient allocations.

| Study | Million cycles | Thread CPU | View CPU | GPU | Draws | Primitives | Net bytes / objects | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| [Dry B 1](../../reports/checks/20261228T090417198359Z/console.log) | 887 | 406.3 | 110.3 | 1039.2 | 36537 | 121234998 | 854040 / 81 | 267904345 |
| [Dry B 2](../../reports/checks/20261228T090717324970Z/console.log) | 945 | 250.0 | 114.8 | 786.2 | 36537 | 121234998 | 858600 / 81 | 267904361 |
| [Darker 1](../../reports/checks/20261228T091219180092Z/console.log) | 973 | 359.4 | 122.6 | 526.6 | 36793 | 121324238 | 1304540 / 88 | 268990263 |
| [Darker 2](../../reports/checks/20261228T091255630911Z/console.log) | 863 | 281.3 | 128.2 | 785.3 | 36793 | 121324238 | 1299980 / 88 | 268990263 |
| [Fitted edge](../../reports/checks/20261228T091826315345Z/console.log) | 881 | 234.4 | 109.6 | 838.5 | 36793 | 121324238 | 1304636 / 88 | 269019903 |

Rendering added 256 draws and 89,240 primitives over the sequence.
Timings vary and the final pass retained seven more objects and about
440 KiB more memory. Keep the experiment in the lab. Check glancing
limb hits and turns in play. Profile the extra surface and shader costs
and repeat the matched run before considering promotion.

## One-handed hatchet

**Local lab trial, 2026-12-28.** The player preferred B Grounded for
punches. In the [F1 yard](../../addons/addon_character_calibration/infected/README.md#one-handed-hatchet)
select B with F4, then 2. Compare the right-handed chop in air and on
the approaching opponent. Original remains the default.

* [First-person replay with sound](../../reports/checks/20261228T085543958326Z/hatchet.mp4)
  shows the hold, a miss at 1.35 s and hits at 4.48, 6.67 and 8.88 s.
  The lab resolves the damage. The recording mixes the lab samples at
  their cue ticks. Live device latency and impact feel need a playtest.
* [Grip review](../../reports/checks/20261228T085912612291Z/grip.jpg)
  shows five views per row of straight hands, fitted rest, the right
  grip and that same wrist with the existing hatchet. The tool stayed
  fixed to the palm. Maximum wrist bend was 10.64 degrees.
* [First pass](../../reports/checks/20261228T085036452657Z/hatchet.jpg)
  missed the sight by 7 px and carried too far across the view.
  The [revised stroke](../../reports/checks/20261228T085257779803Z/hatchet.jpg)
  brings the edge within 0.02 px at 720 × 480. At 100 ms past the mark
  the edge had moved 24.4 cm on a miss and 3.4 cm on each hit, measured
  in camera space. Only a hit triggers the catch, recoil and pull free.
  This is an animated response to the melee test. There is no physical
  constraint between blade and opponent.

The [test](../../tests/hatchet_study.gd) used the same four inputs,
pitch changes and 720 physics ticks with 360 viewport samples. Original
registered three head hits one tick after the edge crossed the sight.
B registered head, chest and head on the crossing ticks 269, 400 and
533, leaving 58, 32 and 0 HP. Both finished with the player on 100 HP,
271 guard steps, 11 route work units and no lost ticks. Original used
459 and 461 probes. Both final runs used 459. Reset during windup,
tool changes, third person, leaving B and returning to fists passed.

Totals in ms except where indicated. Net changes exclude transient
allocation counts, which remain unknown. Peak is process-wide.

| Study | Million cycles | Thread CPU | View CPU | GPU | Draws | Primitives | Net bytes / objects | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| [Original 1](../../reports/checks/20261228T084645154774Z/console.log) | 897 | 265.6 | 120.8 | 569.3 | 36513 | 121125910 | 366780 / 71 | 267522333 |
| [Original 2](../../reports/checks/20261228T084944883772Z/console.log) | 1196 | 437.5 | 155.9 | 536.8 | 36524 | 121165376 | 366780 / 71 | 267599242 |
| [B before staging](../../reports/checks/20261228T085446063757Z/console.log) | 1130 | 453.1 | 147.5 | 511.3 | 36537 | 121234998 | 858600 / 81 | 267895497 |
| [B final 1](../../reports/checks/20261228T085828851416Z/console.log) | 955 | 437.5 | 118.3 | 761.9 | 36537 | 121234998 | 858600 / 81 | 267904041 |
| [B final 2](../../reports/checks/20261228T085935793807Z/console.log) | 1047 | 406.3 | 127.8 | 1063.6 | 36537 | 121234998 | 858600 / 81 | 267904057 |

After filming, spreading sound preparation across the draw reduced
the slowest equip tick from 15.50 ms to 5.36 and 5.09 ms. The motion,
samples and cue timing are unchanged. GPU time rose in both repeats.
Profile retained sound and feedback resources, measure transient
allocations and repeat GPU checks with live playback before promotion.
Keep this trial local and disabled by default.

TerraForest contributors with OpenAI Codex authored the
[stroke](../../addons/addon_character_calibration/anatomy/hatchet_stroke.gd)
for the requested weighted one-handed swing. New original code is
0BSD. Original motion, synthesized sounds and diagnostic recordings
are CC0-1.0. The existing model and fitted grip are unchanged.

## First-person punches

**Local F4 study, 2026-12-28. Playtest pending.** In the standalone
[yard](../../addons/addon_character_calibration/infected/README.md#first-person-handling)
press F1 with empty hands in first person. Raise them with F if needed.
Cycle F4 between movements. Face the approaching opponent without moving
the mouse. Punch with the left button, shove with the right, and let him
swipe back. T resets the encounter. Original remains the default.

The player rejected the [forward guard](../../reports/checks/20261228T081210880723Z/handling.mp4)
and reported that hits felt like misses in both directions. The original
comparison moved aim with the opponent. At fixed aim the guard shifted
a wrist 126–202 mm. A single knuckle test missed all three chest punches
and A's head punch at 1.03 m. B and C awarded head contact on a chest
attempt at 0.93 m.

The [motion](../../addons/addon_character_calibration/anatomy/unarmed_study.gd)
leaves the fitted pair untouched at rest, uses one right straight or palm
shove and retracts earlier on contact. The [actor](../../addons/addon_character_calibration/infected/lab_actor.gd)
tests the original melee reach with a jaw cutoff. A landed punch gets a
shorter [joint response](../../addons/addon_character_calibration/infected/impact.gd).
Contact has a sight tick and thump. Taking damage kicks the view, interrupts
the resting pose and briefly tints the edges. No scripted damage or mouse
input is used.

* [Early review](../../reports/checks/20261228T083329664308Z/handling.jpg)
  showed the fist still to the right. C struck a raised upper arm on the
  second swing. The old assertion expecting another headshot failed.
  The revised check requires that arm hit and the corresponding 5 HP.
* [Hands](../../reports/checks/20261228T083749237164Z/hands.jpg) show the
  unbent pair, fitted rest and right fist across five views.
* [Revised contacts](../../reports/checks/20261228T083808126928Z/handling.jpg)
  show two rows per style in F4 order, with the right wrist brought
  closer to the sight and the open left hand kept back.
* [B at fixed aim](../../reports/checks/20261228T083557334988Z/contact.mp4)
  shows a punch, shove, return punch and incoming swipe. The four cues
  follow ticks 59, 163, 256 and 286. The mixed replay verifies timing.
  Device latency and subjective impact still need live review.

Both [fixed-distance runs](../../tests/handling_study.gd) used three
360-tick exchanges plus 24 attempts of 30 timed ticks each. Each style
landed a head and torso punch at 0.68, 0.93 and 1.03 m, missed off-axis
and at 1.67 m, and had zero measured wrist deviation at rest. The
exchanges used 228 guarded movement steps and six route work units.
Probes fell from 747 to 735. C ended at 83 HP after the arm hit.
A and B ended at 76 HP. The player finished at 78 HP each time.

Totals for 1800 measured ticks and 900 viewport samples. Times in ms.
Net memory sums the six timed sections. Peak is process-wide. The
meters record net changes. Transient allocation counts remain unknown.

| Study | Million cycles | Thread CPU | View CPU | GPU | Draws | Primitives | Net bytes / objects | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| [Previous 1](../../reports/checks/20261228T082916838607Z/console.log) | 2276 | 859 | 261 | 2722 | 91703 | 306771766 | 94100 / 24 | 266088845 |
| [Previous 2](../../reports/checks/20261228T083228539941Z/console.log) | 2682 | 1125 | 391 | 1908 | 91703 | 306771766 | 94100 / 24 | 266088829 |
| [Revision 1](../../reports/checks/20261228T083421491225Z/console.log) | 2075 | 875 | 287 | 1987 | 91766 | 306894266 | 564652 / 24 | 266113582 |
| [Revision 2](../../reports/checks/20261228T083648210652Z/console.log) | 2245 | 781 | 324 | 1591 | 91766 | 306894266 | 565420 / 24 | 266123178 |

Keep the study uncommitted. Profile the first exchange's retained memory,
cue setup and audio playback, then repeat matched measurements before
promotion. These protected checks skip device playback. Original CC0-1.0
motion, impact sounds and Godot captures by TerraForest contributors with
OpenAI Codex. The linked local reports stay pinned through review.

## Playable humanoid rig

### Forearms and swim stroke

[Watch the corrected 27-second tour](../../.build/survivor-anatomy/20261228T004459678706Z/comparison.mp4).
This [isolated replay](../../reports/checks/20261228T004459678706Z/run.json)
keeps the original cameras and all 803 frames at 30 fps. Swimming starts
at 0:15, followed by the bucket, bottle, bread and book. The two actors
appear at 0:24. This CC0-1.0 capture used a temporary 6.5 MiB output cap.

Compare the [corrected arms](../../.build/survivor-anatomy/20261228T001609781697Z/comparison.mp4)
with the [earlier F2 rig](../../.build/survivor-anatomy/20261228T001121760926Z/comparison.mp4).
Both are CC0-1.0 Godot yard captures at 30 fps, with the same cameras and
timing. Watch the swim recovery and pool exit, the supporting arm during
scoop and pour at 3.5 and 6.1 s, the bottle at 9.1 s and both arms holding
the book at 10.8 s. The last shots show bread and the hatchet.

The original player fitted the forearm to the elbow each display sample.
The [F2 adapter](../../addons/addon_character_calibration/anatomy/live_survivor.gd)
copied bend parameters from the hidden hand after bypassing that step.
The wrist and prop followed the skeleton while the other end of the mesh
swung outside the cuff. It now derives both bends from the final arm
bones. Grip geometry, item targets, first-person hands and timing are
unchanged. Across 1,137 fitted hand samples the peak elbow errors in mm
were as follows. The [check](../../tests/humanoid_rig.gd) reconstructs
the centre of the elbow from the actual mesh attachment and shader
rotations. It does not measure every visible seam vertex.

| Action | Previous | Corrected |
|---|---:|---:|
| Scoop | 179.60 | 0.052 |
| Pour | 174.86 | 0.082 |
| Drink | 190.04 | 0.061 |
| Read | 184.03 | 0.001 |
| Eat | 181.31 | 0.001 |
| Hatchet | 72.39 | 0.087 |

Swimming used the open skinned hand. During recovery the wrist goal
folded the forearm back, even though bone lengths were intact. The
[stroke](../../addons/addon_character_calibration/anatomy/survivor_locomotion.gd)
now moves the upper arm and forearm together, with palm rotation on the
twist bone. The [first revision](../../reports/checks/20261228T001310886794Z/console.log)
and [transition test](../../reports/checks/20261228T001450863171Z/console.log)
still showed a 109 mm wrist jump. The [shoulder trace](../../reports/checks/20261228T001525420645Z/console.log)
located a 108 mm drop when the leg reach limit released on the bank.
The ramp now takes the weight gradually. Across entry, swimming and exit,
peak wrist travel fell from 122.8 to 77.1 mm per tick. The full stroke
peaked at 62.1 mm per tick. Peak elbow flexion fell from 140.6° to 120.7°.

The [log-only replay](../../docs/HUMANOID_RIG.md#repeat-the-comparison)
covers 960 measured ticks. Item action durations and summed wrist positions
matched in both revisions. Each run submitted 78,699 draws and 254,433,080
primitives. Net object count stayed flat. Retained bytes measure net change.

| Run | Million cycles | Thread ms | Elapsed ms | Render CPU ms | GPU ms | Retained bytes | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Previous 1](../../reports/checks/20261228T001002881686Z/console.log) | 1,115.73 | 531.25 | 446.52 | 339.85 | 3,183.95 | 50,232 | 218,109,558 |
| [Previous 2](../../reports/checks/20261228T001050846809Z/console.log) | 1,098.45 | 593.75 | 441.05 | 330.06 | 3,480.06 | 45,672 | 218,109,574 |
| [Corrected 1](../../reports/checks/20261228T001644321728Z/console.log) | 1,067.52 | 312.50 | 425.89 | 332.36 | 2,911.37 | 45,456 | 218,145,458 |
| [Corrected 2](../../reports/checks/20261228T001717054833Z/console.log) | 1,043.79 | 406.25 | 417.20 | 334.98 | 1,585.77 | 45,456 | 218,145,474 |

Total cycles fell in these trials. Reading cost varied and peak memory
rose by about 35 KiB. Keep F2 local pending performance and visual review.
The [expanded trial](../../reports/checks/20261228T001752004497Z/console.log)
and [attachment replay](../../reports/checks/20261228T001833757879Z/console.log)
passed with the same elbow check shared across tool and supply tests.
The following tour predates this correction.

### Independent movement and actor reuse

[Watch the 27-second Godot preview](../../.build/survivor-anatomy/20261227T235303046393Z/comparison.mp4)
at normal speed. The first six seconds cover stance, sprint and landing.
Punch, point and chop lead into the steps, ladder and pool. The bucket,
drink, bread and book follow at 0:17. At 0:24 a second character walks low
and stands up alongside the player. Both use the same 57-bone convention.
The [manifest](../../.build/survivor-anatomy/20261227T235303046393Z/review.json)
identifies the packaged survivor and the source files used for the render.
These are original CC0-1.0 yard captures. The water and door frame
partially conceal the legs during traversal. Visual review remains open.

The old comparison returned control to the body solver whenever a tool,
action or traversal took over. The [movement driver](../../addons/addon_character_calibration/anatomy/survivor_locomotion.gd)
now owns all 1,300 third-person ticks across seven fixed sequences, up
from 485. In the 186-tick punch, point and chop sequence, 146 ticks had
an active action. Previously only 19 of the 186 ran on the independent rig.
The [adapter](../../addons/addon_character_calibration/anatomy/live_survivor.gd)
samples the moving skeleton and applies existing grip and gesture targets
to the upper body. First person and clients subscribed to per-part pose
updates retain the shared solver. Use **V** then **F2** in the lab to
compare, and **F3** to inspect the skeleton. The switch is session-local.

The [trial](../../reports/checks/20261227T235714280428Z/console.log)
equipped seven tools, exercised eight supplies, switched bodies and cameras,
and checked all 56 weighted bones. The root has no vertex weights. Peak
changes in travel per tick stayed at 1.43, 4.77 and 6.29 mm for pelvis,
knee and ankle. The 24 flat support samples showed less than 0.001 mm
slip in the level lab walk. This result applies to that calibrated speed.

The [actor and host check](../../reports/checks/20261227T235407585492Z/console.log)
mounted the player view on a TerraForest capsule in the isolated yard.
One second of movement covered 5.5 m. The axe and punch each sent one
contact, both reach gestures recovered, and returning to the original
view succeeded. The incline check found 39 aligned foot samples on the
20° ramp. At full stair blend both feet were within 1 mm of their targets
on descent. The crouch test measured at least 315 mm knee clearance.
These checks do not exercise a saved world, network peers or an export.

The [actor factory](../../addons/addon_character_calibration/anatomy/human.gd)
shares skin resources and keeps each skeleton and motion clock separate.
With the same 960 × 720 yard view, 12 warm-up ticks and 60 measured ticks,
the actor check recorded the following totals. Time on the GPU includes
the rest of the viewport. The highest static memory reading was 219,172,647
bytes. Net object count stayed flat. Retained bytes measure net change
only and cannot quantify temporary allocations.

| Actors | Million cycles | Elapsed ms in actor loop | Render CPU ms | GPU ms | Draws | Primitives | Retained bytes |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 14.89 | 5.46 | 16.82 | 189.32 | 4,680 | 14,216,280 | 168 |
| 8 | 72.19 | 28.39 | 34.60 | 323.32 | 15,480 | 54,401,880 | 0 |
| 24 | 140.03 | 55.98 | 50.45 | 357.17 | 47,400 | 174,958,680 | 4 |

This supports prototyping one independently driven character. The actor
counts measure animation and skin rendering without pathfinding or combat.
The first live player bind took 234 ms in the trial. Keep the rig off in
normal play and uncommitted pending the performance checks below.
See the [repeat commands and spawn example](../../docs/HUMANOID_RIG.md).

#### Route cost

The [first route](../../reports/checks/20261227T234132555714Z/console.log)
attempted an unarmed action with a tool equipped. Both controls below use
the corrected tool action. The [first independent result](../../reports/checks/20261227T234603889791Z/console.log)
cost 218.6 million cycles with tools and 210.6 with the ladder. The
[first tour](../../.build/survivor-anatomy/20261227T234742272114Z/comparison.mp4)
preceded rear heel and arm swing adjustments. The first
[world capsule test](../../reports/checks/20261227T234851360623Z/console.log)
ran into the parked lab player. Moving that fixture clear restored travel.
The [blocked trial](../../reports/checks/20261227T235442937722Z/run.json)
hit the previous study's output limit before launch. The integration
allowance covers the repeated log-only checks.

Each row totals seven sequences after 12 warm-up ticks per sequence.
CPU cycles and elapsed time cover the simulation and presentation calls.
The thread clock has coarse granularity. Render CPU and GPU timings cover
the viewport, including the yard. Controls use the previous F2 driver.
Both intermediate runs include the heel and sprint changes. The final
pair also includes the incline correction.

| Log | Million cycles | Thread ms | Elapsed ms | Render CPU ms | GPU ms | Retained bytes | Peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Control 1](../../reports/checks/20261227T234216801780Z/console.log) | 1,542.67 | 718.75 | 627.14 | 540.63 | 3,107.76 | 8,400 | 217,102,026 |
| [Control 2](../../reports/checks/20261227T234252342700Z/console.log) | 1,531.77 | 765.62 | 609.49 | 491.88 | 3,545.89 | 8,368 | 217,102,026 |
| [Intermediate 1](../../reports/checks/20261227T235131743399Z/console.log) | 1,286.64 | 531.25 | 523.07 | 486.99 | 2,073.23 | 8,292 | 217,332,579 |
| [Intermediate 2](../../reports/checks/20261227T235206737822Z/console.log) | 1,392.80 | 593.75 | 552.21 | 556.31 | 2,246.97 | 8,292 | 217,332,563 |
| [Final 1](../../reports/checks/20261228T000014738682Z/console.log) | 1,417.34 | 515.62 | 565.34 | 523.31 | 4,038.77 | 8,292 | 217,372,495 |
| [Final 2](../../reports/checks/20261228T000340625073Z/console.log) | 1,364.67 | 656.25 | 544.27 | 467.10 | 3,616.69 | 3,732 | 217,372,495 |

Both controls, both final runs and the preview matched for each sequence's
tick count, summed position, action duration and traversal counters. The
final pair used fewer cycles overall. Tools took 254.4 and 213.8 million
cycles against 212.1 and 211.0 in the controls. Both final GPU totals
exceeded the controls. Peak static memory increased by 270,469 bytes.
The measurements do not establish a performance win in normal play.

The measured tool sequence changed from 33,828 to 33,822 draws and from
96,329,940 to 96,304,452 primitives. The route went from 184,554 draws
and 547,088,340 primitives to 184,548 and 547,062,852. The timings
include those output differences. All runs retained one object across
the measured intervals. Review the tool action layer in isolation and
repeat the complete route with controlled render load before promotion.

### Independent walk smoothing

[Watch the same walk before and after at 60 fps](../../.build/survivor-anatomy/20261227T233310946978Z/comparison.mp4).
The left side uses the [recorded leg poses](../../.build/survivor-anatomy/20261227T232545640568Z/review.json).
The right side uses the revised solver. Both show the independent 57-bone
rig at 1.4 m/s. The four shots show front three-quarter, profile, a closer
leg profile and rear three-quarter. All 480 ticks matched for motor path,
phase, pelvis rotation and horizontal travel, and other local bone poses
outside the legs. Each upper body rides its own pelvis height.

The hard pelvis limit and fast heel and toe transitions made the knee
snap near extension. The [driver](../../addons/addon_character_calibration/anatomy/survivor_locomotion.gd)
now blends the reach correction and samples a continuous boot arc.
Over the full eight seconds, minimum knee bend increased from 7.68° to
12.93° and the largest single-tick change dropped from 10.07° to 3.86°.
Peak changes in displacement per tick for pelvis, knee and ankle fell
from 6.11 / 25.81 / 12.70 mm to 1.45 / 4.82 / 6.29 mm. The separate
152-tick test measured 24 flat-support intervals and less than 0.001 mm
of drift per interval in the final runs. It now guards all three peaks,
knee bend and extension speed. These results cover level walking.

Runs in `reports/checks/20261227T<time>Z` used the private desktop.
The [procedure](../../docs/HUMANOID_RIG.md#repeat-the-comparison)
replays the same 150 walking ticks and 960 × 720 draws after idle.

| UTC receipt time | Solver | Idle / walk / stop M cycles | Walk elapsed ms | Render CPU / GPU ms | Peak bytes |
| --- | --- | --- | ---: | --- | ---: |
| 232242589089 | Before | 48.06 / 133.32 / 51.49 | 52.91 | 47.29 / 537.27 | 201726821 |
| 232425624313 | Before | 48.11 / 139.90 / 49.01 | 56.49 | 64.52 / 331.21 | 201726821 |
| 233151025026 | After | 53.02 / 137.30 / 47.52 | 54.01 | 50.18 / 207.54 | 201863571 |
| 233230349132 | After | 51.11 / 157.55 / 52.13 | 61.98 | 55.85 / 277.38 | 201863571 |

Travel and lens sums, 24,934 draws, 73,692,862 primitives, zero net
objects and −5,248 retained bytes matched. Transient allocations remain
unmeasured. The 180-tick mixed replay took 181.42 / 182.70 M cycles
before and 182.18 / 211.09 M after. The second trial exceeded the
baseline CPU range. Keep the rig local to the F2 comparison pending
isolated solver measurements and repeat gameplay checks. The snapshot
at 232513273668 failed on quaternion indexing before capture. The first
curve at 233009303823 and 233050643405 passed the checks but advanced
the swinging foot early. Those receipts remain available for review.

### Independent idle and walk

**Local lab comparison, 2026-12-27 UTC.** [Watch both survivors at normal speed](../../.build/survivor-anatomy/20261227T231414309605Z/comparison.mp4).
In the yard, switch to third person, select empty hands with **0**, lower
them with **F** if raised, then use **F2** while standing and walking.
The [motion driver](../../addons/addon_character_calibration/anatomy/survivor_locomotion.gd)
replaces the duplicate body solve on level ground. Other states still
use shared poses. It runs on a bare v1 skeleton without a player or skin.
The comparison clip is two uninterrupted takes. Each contains two
seconds of idle, a six-second 8.4 m walk and one second of settling.
All 270 sampled world positions matched. Each gait chooses its own
leading foot. The original is on the left.

The [isolated check](../../tests/humanoid_rig.gd) compared pelvis, chest,
head, hand and both feet to the bare skeleton. All 240 ticks matched
while the hidden original hand and pelvis stayed unchanged. Idle chest
travel exceeded 5 mm. During straight walking the right ankle moved less
than 0.002 mm per tick across 24 successive flat-support samples. This
measures level support only. It does not measure sliding during turns or
stops. The check covers direction reversal, sidesteps, F2 and F3,
two interpolated presentations per tick, first-person handoff and
the shared actions below. The bare skeleton needed to be in the scene
tree to refresh its global poses. A lateral crossover found at 23:08:44
was fixed by centring side steps. The first video at 23:11:58 failed
because the decoded left frame lacked alpha. Both halves now use RGBA.

Compare runs under `reports/checks/20261227T<time>Z` on the isolated
desktop with identical travel and camera sums. Each row measures 60 idle,
150 walking and 60 stopping ticks, each with a 960 × 720 draw. The
baseline is the rig that followed the original pose solver.

| UTC receipt time | Driver | Idle / walk / stop M cycles | Elapsed ms | Walk render CPU / GPU ms | Peak bytes |
| --- | --- | --- | --- | --- | ---: |
| 230228206432 | Follower | 44.17 / 161.93 / 46.98 | 17.24 / 64.19 / 18.80 | 48.72 / 471.88 | 200723853 |
| 230259885256 | Follower | 46.66 / 168.84 / 48.72 | 18.35 / 67.30 / 18.97 | 51.86 / 354.60 | 200723853 |
| 231115481580 | Independent | 50.50 / 140.94 / 53.26 | 20.40 / 56.47 / 21.40 | 47.45 / 495.63 | 201689983 |
| 231528145436 | Independent | 48.00 / 142.23 / 49.70 | 18.76 / 56.40 / 20.94 | 49.88 / 139.21 | 201702211 |

All four walk windows recorded 24,934 draws, 73,692,862 primitives,
zero net engine objects and −5,248 retained bytes. Transient allocations
are unmeasured. GPU time varied and thread time was coarsely sampled.
The two independent binds retained 1,547,266 bytes apiece. Walking took
fewer CPU cycles, but idle and stop increased. Keep this trial uncommitted
and disabled by default. Check reuse of stationary limb calculations
and bind preparation before repeating the same checks and visual review.
Review the handoff to equipped and traversal poses before adding more states.

For comparison, F2 off in runs `231613145136` and `231630935826` took
139.25 and 137.94 M cycles over the same walk, with 24,634 draws and
72,694,462 primitives each. The independent rig has not beaten the original
survivor. Both control runs preserved the original flat replay's camera
path, mixed replay's player endpoint and summed wrist positions.

### Initial follower comparison

**Local lab comparison, 2026-12-27 UTC. Performance and visual review open.**
The [v1 profile](../../docs/HUMANOID_RIG.md) now drives a clothed character
on the active player through `anatomy/live_survivor.gd` and `yard_study.gd`.
Select the survivor with P if necessary. Use V for third person, F2 to swap
the rendering while moving, and F3 to see the bones. Repeat with a tool
equipped. The current survivor stays the default.

The [isolated check](../../tests/humanoid_rig.gd) used the packaged
survivor with SHA-256 `8c768682bcea637bc7c24275f7effbe4fe8f3cd97a5b67560e5b9c070bcdaa5a`.
The 57 inverse binds cover 11 surfaces with 20,627 vertices and 9,103
blended vertices. All 56 joints below Root have positive influences.
The cap follows Head. The palms switch between a skinned hand and
the existing fitted mesh at the wrist. The lab tests verified both wrists,
knees, rigid transforms, punches, pointing, seven tool selections, eight
supply gestures, H01 and the anatomy reference. The motor reached the
cottage landing, climbed the ladder past 1.1 m and entered the swim lane.
The pose checks cover alignment. They cannot establish visual quality
for every gesture, transition or angle.

Matched Godot evidence from receipt `20261227T224857350241Z` is pinned
for visual review. Each column holds the same camera and animation time.

- [Stand](../../.build/survivor-anatomy/20261227T224857350241Z/standing.jpg) shows the current and rigged survivor from three angles.
- [Movement](../../.build/survivor-anatomy/20261227T224857350241Z/movement.jpg) compares walking, crouching and a hatchet swing.
- [Bones](../../.build/survivor-anatomy/20261227T224857350241Z/bones.jpg) shows the actual joint frames over the clothed survivor.
- [First person](../../.build/survivor-anatomy/20261227T224857350241Z/first-person.jpg) shows the preserved hatchet foreground.

Rejected views under the same evidence root include `20261227T224100003970Z`
(head hidden after restoring), `20261227T224201369794Z` (studio cap omission)
and `20261227T224639661112Z` (generic finger curl outside the handle).
The fixes save visibility once, attach the original cap and derive finger
frames from each fitted pose. Earlier parse failures at 22:39:49 and
22:48:32 and short traversal runs at 22:45:06 and 22:45:55 are retained.
The traversal test now accounts for the lab's 1.4 m/s walk and 0.48 m/s
stair approach. No gameplay timing changed.

### Cost of the live comparison

Receipts under `reports/checks/20261227T<time>Z` use a private desktop.
Discard the 22:35:02 and 22:36:15 controls for timing because the motor
read variable render deltas. The following runs each use 180 fixed
physics ticks and 180 draws at 960 × 720, with walking, crouching,
sprinting, jumping and stopping. Summed positions of the player and
right wrist and the endpoint matched. The character geometry changes.
The active pose path is timed separately from downstream viewport costs.

| UTC receipt time | Mode | Thread cycles (M) | Thread ms | Elapsed ms | Render CPU / GPU ms | Draws / primitives | Retained / peak bytes |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 223651813572 | Original A | 149.05 | 109.375 | 58.395 | 50.945 / 372.259 | 29526 / 88036618 | 968 / 197655295 |
| 223706273035 | Original B | 149.74 | 93.750 | 58.776 | 52.039 / 412.745 | 29526 / 88036618 | 968 / 197655295 |
| 224949067862 | Rig A | 188.34 | 109.375 | 76.347 | 72.567 / 342.509 | 29721 / 88685578 | 5080 / 200709320 |
| 225127131982 | Current | 149.63 | 78.125 | 60.359 | 53.852 / 183.928 | 29526 / 88036618 | 968 / 197970598 |
| 225140178602 | Rig B | 177.06 | 62.500 | 69.776 | 63.061 / 374.186 | 29721 / 88685578 | 5080 / 200709336 |

Each timed window retained one additional engine object. Allocation
churn is unmeasured. Initial rig creation took 146–156 ms and retained
1,395,334 bytes before the replay. Thread time is coarsely sampled and
GPU times vary. Cycles, elapsed time, memory and render CPU increased.
Keep this trial local and opt-in. Before default use or commit, reduce
the initial bind cost and duplicated pose work, then repeat the matched
checks and user review. Crowd performance, authored animation clips,
world integration of this trial and zombie conversion remain untested.
See [source and rights](../../addons/addon_character_calibration/PROVENANCE.md).

## Earlier controls and stair report

**Improved for the reproduced cases, 2026-12-21.** Local changes on
`704fdda4`, pending user review. The reported symptoms were a wheel
that changed field of view during gameplay and a mannequin that could
not walk up stairs. The exact building in the report is unknown.

## Survivor walking in TerraForest

**2026-12-27.** With the lab enabled in Last World, hold W with the
hatchet, release, then repeat with empty hands, Ctrl and Shift. Compare
the tool and visible legs in first person and the full body in third.
The motor travelled 5.5 m/s while the pose solver counted a full stride
every 1.4 metres. This produced 3.93 cycles a second, faster than sprinting
at 1.55. The hatchet also blended halfway into its sprint pose.

The [world player view](../../addons/addon_character_calibration/player_view.gd)
now applies the [survivor's walking scale](../../addons/addon_character_calibration/mannequin.gd)
once to the animation velocity and the matching carry speed. The yard
already applies the same scale to its motor. Keep motion queries, player
velocity, action clocks, sprint, ladder and swimming timing independent.

| Input | World m/s | Yard m/s | Animation cycles/s in both |
|---|---:|---:|---:|
| W | 5.5 | 1.4 | 1.00 |
| Ctrl + W | 2.6 | 0.8 | 0.57 |
| Shift + W | 9.9 | 9.9 | 1.55 |

These are full left-right cycles. The world intentionally covers more
ground than the animated stride, so a planted boot can slide in third
person. Review that tradeoff in play before changing foot placement.
The checks measure timing and joint motion. Visual acceptance remains open.

Use the protected `world_player_actions` check with `--isolated-render`
and `--world-hands --addon-defaults --traversal-only` after the separator.
The temporary test measures 60 moving ticks per case after settling,
including stops, empty hands, the hatchet and both camera modes.
The [standalone yard check](../../reports/checks/20261227T221255804672Z/console.log)
measured 1.40 m and 0.80 m in one second.

On the integration checkout, [before 1](../../reports/checks/20261227T220832242232Z/console.log)
and [before 2](../../reports/checks/20261227T220942433195Z/console.log) failed
six checks each. [After 1](../../reports/checks/20261227T221047770993Z/console.log),
[after 2](../../reports/checks/20261227T221157045107Z/console.log) and
[after 3](../../reports/checks/20261227T221332625183Z/console.log) passed
79/79 each. The walking hatchet sprint weight fell from 0.50 to zero.
Across the six land cases, 360 ticks used 352–378 million thread cycles
before and 359–369 million after. Elapsed work measured 143–149 vs
143–148 ms. Sampled thread CPU was coarse at 125–172 vs 109–188 ms.
Viewport CPU used 497–537 vs 495–543 ms and GPU 1,941–2,016 vs
1,814–1,994 ms. Different poses changed visibility by 15 draws and
4,140 primitives out of 331,270 draws and 1,075,737,383 primitives.
Both versions retained zero net objects, with net memory changes under
30 KiB and peak engine static memory between 664 and 668 MB. Concurrent
hand checks limit render timing comparisons. No speedup is claimed.

## Diagonal stair entry and held tools

**Follow-up in Last World, 2026-12-27.** After the cottage fix, walking
straight ahead still stalled on a three-wide stone stair. The newly damaged
block identified a matching flight. Its 25 cm first tread sits 38.8 cm
above the ground in the centre and 35.0 cm at both sides. The previous
30 cm support ray missed the top even though the round capsule can
climb it over several smaller movements.

The [host](../../addons/player_runtime/player_view.gd) checks the block,
quarter-height surface and uphill direction. Only that first tread can
use the extended probe up to 40 cm. The lab still sweeps at most 30 cm
and checks overhead clearance, forward travel and landing. A glancing
contact can start the climb. A sprint that overlaps the edge at clearance
height gets one shorter sweep. Ordinary obstacles retain the old limit.

For a three-wide exposed stair, run the protected `world_player_actions`
check below with `--stair-snapshot=SLOT --stair-cell=X:Y:Z` appended.
Use the middle bottom block. The test verifies a read-only session and
compares the source checksum across shutdown. The headless fixture
reproduces the rise without requiring any save.

* [Before 1](../../reports/checks/20261227T214529405650Z/console.log) and
  [before 2](../../reports/checks/20261227T214618412388Z/console.log)
  stalled in all three lanes. [After 1](../../reports/checks/20261227T215409357880Z/console.log)
  and [after 2](../../reports/checks/20261227T215525496090Z/console.log)
  climbed all three with W alone, supported for 90/90 ticks per run.
  The largest single rise was 22.4 cm or less.
* [Partial fix](../../reports/checks/20261227T215045870570Z/console.log)
  still caught some approaches. [Expanded test](../../reports/checks/20261227T215302480482Z/console.log)
  exposed two more sprint misses. [Final check](../../reports/checks/20261227T215331510284Z/console.log)
  passed 384/384 raised entries across walking, crouching and sprinting
  at 60 and 120 Hz. The 42 cm exposed stair, 32 cm wall and low ceiling
  still blocked passage.
* [Motor comparison 1](../../reports/checks/20261227T215840255120Z/console.log)
  and [comparison 2](../../reports/checks/20261227T215910555383Z/console.log)
  repeated the same 9,948 raised-entry ticks with the host resolver
  disconnected and connected. The stalled control used 1.33–1.35 billion
  thread cycles and 516–547 ms CPU. Climbing used 1.07–1.08 billion and
  422–438 ms. Neither retained objects. The paired peak was 693 MB.
  The ordinary cottage still cleared 400/400 with 5,052 supported tread
  ticks, 4,700 retained bytes and three net objects.
* [Resident comparison 1](../../reports/checks/20261227T215705491418Z/console.log)
  and [comparison 2](../../reports/checks/20261227T215753173444Z/console.log)
  each ran control, climb, climb, control on the middle lane with 30
  rendered samples per approach. The control averaged 57.0 million
  thread cycles and 210.4 ms GPU, the climb 56.7 million and 210.5 ms.
  The moving camera saw 123.2 million primitives against 121.3 million
  while blocked. Render CPU averaged 107.3 vs 106.4 ms within the
  99.5–114.2 ms control spread. Net streaming allocations varied between
  0.75 and 1.53 MB and 22–32 objects across the passes. Both sessions
  peaked at 1.07 GB of engine static memory. The runner flagged process
  RAM near 4.4 GiB. These checks cover movement and local rendering cost.
  They do not measure display pacing.

**Earlier cottage and tool checks, 2026-12-27.**

* Walk diagonally into the first riser with the lab selected. The capsule
  can touch the edge at its side while the ray along the travel direction
  still sees the ground. The [motor](../../addons/addon_character_calibration/motor.gd)
  now checks 2 cm inside the contacted edge on the same static body. The
  30 cm rise, overhead clearance and forward sweep still apply.
* Hold left mouse on a tree with the hatchet or on soil with the shovel.
  The mounted [controller](../../demo/controller.gd) used to return before
  the world polled the held button. It now runs the same tool update for
  held input and outstanding terrain strokes. Only fresh presses can
  buffer a click. Release lets the active swing finish.

Use the protected runner with `--world-hands --addon-defaults` after
the argument separator. Run `player_view_selection` headless and
`world_player_actions` with `--isolated-render`, requiring `failures=0`.
These are log-only checks. The gameplay and camera require no test flags.

* [Before 1](../../reports/checks/20261227T212412668474Z/console.log) and
  [before 2](../../reports/checks/20261227T212440770904Z/console.log)
  cleared 148/400 approaches each. [After 1](../../reports/checks/20261227T212738737324Z/console.log)
  and [after 2](../../reports/checks/20261227T213329377069Z/console.log)
  cleared 400/400 with 1.18–1.27 billion thread cycles for 11,120 ticks,
  down from 2.58–2.76 billion. The [extended check](../../reports/checks/20261227T213514585673Z/console.log)
  covers both grades, walk, sprint, crouch, 60 and 120 Hz, a low ceiling
  and a 32 cm obstacle. The [earlier timing error](../../reports/checks/20261227T213229695468Z/console.log)
  mixed a 120 Hz sweep with a 60 Hz slide. The test now verifies the engine timestep.
* [Before 1](../../reports/checks/20261227T213004331377Z/console.log) and
  [before 2](../../reports/checks/20261227T213053551019Z/console.log)
  registered one impact per hold. [After 1](../../reports/checks/20261227T213204547922Z/console.log)
  and [after 2](../../reports/checks/20261227T213340639197Z/console.log)
  delivered three hatchet contacts, eight wood and two shovel edits.
  Releasing during the final windup left no queued hit. Across 630 ticks
  the combined runs took 764–790 million cycles and 2.97–2.99 s of GPU time
  within the original ranges of 710–924 million and 2.61–3.28 s.
  Both versions retained 266 net objects and peaked near 689–691 MB.
  Extra contacts change scene work. Timings describe the whole replay.
  A [final full replay](../../reports/checks/20261227T213543179724Z/console.log)
  also passed all 192 checks, including single presses and view switches.
  The [first test draft](../../reports/checks/20261227T212903723651Z/console.log)
  called the world outside physics and is excluded from the comparison.

## Lab addon activation

On the previous build **Last World** selected the saved lab provider but
the provider mounted its full survivor and action presenter only with an
editor flag. The grip variants also depended on separate flags and shell
variables. The desktop shortcut has no role in picking an animation set.
The [host](../../addons/player_runtime/player_view.gd) reads the saved
selection, and the [lab](../../addons/addon_character_calibration/player_view.gd)
owns the character. The active lab loads its own model, grip, joint and
trouser shaders. Both playable yards use the same survivor. See the
[activation policy](../../docs/ADDON_WORKFLOW.md#normal-addon-activation).

To check the change, enable Calibration Lab in **Esc → Addons**, equip
a hatchet, switch to supplies, then return to Original. Re-enable the lab
and continue the same slot. A saved mannequin setting is respected. Select
**Human survivor** in Player to restore gestures. The replay uses an
isolated preference file, a slot existence marker and temporary worlds.
It neither opens a personal save nor changes desktop shortcuts.

* [Selection, Last World and F6](../../reports/checks/20261227T205818524643Z/console.log)
  check both saved providers, the normal saved-slot command, packaged
  model, H01 round trip and ordinary standalone yard.
* [World actions](../../reports/checks/20261227T205925250618Z/console.log)
  felled a tree with each character in three hits, eight wood and three
  durability. The same run exercised tools, digging, doors and third person.
  See [depth](../../reports/checks/20261227T204520803279Z/console.log),
  [traversal](../../reports/checks/20261227T204603898226Z/console.log),
  [water](../../reports/checks/20261227T204650465485Z/console.log)
  and [trading](../../reports/checks/20261227T204710568485Z/console.log).
* [44 equipped views](../../.build/world-hands/20261227T204742535679Z/eye-all.webp),
  [tool gestures](../../.build/world-hands/20261227T204742535679Z/tools-use.webp),
  [supplies](../../.build/world-hands/20261227T204742535679Z/supplies-use.webp)
  and [support](../../.build/world-hands/20261227T204742535679Z/support.webp)
  came from the yard. Compare the temporary forest world's
  [carry](../../.build/world-hands/20261227T205837423602Z/held-219.webp),
  [pinch](../../.build/world-hands/20261227T205837423602Z/pinch-219.webp)
  and [return](../../.build/world-hands/20261227T205837423602Z/after-219.webp).
  This [world replay](../../reports/checks/20261227T205837423602Z/console.log)
  passed 204 checks after the shared hand update.

Reproduce from TerraForest using the protected runner. The last two options
identify the test and its [storage allowance](../../docs/DEVELOPMENT_RETENTION.md#lab-addon-activation).
Normal play needs neither.

```powershell
py -3 -B tools/run_godot_check.py player_view_selection --require "failures=0" -- --world-hands --addon-defaults
py -3 -B tools/run_godot_check.py world_player_actions --isolated-render --timeout 235 --require "failures=0" -- --world-hands --addon-defaults
py -3 -B tools/run_godot_check.py world_player_actions --isolated-render --timeout 235 --require "failures=0" -- --world-hands --addon-defaults --items-only --supply-grip
py -3 -B tools/run_godot_check.py world_player_actions --isolated-render --timeout 235 --require "failures=0" -- --world-hands --addon-defaults --yard-only --supply-grip --grip-review
```

### Activation measurements

Godot 4.7.2, Forward+, isolated desktop, same existing build. Two unchanged
[yard](../../reports/checks/20261227T203341607742Z/console.log)
[controls](../../reports/checks/20261227T203407005593Z/console.log)
and [world](../../reports/checks/20261227T203432638467Z/console.log)
[controls](../../reports/checks/20261227T203721521081Z/console.log)
used all previous activation options. The previous ordinary world mount
skipped the presenter and fitted hands because the editor argument was
absent. The separate paired-hand changes landed during the first comparison.
Keep the earlier runs as historical evidence. Repeat the comparison with
the same hand implementation on both sides.

For the local-bake control, set `TF_LEFT_05B`, `TF_SUPPORT_FIT` and
`TF_PAIRED_HANDS` to `1` in the test child and append
`--lab-study-survivor --rest-grip --bread-grip --grip-fit` to the last
two checks above. The ordinary replay omits all seven settings. Both
libraries have the same [recorded hash](../../authoring/lab_survivor/README.md#survivor-shape-and-workwear).
The controls require the existing local bake. The normal game does not.

| 864 yard ticks, eight supplies | Equip Mcycles | Action Mcycles | Action CPU ms | Render CPU / GPU ms | Peak private / dedicated GPU MB |
|---|---:|---:|---:|---:|---:|
| [Local 1](../../reports/checks/20261227T205633975828Z/run.json) | 26.10 | 552.13 | 234.38 | 376.8 / 3963.1 | 1685.45 / 662.11 |
| [Local 2](../../reports/checks/20261227T205702964529Z/run.json) | 23.74 | 497.26 | 250.00 | 382.0 / 4380.4 | 1699.32 / 662.11 |
| [Packaged 1](../../reports/checks/20261227T205732343786Z/run.json) | 25.25 | 468.11 | 125.00 | 298.1 / 4382.5 | 1687.29 / 661.98 |
| [Packaged 2](../../reports/checks/20261227T205801774751Z/run.json) | 34.64 | 551.52 | 171.88 | 349.5 / 4440.8 | 1689.88 / 662.11 |

All four passed 828 checks. Each drew 143,036 calls and 433,012,700
primitives with camera hash 1089153544. Net retention was 17 objects /
63,052 bytes across equip and eight objects / 150,415 bytes across use.
Static peaks were 220,784,375 and 220,788,351 bytes respectively.
These counters measure retained objects, not total transient allocations.
The control spread was about 11% for both action cycles and GPU time.

For the two inventory transactions in the temporary world, the first
[control](../../reports/checks/20261227T205343034325Z/console.log)
and [packaged run](../../reports/checks/20261227T205503713411Z/console.log)
matched on 171,944 draws, 597,152,900 primitives and 153 net objects.
The calls took 254.54 / 217.34 million thread cycles, 404.4 / 336.4 ms
render CPU and 2881.2 / 2837.4 ms GPU, retaining 5,680,212 / 5,605,216
bytes. The [second control](../../reports/checks/20261227T205423822704Z/console.log)
and [second packaged run](../../reports/checks/20261227T205543747374Z/console.log)
finished the same transactions with different streaming work.

The functional checks passed. Equip cost and GPU timing remain mixed under
concurrent load. Repeat with the paired-hand revision fixed and the GPU idle
before committing. Keep this in the locally selected lab. Original remains
the default. Exported gameplay and multiplayer were outside this check.

## Left hand support

**One fitted pair, visually approved 2026-12-28.** The [pair builder](../../addons/addon_character_calibration/anatomy/survivor_hands.gd)
reflects the completed right fit once. Both hands share the same two UV
sets, flex weights and palm material. The [yard](../../addons/addon_character_calibration/anatomy/yard_study.gd)
has no hand selector. See the [standard](../../docs/PLAYER_VIEWS.md#paired-hand-standard)
and the [isolated commands](#paired-hand-review).

Review the [five angles](../../.build/survivor-anatomy/20261227T205522847922Z/paired.webp)
with left above right, then the [palms](../../.build/survivor-anatomy/20261227T205957347507Z/02-rest.webp),
[webs](../../.build/survivor-anatomy/20261227T205957347507Z/03-web.webp)
and [thumb edges](../../.build/survivor-anatomy/20261227T205957347507Z/04-thumb.webp).
The outer thumb contours still look angular in close-up. The
[food pose](../../.build/survivor-anatomy/20261227T205957347507Z/05-food.webp)
exposes the pinch and receiving grip without props. The user approved
this shape. Keep the thumb contours fixed when changing materials or
animation unless a separate sculpt is approved.

Set `TF_SUPPORT_REVIEW=1` for the paired proof in place of
`TF_PALM_REVIEW`. Use `TF_ARM_REVIEW=0` for
[pour](../../.build/survivor-anatomy/20261227T205251038749Z/pour-84.webp),
[bean](../../.build/survivor-anatomy/20261227T205251038749Z/217-40.webp)
and [berry](../../.build/survivor-anatomy/20261227T205251038749Z/219-40.webp)
views. Use 1 for eye views, 2 for sequences and 3 for timings.
The [six contact samples](../../reports/checks/20261227T205251038749Z/console.log)
each kept all 112 nail and thumb seam copies together at rest, at full
blend and under shader flex. The largest bucket gap was 0.32 mm.
The bean overlapped the thumb by 0.62 mm and the berry overlapped the
index pad by 0.16 mm after flex.

The [first wrist check](../../reports/checks/20261227T205016646777Z/console.log)
measured a 0.0018 mm difference against the independently imported left
mesh. The [current check](../../reports/checks/20261227T205522847922Z/console.log)
requires both wrist and web anchors to match the right input exactly
after reflection and stay within 0.002 mm of the corresponding imports.
The [closed grip](../../reports/checks/20261227T205208370963Z/console.log)
failed against the free palm and little finger. The shaft bake uses the
unexpanded palm and a different little finger curl (58.19 mm chain
versus 61.19 mm free). The [shaft test](../../reports/checks/20261227T210015315751Z/console.log)
checks all 75 links, girth, palm coverage and UVs against the [bake inputs](../../authoring/lab_survivor/bake_hatchet.gd).
This preserves the fitted grip. It does not resolve that length difference.

The [index test](../../reports/checks/20261227T205747170940Z/console.log)
found no open, inverted or zero-area triangles. The [thumb test](../../reports/checks/20261227T205723359544Z/console.log)
measured 3.96 levels of web contrast against a 4.5 limit. The
[punch replay](../../reports/checks/20261227T205403216944Z/console.log)
passed. Repeating the five palm poses reproduced every image hash.

#### Paired hand cost

Use support mode 3 above. Setup is the median of five batches of four
pairs, four tool grips and twelve gestures. The pose loop repeats 60
inputs 24 times, retaining 160 bytes and zero objects. Scoop, pour, bean
and berry took 532 ticks, 33,296 draws, 80,006,496 primitives and five
net objects in every run. Memory reports show net retained bytes for
the actions and the engine's peak static memory for the process.

| Run | Setup Mcycles | Pose Mcycles | Action Mcycles | Render CPU ms | GPU ms | Retained KiB | Peak MiB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [Baseline 1](../../reports/checks/20261227T203830913686Z/console.log) | 307.21 | 28.81 | 241.16 | 201.44 | 2361.58 | 459.19 | 249.87 |
| [Baseline 2](../../reports/checks/20261227T203857773263Z/console.log) | 333.85 | 33.74 | 259.40 | 201.40 | 2400.75 | 459.19 | 249.87 |
| [Fitted 1](../../reports/checks/20261227T210044990499Z/console.log) | 135.89 | 50.62 | 252.39 | 202.11 | 2051.70 | 381.01 | 222.76 |
| [Fitted 2](../../reports/checks/20261227T210110397517Z/console.log) | 131.00 | 40.47 | 250.60 | 219.67 | 2085.24 | 380.85 | 222.76 |

Setup improved. The action totals fell within the baseline cycle range,
but pose cycles rose in both launches. Render CPU time rose in the repeat.
A [busier pass](../../reports/checks/20261227T205841719640Z/console.log)
measured 359 Mcycles. The [first paired cameras](../../reports/checks/20261227T205648637526Z/console.log)
also showed draw-order bias.

**2026-12-28 matched checks.** From TerraForest run the [paired proof](#paired-hand-review)
with only `TF_PAIRED_COST_ONLY=1` set for empty hands. For contacts set
only `TF_SUPPORT_REVIEW=1` and `TF_ARM_REVIEW=4`. Both checks require
storage admission and write logs only. Both use the same camera, yard,
mesh positions and wrist transforms. The control restores the original
vertex format and joint material for testing. The pose solver and wrist
and elbow calculations are unchanged from `9eeff522`.

The [short](../../reports/checks/20261227T221043202829Z/console.log)
and [repeat](../../reports/checks/20261227T221107538326Z/console.log)
comparisons disagreed. Each of the next four runs compared 32 pairs of
identical controls followed by 32 control and fitted pairs, reversing
order on alternate pairs. All 480 transforms matched. Across the
[first](../../reports/checks/20261227T221200624189Z/console.log),
[second](../../reports/checks/20261227T221232174201Z/console.log),
[third](../../reports/checks/20261227T221307980430Z/console.log)
and [fourth](../../reports/checks/20261227T221528765796Z/console.log)
runs, each side solved 184,320 poses. The fitted pair took 5,661 Mcycles
against 5,681 Mcycles, a 0.35% difference inside the 2.12% control
variation. Thread CPU totals were 2,188 and 2,281 ms respectively.
The matched blocks retained zero bytes and zero objects. Peak engine
memory was 223.21 MiB in the first three runs. No reproducible CPU
increase remained in the pose loop.

The [contact render](../../reports/checks/20261227T221444549314Z/console.log)
and [repeat](../../reports/checks/20261227T221553130517Z/console.log)
each used two cameras with six passes of 64 measured frames per pose.
Each camera drew 59 calls and 140,612 primitives for the bucket or
136,780 for the food. Averaging the paired median GPU difference over
both camera orders, the scoop took an extra 0.0040–0.0050 ms against
0.001 ms control variation. The other poses varied more widely.
[Skipping unused samples](../../reports/checks/20261227T221734323742Z/console.log)
and [sharing one grip material](../../reports/checks/20261227T221852034960Z/console.log)
failed to remove the increase. Neither experiment changed the approved
hand assets or remains active.

The [independent mesh buffers](../../reports/checks/20261227T222036487031Z/console.log)
and [empty hands](../../reports/checks/20261227T222124715516Z/console.log)
repeat avoid reusing one buffer on the control cameras. One scoop pair
matched and the second still cost 0.0045 ms more. Both berry pairs
cost 0.0045 ms more against 0.0005 ms between controls. On 2026-12-28
the user accepted that measured cost as a one-time exception for these
approved hand visuals and requested publication. Future material changes
should repeat the same contact test and compare the resulting images
with the approved hashes. Retain the evidence with its receipts until
archive capacity permits. The GLB and closed tool bake are unchanged.

### Mirrored 05B arm and hand

The following captures and flags document the earlier approval. Use
the commands above for the current pair.

**Visually approved by the user, 2026-12-27.** Compare the [previous lift](../../.build/survivor-anatomy/20261227T195647357614Z/219-40.webp)
with the [new lift](../../.build/survivor-anatomy/20261227T200144263846Z/219-40.webp).
The trial reflects the complete right wrist-space skin and normals,
reverses triangle winding and keeps the index and thumb seams. It changes
the first-person reach and roll, ending the bite farther from the lens.
The [first attempt](../../.build/survivor-anatomy/20261227T195807263109Z/219-47.webp)
cut into the wrist. The [revised sequence](../../.build/survivor-anatomy/20261227T200033741363Z/219.webp)
shows nine samples from approach through recovery. At tick 40 the wrist
bend fell from 39.16 to 12.88 degrees. Review the [bean](../../.build/survivor-anatomy/20261227T200144263846Z/217-40.webp)
and [pour](../../.build/survivor-anatomy/20261227T200144263846Z/pour-84.webp) too.

The archived [contact views](../../.build/survivor-anatomy/20261227T200128815801Z/219-40.webp)
used the approved fit. The [contact check](../../reports/checks/20261227T200128815801Z/console.log)
compares each chain with its reflected bind shape. The bean overlaps
the thumb by about 0.62 mm. The first [oversize sheet](../../reports/checks/20261227T195612389091Z/console.log)
was rejected before saving. A [storage refusal](../../reports/checks/20261227T200047205522Z/run.json)
preceded the final per-review accounting. The [count](../../reports/checks/20261227T200413078646Z/console.log)
and [shape](../../reports/checks/20261227T200730077953Z/console.log) benchmark
parse errors were fixed with explicit integer types.

The [first alternating test](../../reports/checks/20261227T200750338842Z/console.log)
showed extra setup work for 3,087 left vertices versus 2,126. The revised
fit shares the reflected arrays across gesture builds and uses the right
hand's recorded seam indices. Keep the study opt-in until other gestures
and normal gameplay have been reviewed.

The final isolated runs alternated [control A](../../reports/checks/20261227T201247236746Z/console.log),
[mirror A](../../reports/checks/20261227T201313010132Z/console.log),
[mirror B](../../reports/checks/20261227T201344635373Z/console.log) and
[control B](../../reports/checks/20261227T201417081528Z/console.log).
Each also timed both setups in alternating batches of 12 pairs and 36
gestures. Median setup cycles in millions were 100/99, 101/96, 167/133
and 148/131 respectively, control first. The food and bucket actions
covered 532 ticks per run with the forearm held at 26 cm. Peak berry
wrist bend fell from 50.10 to 24.83 degrees. The left mesh returned to
rest and inventory revisions were unchanged.

| Total per run | Control A / B | Mirror A / B |
|---|---|---|
| Sample and present, million thread cycles | 254 / 286 | 239 / 293 |
| Viewport CPU, ms | 224.9 / 225.5 | 214.7 / 227.5 |
| Viewport GPU, ms | 1930 / 1880 | 1376 / 1700 |
| Draw calls | 33,296 | 33,296 |
| Primitives | 79,156,444 | 80,006,496 |
| Net objects | 8 | 8 |
| Retained bytes | 474,071 / 474,071 | 474,023 / 474,039 |
| Process peak bytes including both setup variants | 231,178,110 | 231,178,110 |

The denser mesh adds 1.07% more primitives. Mean CPU and GPU totals
did not rise. The 32 million cycle control spread limits detection of
small changes to individual ticks. GPU times varied with load. These
results cover the isolated study only.

The final [first-person lift](../../.build/survivor-anatomy/20261227T201450563345Z/219-40.webp),
[contact sheet](../../.build/survivor-anatomy/20261227T201509249788Z/219-40.webp)
and [sequence](../../.build/survivor-anatomy/20261227T201527067496Z/219.webp)
retain the approved pose. All 24 frame, fingertip and fit log lines match
the approved run. The renders have minor pixel differences. Across 18
images the largest per-channel mean absolute difference was 0.665 out
of 255. Original study code is 0BSD and pose data is CC0-1.0, developed
with OpenAI Codex using the existing TerraForest survivor.

### Previous contact study

**Rejected by the user, 2026-12-27.** The contact changes left larger
visible problems unresolved. Keep the comparison disabled. Review the
whole hand, including the palm texture, finger silhouettes and dark
fingertips, before proposing another fit.

The bucket used one point for the palm and
left daylight beneath the fingers. The food pinch lengthened the thumb
centreline from 61.97 to 82.34 mm. The [new poses](../../addons/addon_character_calibration/anatomy/right_straight.gd)
keep each section length and seat the two existing portions independently.
Only the loaded fingers on the cached target mesh lose passive flex.
The [first trial](../../reports/checks/20261227T193324844306Z/console.log)
still let the wrist shader pull the middle pad 4.03 mm away in a scoop
and push the ring pad 2.55 mm through the floor in a pour.

Each row links isolated Godot views of the back, thumb side, little side,
fingertips, palm and first-person camera. Close-ups use wrist-space
copies at the indicated tick. The last panel includes the original scene.

| Action | Original | Trial |
|---|---|---|
| Scoop 63 | [Before](../../.build/survivor-anatomy/20261227T192853903297Z/scoop-63.webp) | [Support](../../.build/survivor-anatomy/20261227T193521841183Z/scoop-63.webp) |
| Pour 84 | [Before](../../.build/survivor-anatomy/20261227T192853903297Z/pour-84.webp) | [Support](../../.build/survivor-anatomy/20261227T193521841183Z/pour-84.webp) |
| Bean 28 and 40 | [Take](../../.build/survivor-anatomy/20261227T192853903297Z/217-28.webp), [lift](../../.build/survivor-anatomy/20261227T192853903297Z/217-40.webp) | [Take](../../.build/survivor-anatomy/20261227T193521841183Z/217-28.webp), [lift](../../.build/survivor-anatomy/20261227T193521841183Z/217-40.webp) |
| Berry 28 and 40 | [Take](../../.build/survivor-anatomy/20261227T192853903297Z/219-28.webp), [lift](../../.build/survivor-anatomy/20261227T192853903297Z/219-40.webp) | [Take](../../.build/survivor-anatomy/20261227T193521841183Z/219-28.webp), [lift](../../.build/survivor-anatomy/20261227T193521841183Z/219-40.webp) |

The earlier paired proof used separate processes to compare support
fits before the hand switches were removed. The
one-time allowance was 10 MiB of captures and 2 MiB of reports. Retain
by receipt until visual review and then archive together.
The [final check](../../reports/checks/20261227T193521841183Z/console.log)
estimated pad separation after shader flex from hand vertices against
the floor or convex food face planes. At the sampled frames the bucket
range was 0 to 0.44 mm, bean −0.21 to −0.18 mm and berry 0.30 to 0.43 mm.
Negative values indicate slight overlap. Inventory revisions and the
restored left mesh passed. These samples do not certify every transition.
The [first](../../reports/checks/20261227T192944342824Z/console.log) and
[second](../../reports/checks/20261227T193000194126Z/console.log) setup
timings varied substantially. Before committing, review release motion,
check for a pop when flex weights switch, and compare paired setup, CPU,
GPU and memory costs under matched load.

## Paired hand review

**Approved geometry preview, 2026-12-27.** Isolated Godot checks reproduced
the flattened little pads. The [baseline](../../.build/survivor-anatomy/20261227T191230571496Z/paired.webp)
measured 8.61 mm left and 5.14 mm right. A [repeat](../../reports/checks/20261227T191255862712Z/console.log)
produced the same sheet. Applying the right [whole-section bend](../../addons/addon_character_calibration/anatomy/hand_rest.gd)
to both hands restored 12.43 mm on each. The [trial](../../.build/survivor-anatomy/20261227T191946215466Z/paired.webp)
shows rounder tips and a fuller curve below each little knuckle. Both
outer palms measure 15.39 mm flare and 4.61 mm relief. The wrist and web
anchors stayed fixed. The [eye view](../../.build/survivor-anatomy/20261227T191946215466Z/current_eye.webp)
shows very little of the left hand. The index and thumb still differ.

The [first attempt](../../reports/checks/20261227T185837547145Z/run.json)
stopped at storage admission. The approved review used a one-time allowance
of 5 MiB scratch and 1 MiB reports. No shared defaults changed. Keep
receipt-owned proof sets pinned until the live review is complete, then
archive them with the matching reports. With storage admitted, run from
TerraForest in a fresh PowerShell session.

```powershell
function Invoke-PairedHandReview {
    py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 210 --require "CALIBRATION failures=0" -- --yard-review --survivor --study-survivor --hands-05b --proof
}
Invoke-PairedHandReview
$env:TF_PALM_REVIEW = 'poses'
try { Invoke-PairedHandReview } finally { Remove-Item Env:TF_PALM_REVIEW }
```

Check each receipt for private desktop isolation. Under
`.build/survivor-anatomy/<receipt>/`, compare `paired.webp` (current 05B,
left above right, back through pads in [standard order](../../docs/PLAYER_VIEWS.md#paired-hand-standard))
and `current_eye.webp` (same pose in the yard). The second command
records the current hands from the front, at rest, across the web, at
the thumb and in the food pose. Both commands use the same fitted pair.

**Historical comparison.** The [supply replay](../../reports/checks/20261227T191706265294Z/console.log)
passed 721 checks with the former environment setting and `--rest-grip`.
It covered 37 items and 11 poses in the shared checkout. Keep the change
opt-in pending visual review of bucket and food support through release.
No thumb-placement change is part of this comparison.

**Cost check.** Seven interleaved runs (28 batches per shape, 32 pairs
of meshes per batch) averaged 89.29 vs 84.26 ms of thread CPU per batch
for control vs trial. Median retained bytes were 3,032 for both. The
1,440-pose checks retained 160 bytes and zero objects each. Both rendered
1,590 draws and 5,802,480 primitives per 30 frames. Peak static memory
matched within each run. Whole-viewport GPU times in sequential batches
varied widely (means 42.46 vs 49.10 ms per 30 frames), so measure both
views on the same frames before attributing cost to the hand.

For the [paired yard](../../reports/checks/20261227T192228876562Z/console.log)
and [repeat](../../reports/checks/20261227T192341342890Z/console.log),
also set `TF_PAIRED_COST_ONLY=1` for the trial command. This returns
before saving images. The [first](../../reports/checks/20261227T192157091708Z/run.json)
and [repeat](../../reports/checks/20261227T192313773942Z/run.json)
admission failures preceded the zero-scratch retries as other captures
arrived. Each camera drew 64,186 primitives. Two matching controls and
four alternating comparisons per run used 64 frames each. Median paired
deltas ranged from −0.006 to +0.006 ms. Averaging the two camera orders
gave +0.00025 and +0.00075 ms, within 0.001 ms of the control pairs.
This rules out a sustained 0.01 ms shift in these samples. Individual
spikes also occur with identical meshes. No tail-latency or FPS gain claimed.

## Playable survivor

**Rebuilt, pending playtest review.** Open [yard.tscn](../../addons/addon_character_calibration/yard.tscn)
with F6. Compare **P** in first person, **F** for lowered or raised hands
and **V** from behind. At **0**, cycle the rack with **Y**. Travel to **8**
or **9** and switch while hanging or swimming. The same choice is available
under [Player](images/survivor-options.jpg) when the lab addon is active
in a world. Original remains the world default.

### Standing survivor at station 1

The fixed survivor in [the study yard](../../addons/addon_character_calibration/yard.study.tscn)
kept the H01 wrist rotations because it never received another full pose
after the mesh swap. The [course](../../addons/addon_character_calibration/course.gd)
now requests the survivor rig before the first rest pose. Both palms
face the thighs and both thumbs point forward. Each wrist moves 39 mm
inward and 17 mm down. The first-person hand and item poses are unchanged.

| Godot view | Previous | Revised |
|---|---|---|
| Rear | [H01 pose](../../.build/survivor-anatomy/20261222T185139677231Z/rear.webp) | [Human pose](../../.build/survivor-anatomy/20261222T185242186465Z/rear.webp) |
| Front oblique | [H01 pose](../../.build/survivor-anatomy/20261222T185139677231Z/front.webp) | [Human pose](../../.build/survivor-anatomy/20261222T185242186465Z/front.webp) |

Run the isolated 05B command below with `--standing-hands` to capture
the exhibit before any further pose update. The test checks the cuff
and elbow joints, palm axes and five fingertips on each hand. Both
original runs ([A](../../reports/checks/20261222T185139677231Z/console.log),
[B](../../reports/checks/20261222T185155774740Z/console.log)) reproduced a wrist
rotation error of about 144° relative to the lowered player hands.
The [first](../../reports/checks/20261222T185223999765Z/console.log) and
[second](../../reports/checks/20261222T185242186465Z/console.log) revised runs
produced identical images. A headless comparison measured 0° error.

For 120 creations and 240 visibility toggles per warm batch the study
used 56.0–57.6 million thread cycles before and 46.8–58.5 million after.
Both retained zero bytes and zero objects after warmup. Peak static
memory was 127,019,963 and 127,023,510 bytes respectively. Per 30 frames
the rear and front views kept 1,980 and 2,520 draws and 6,531,900 and
7,985,820 primitives. Rear CPU/GPU totals were 7.50–14.47/27.49–27.51 ms
before and 7.91–8.21/27.54–27.67 ms after. Front totals were
8.85–10.47/87.41–107.98 ms before and 13.69–13.79/37.58–62.55 ms
after. Timing remains mixed. Keep this local to the lab pending review.

### 05B empty hands

**Playable study, visual review pending.** The player preferred 05B's
low right hand and barely visible left knuckles after rejecting poses that
looked aggressive. Run [yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
with F6 and the [study bake](../../authoring/lab_survivor/README.md#survivor-shape-and-workwear)
present. Select the human with **P** if needed, raise empty hands with
**F** if lowered and walk with **W** at station **4** (**Alt + 4**
with the belt). The revised index and thumb are active immediately.
H01, third person, climbing and swimming keep their poses.

#### Study survivor defaults

The [shared player](../../addons/addon_character_calibration/player_view.gd)
now loads [the current hands](../../addons/addon_character_calibration/anatomy/survivor_hands.gd)
when the study human is selected. Previously the preview scripts pressed
**U** and the player started with the legacy hands. The hatchet already
had the refitted right grip but selecting any item restored the old left
mesh. The relaxed left hand now stays visible with the hatchet.

In the study yard start empty, select **2**, then **8** and punch.
Check that the fitted pair returns. **O**, **N** and **U** no longer
select hand variants. The following measurements predate consolidation.

Protected headless checks loaded both standalone scenes and mounted
the player on a separate character body. The empty right hand retained
vertex and UV hashes 2998750517 and 3928327924 from the previous **U**
selection. Before the [thumb correction](#shared-thumb-skin), equipping
the hatchet kept the right grip hashes 2234605875 and 579177334.
Only the free left hand changed in that pass, from 335961540 to
4035325761. The checks also covered H01, punches and comparison keys.
The installed component kept its original meshes without the study flag.

Two headless human selections with manual **U** took 222 and 234 ms
including the standing reference. Automatic selection took 198 and
211 ms, adding two net objects and 1,652 retained bytes. The 360-tick
empty, carry, sprint and empty sequence took 72.45 and 68.45 ms before
and 63.13 and 59.29 ms after. Peak bytes rose from 213,597,489 to
213,642,080. All four player endpoints and wrist ranges matched.

On the isolated hatchet route below, the [first check](../../reports/checks/20261222T210733477141Z/console.log)
failed on an obsolete test constant. After correcting that reference,
[A](../../reports/checks/20261222T210836751335Z/console.log) and
[B](../../reports/checks/20261222T210855609781Z/console.log) passed with no
comparison keys needed to set up the grip. Totals were 349.13 and 352.96
million cycles, 140.63 and 144.94 ms elapsed, 108.87 and 116.51 ms
viewport CPU, 597.35 and 581.19 ms GPU. Each had 46,777 draws, 59,672,826
primitives, 2,232 retained bytes and no net objects. Peak was 196,464,059
bytes. Compare against refit A and B below. Rendered CPU work rose
despite lower headless times. Keep the trial local while investigating
this difference, allocation churn, packaging and actual world play.

A separate check caught a stale right hand between unequipping and
the next physics tick. Both repeated switches reproduced it. The
[mesh selection](../../addons/addon_character_calibration/mannequin.gd)
now runs immediately on an equipment change too. Both switches and
all three empty belt slots passed before the next tick. The final
[A](../../reports/checks/20261222T211308055911Z/console.log) and
[B](../../reports/checks/20261222T211325057956Z/console.log) took 337.70 and
332.67 million cycles, 136.66 and 132.87 ms elapsed, 109.40 and
109.14 ms viewport CPU, 654.39 and 458.56 ms GPU. Draws, primitives
and net objects matched. Both retained 6,792 bytes, peaking at
196,481,292 bytes. The rendered CPU increase remains open.

#### Hatchet carry

**Local first-person study, visual review pending.** Start
[yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
with the human in first person and hands raised. Select **2** on the
TerraForest toolbelt. Walk along **Alt + 4** with **W**, hold **Shift**,
then release both. Watch the grip and the leading corner of the blade in
the [six-second playback before the contact refit](../../.build/survivor-anatomy/20261222T204706053092Z/hatchet.webp).
See the [current close-up](#hatchet-palm-and-fingertip-contact) for the fingers and thumb.
The Godot 4.7.2 perspective camera uses 75° vertical FOV at 960 × 540.
Each phase lasts 90 simulation ticks at 60 Hz. The compact recording
shows 30 frames per second at normal speed. The loop cuts back to the start
of the trail after the hand settles.

| Frame reference | What to watch |
|---|---|
| [Standing](../../.build/survivor-anatomy/20261222T204706053092Z/stand.webp) | The shaft passes through the curled fingers. Breathing moves the wrist a few millimetres. |
| [Walking](../../.build/survivor-anatomy/20261222T204706053092Z/walk.webp) | The wrist follows the gait. The tool head trails the swing. |
| [Sprinting](../../.build/survivor-anatomy/20261222T204706053092Z/sprint.webp) | The grip drops and the tool tips forward. |
| [Braking](../../.build/survivor-anatomy/20261222T204706053092Z/brake.webp) and [settled](../../.build/survivor-anatomy/20261222T204706053092Z/stop.webp) | The arm carries forward briefly, then returns to rest. |

The old wrist stayed fixed in camera space through all four phases.
The rack used the centre of the bounds even though the handle curves.
[Hatchet](../../addons/addon_character_calibration/anatomy/hatchet.gd)
uses the tangent between two cross sections and fits the existing grip
mesh at 51 cm overall tool length. This size is for the study only.
The [first fit](../../.build/survivor-anatomy/20261222T201519897852Z/sprint.webp)
put the hand behind the belt and bent the wrist up to 65°. The
[second fit](../../.build/survivor-anatomy/20261222T201621360899Z/sprint.webp)
brings the elbow out and the wrist into line. Across the corrected run the
worst bend was 17.6°, the largest wrist step was 8.0 mm, and the blade's
lower corner stayed at or beyond 63.5% of the screen width. The hand
and hatchet share a fixed transform. There is no strike or damage yet.

The [previous playback](../../.build/survivor-anatomy/20261222T202511390379Z/hatchet.webp)
showed the back of the hand to the player. The generic closed hand
was mirrored in local Z relative to the open right hand. Its thumb
and index curled away from the player. Only the study hatchet now
undoes that reflection on a cached copy. It turns the wrist around
the shaft and compensates at the socket to preserve the tool path.
In [the corrected grip](../../.build/survivor-anatomy/20261222T204706053092Z/stand.webp)
the thumb crosses the near side of the shaft. Over 360 ticks the thumb
and index tips stayed at least 20 and 25 mm toward the camera from the
shaft axis. Switching tools and returning from a climb or swim also
check the selected mesh. Other rack items keep their original grip.

The [belt adapter](../../addons/addon_character_calibration/anatomy/study_belt.gd)
uses the real HUD view, slot icons, equip methods and native inventory.
The first seven slots hold one of each rack item. **8**, **9** and
**0** return to empty hands. Wheel or number keys select a slot. **Y**
cycles rack samples, **H** hides both readouts, and **Alt** routes the
wheel to FOV and digits to stations. The ordinary yard keeps its original
controls, as does the study when the belt is unavailable. The trial does
not connect the rack to a profile, world inventory or drop system.
See [provenance](../../addons/addon_character_calibration/PROVENANCE.md).

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 150 --require "CALIBRATION failures=0" -- --yard-review --survivor --study-survivor --hands-05b --hatchet-study
```

Append `--compact` for a 30 fps movie, `--proof` for five movement stills,
the grip close-up and matching grey, skin and wrist views, or
`--no-captures` for timings. The default records at 60 fps.
The [first movie attempt](../../reports/checks/20261222T201844575852Z/console.log) returned zero viewport
timestamps during continuous readback. The [corrected movie](../../reports/checks/20261222T204706053092Z/console.log)
and [timed run](../../reports/checks/20261222T204648698483Z/console.log) use the same inputs. Only the
timed run checks CPU and GPU timestamps. Both exercised ten slots,
wheel wrap, empty-hand recovery, punch cancellation, the H01 switch
and stowing for swimming and ladders. Saved images and script hashes
are in the [manifest](../../.build/survivor-anatomy/20261222T204706053092Z/review.json).

Totals over 360 ticks on the RTX 4050 Laptop GPU follow. The first
two runs used the original runtime at `7006e180` with the same route
and capture harness. The timed section covers lab advance and presentation.
All four phases ended at the same player coordinates in each run.

| Run | Thread cycles | Elapsed ms | Viewport CPU / GPU ms | Draws / primitives | Retained / peak bytes |
|---|---:|---:|---:|---:|---:|
| [Original A](../../reports/checks/20261222T201348313397Z/console.log) | 467,543,397 | 199.72 | 131.04 / 314.92 | 16,537 / 59,007,186 | 884 / 188,209,868 |
| [Original B](../../reports/checks/20261222T201431251020Z/console.log) | 264,828,048 | 103.98 | 64.36 / 308.69 | 16,537 / 59,007,186 | 884 / 188,209,868 |
| [Carry and belt A](../../reports/checks/20261222T201739677088Z/console.log) | 362,925,435 | 144.81 | 114.97 / 320.43 | 46,777 / 59,672,826 | 1,460 / 196,259,237 |
| [Carry and belt B](../../reports/checks/20261222T202444502453Z/console.log) | 378,384,189 | 153.39 | 104.62 / 293.72 | 46,777 / 59,672,826 | 2,232 / 196,262,749 |
| [Corrected grip A](../../reports/checks/20261222T204648698483Z/console.log) | 308,950,098 | 121.70 | 95.55 / 689.35 | 46,777 / 59,672,826 | 2,232 / 196,296,115 |
| [Corrected grip B](../../reports/checks/20261222T204736684411Z/console.log) | 314,392,401 | 124.02 | 92.70 / 664.65 | 46,777 / 59,672,826 | 2,232 / 196,296,115 |

There was zero net object growth during each measured sequence.
Separate protected headless runs took 51.33 and 52.77 ms before,
73.58 and 58.91 ms after. The idle arm now updates during breathing.
The belt trial adds 84 draws per frame. Correcting the hand kept the
same draws and primitive count as the two earlier belt runs. Measured
GPU times were higher on both later runs. Repeat both grips back to
back under matched GPU conditions before drawing conclusions. The
timed route starts after the first mesh fit, which creates one cached
surface. Allocation churn and the separate HUD contribution
remain unresolved. Keep the trial in the study yard. Before
normal play, compare both poses with the same belt, measure allocation
counts and idle cost, and check performance and visibility with the
world HUD. User feedback on carry height and sprint weight is pending.

##### Hatchet grip close-up

**Local trial awaiting review.** On the human in the study yard, equip
**2**, look down at the tiles at station 1 and compare these same-camera
crops at 75° vertical FOV. Use the command above with `--proof`.
The [shared thumb](#shared-thumb-skin) supersedes the earlier fits below.

| Godot render | Finding |
|---|---|
| [Previous grip at 8b2fda1c](../../.build/survivor-anatomy/20261222T205150172170Z/grip.webp) | The thumb has a chevron pattern. Four fingers float clear of the wood. |
| [First fit](../../.build/survivor-anatomy/20261222T205436319170Z/grip.webp) | Rejected for overlap and grey patches on the thumb. |
| [Second fit](../../.build/survivor-anatomy/20261222T205619578624Z/grip.webp) | Contact improved. The nail still needed to turn toward the camera. |
| [Previous independent thumb map](../../.build/survivor-anatomy/20261222T205937440308Z/grip.webp) | The thumb crosses the curled fingers. The thumbnail and crease still differed from the corrected 05B hand. |
| [Standing](../../.build/survivor-anatomy/20261222T205937440308Z/stand.webp), [walking](../../.build/survivor-anatomy/20261222T205937440308Z/walk.webp), [sprinting](../../.build/survivor-anatomy/20261222T205937440308Z/sprint.webp), [braking](../../.build/survivor-anatomy/20261222T205937440308Z/brake.webp), [settled](../../.build/survivor-anatomy/20261222T205937440308Z/stop.webp) | Same wrist and blade path as the previous carry. Check the palm at gameplay distance. |

[Grip fit](../../addons/addon_character_calibration/anatomy/hatchet_grip.gd)
reshapes one cached copy of the human hand for this hatchet. The
[regression check](../../tests/character_calibration.gd) compared the
previous fingertip clearances of 4.48, 3.59, 3.41 and 4.61 mm with
−0.08, −0.25, −0.13 and +0.15 mm against the measured oval section.
This tests local contact with an allowance for pad compression. It does
not prove clearance against every face along the tapered shaft. The
minimum visible thumb texture area rose from zero to 2.25 texels/mm².
[Verification](../../reports/checks/20261222T205937440308Z/console.log) and
[hashes](../../.build/survivor-anatomy/20261222T205937440308Z/review.json)
cover the current previews. [Asset provenance](../../addons/addon_character_calibration/PROVENANCE.md)
continues to apply.

Matched 360-tick timings without capture, including the same toolbelt,
gave 46,777 draws, 59,672,826 primitives, zero net objects and 2,232
retained bytes in each run. Each phase ended at the same coordinates.

| Run | Thread cycles | Elapsed ms | Viewport CPU / GPU ms | Peak bytes |
|---|---:|---:|---:|---:|
| [Previous A](../../reports/checks/20261222T204648698483Z/console.log) | 308,950,098 | 121.70 | 95.55 / 689.35 | 196,296,115 |
| [Previous B](../../reports/checks/20261222T204736684411Z/console.log) | 314,392,401 | 124.02 | 92.70 / 664.65 | 196,296,115 |
| [Refit A](../../reports/checks/20261222T210019121635Z/console.log) | 305,739,092 | 121.42 | 91.60 / 822.27 | 196,394,702 |
| [Refit B](../../reports/checks/20261222T210035977049Z/console.log) | 304,830,403 | 120.02 | 90.28 / 678.43 | 196,399,262 |

Protected headless first-fit times rose from 623 and 629 µs to 958
and 1,346 µs. Each produced one mesh with 2,126 vertices, 12,744 indices
and 95,128 retained bytes. Headless movement took 58.86 and 58.66 ms
before and 77.68 and 61.39 ms after. Peak bytes rose from 212,954,122
to 213,028,846. Keep the refit uncommitted. Before promotion, measure
allocation churn, investigate the variable GPU and headless results,
and compare a baked grip against this first-equip cost.

##### Shared thumb skin

**Study survivor default, visual review pending.** Start empty, equip
**2**, then **1** and **8**. The first-person hand should keep the same
skin across the nail, pad and web. The old grip passed its handle and
texture-density tests even though all 241 thumb UVs differed from 05B.

| Godot close-up | What to compare |
|---|---|
| [Previous hatchet](../../.build/survivor-anatomy/20261222T205937440308Z/grip.webp) | The independent mapping wrapped painted lines around the thumb. |
| [First transfer](../../.build/survivor-anatomy/20261222T212022455251Z/grip.webp) | The nail rolled toward the edge and the web ended in a sharp patch. |
| [Shared thumb](../../.build/survivor-anatomy/20261222T212311003766Z/grip.webp) | Both sides of the web seam follow 05B. The grip turns the nail toward the camera. |
| [Standing](../../.build/survivor-anatomy/20261222T212311003766Z/stand.webp), [walking](../../.build/survivor-anatomy/20261222T212311003766Z/walk.webp), [sprinting](../../.build/survivor-anatomy/20261222T212311003766Z/sprint.webp) and [stopped](../../.build/survivor-anatomy/20261222T212311003766Z/stop.webp) | Same first-person carry, wrist path and blade angle. |

[IndexFit](../../addons/addon_character_calibration/anatomy/index_fit.gd)
keeps the corrected thumb coordinates, tints, seam sources and triangles
for the two closed grips. The [hatchet fit](../../addons/addon_character_calibration/anatomy/hatchet_grip.gd)
poses the thumb before splitting seams. The [check](../../reports/checks/20261222T212311003766Z/console.log)
compares all 1,488 triangle corners against the actual 05B surface in
both winding directions. Both matched. Clearances stayed within 0.25 mm
of the measured cross section. Empty-hand hashes stayed unchanged.
The new grip hashes are 2182154076 and 348731676. See the [manifest](../../.build/survivor-anatomy/20261222T212311003766Z/review.json)
and [provenance](../../addons/addon_character_calibration/PROVENANCE.md).

Use the hatchet command above with `--no-captures` for the same 360
ticks without image readback. Each run drew 46,777 batches and 59,672,826
primitives, with zero net objects during playback.

| Run | Thread cycles | Elapsed ms | Viewport CPU / GPU ms | Retained / peak bytes |
|---|---:|---:|---:|---:|
| [Before A](../../reports/checks/20261222T211748079444Z/console.log) | 326,160,052 | 130.69 | 106.69 / 676.27 | 2,232 / 196,481,292 |
| [Before B](../../reports/checks/20261222T211805557637Z/console.log) | 323,782,957 | 129.97 | 107.09 / 745.24 | 2,232 / 196,481,292 |
| [Shared A](../../reports/checks/20261222T212235339446Z/console.log) | 381,327,623 | 152.95 | 128.16 / 630.83 | 6,792 / 198,553,548 |
| [Shared B](../../reports/checks/20261222T212253608238Z/console.log) | 353,871,614 | 139.60 | 110.78 / 383.02 | 2,232 / 198,553,548 |

Headless hatchet fit after human selection took 990 and 1,150 µs
before and 854 and 938 µs after. One mesh retained 95,128 then 96,536
bytes. The seam adds 44 vertices, keeping 12,744 indices. The headless
route took 66.60 and 74.01 ms before, 72.68 and 69.58 ms after.
Keep this change local while investigating the rendered CPU increase,
peak memory and transient allocation counts. The additional 1 MiB
of capture space and 256 KiB for checks apply only to this correction.

##### Hatchet wrist alignment

**Local lab correction, visual review pending.** In the human yard equip
**2**, look at the horizon, then at your boots. Lower and raise the
hands with **F** and switch views with **V**. Compare **8** for empty
hands. The earlier test watched the blade and fingers at −8° pitch.
The elbow followed a fixed pole while the fist stayed aligned to the
lens. At −86° the angle between the forearm and hand reached 86.7°.
Lowering the arm selected the generic tool orientation and bent the
wrist 74.2°. The same mismatch turned the axe over in third person.

The [arm solve](../../addons/addon_character_calibration/mannequin.gd)
places the elbow one forearm behind the target and projects it onto
the upper arm's reach sphere. A 48 mm limit on the directional
correction over a 260 mm forearm bounds the wrist angle to 10.64°.
Third person keeps its elbow and aligns the hand to the forearm.
The [grip](../../addons/addon_character_calibration/anatomy/hatchet_grip.gd)
cups the palm, seats the shaft diagonally and curls the fingertips
back into the palm. The [tool](../../addons/addon_character_calibration/anatomy/hatchet.gd)
and fingers use the same frame. The thumb still uses the shared skin.

| Godot view | Previous | Current |
|---|---|---|
| Isolated arm at −8° above and −65° below. Compare the palm and knuckles. The middle view now looks past the axe head. | [Folded wrist](../../.build/survivor-anatomy/20261222T213258201428Z/wrist.webp) | [Aligned wrist](../../.build/survivor-anatomy/20261222T214101220947Z/wrist.webp) |
| First person looking down at −65° | [Old](../../.build/survivor-anatomy/20261222T213258201428Z/down.webp) | [Current](../../.build/survivor-anatomy/20261222T214101220947Z/down.webp) |
| Close-up at −22°. Crop follows the new grip. | [Old](../../.build/survivor-anatomy/20261222T213258201428Z/grip.webp) | [Current](../../.build/survivor-anatomy/20261222T214101220947Z/grip.webp) |
| Standing | [Old](../../.build/survivor-anatomy/20261222T213258201428Z/stand.webp) | [Current](../../.build/survivor-anatomy/20261222T214101220947Z/stand.webp) |

The [intermediate pose](../../.build/survivor-anatomy/20261222T213622249098Z/grip.webp)
showed too much flat palm. Check the even finger spacing and the thumb
joint in the [walk](../../.build/survivor-anatomy/20261222T214101220947Z/walk.webp),
[sprint](../../.build/survivor-anatomy/20261222T214101220947Z/sprint.webp) and
[stop](../../.build/survivor-anatomy/20261222T214101220947Z/stop.webp).
The [manifest](../../.build/survivor-anatomy/20261222T214101220947Z/review.json)
records the sources and image hashes. The approved 1 MiB for captures
and 256 KiB for checks apply only to this wrist comparison.

Run the hatchet command above with `--proof` for the
[rendered check](../../reports/checks/20261222T214101220947Z/console.log).
The 436 samples cover −86° through +83° standing and crouched, full
lowering, third person, raising and the return to first person. Maximum
bend was 10.64°. The arm lengths stayed at 300 and 260 mm. The palm
and four pads were within 0.57 mm of the measured smaller shaft oval.
The 1,488 thumb corners matched 05B in both grips. A separate headless
look sweep used 340 ticks each of walking, sprint and crouched travel,
reversing direction every 40 ticks to stay on the trail. Maximum bend
was 10.64° there too. An earlier continuous sprint triggered the yard's
out-of-bounds warp and arm reset. That transition remains unverified.

Use `--no-captures` for the 360 timed ticks before the look sweep.
The player ended each phase in the same position. Peak wrist travel
per tick on braking went from 7.94 to 7.59 mm. All four runs used
46,777 draws, 59,672,826 primitives, zero net objects and 2,232
retained bytes during the timed route.

| Run | Thread cycles | Elapsed ms | Viewport CPU / GPU ms | Peak bytes |
|---|---:|---:|---:|---:|
| [Previous A](../../reports/checks/20261222T213214986717Z/console.log) | 388,052,175 | 156.65 | 123.33 / 470.85 | 198,558,108 |
| [Previous B](../../reports/checks/20261222T213233234280Z/console.log) | 361,865,857 | 144.70 | 123.13 / 349.98 | 198,553,548 |
| [Aligned A](../../reports/checks/20261222T213953812396Z/console.log) | 374,715,562 | 151.13 | 117.89 / 390.16 | 198,618,542 |
| [Aligned B](../../reports/checks/20261222T214018674042Z/console.log) | 379,504,817 | 151.41 | 123.04 / 352.48 | 198,618,542 |

The cached mesh retained 96,536 bytes, one object, 2,170 vertices
and 12,744 indices in all four headless runs. Initial fitting took
816 and 1,110 µs before, 2,171 and 981 µs after. Headless playback
took 61.88 and 65.88 ms before, 62.47 and 60.18 ms after. Keep this
local until the first-equip outlier, transient allocations, peak
memory and costs for the added pitch and view changes are isolated.
The earlier [shared skin](#shared-thumb-skin) checks still apply.

##### One-handed hatchet

**Local study, awaiting visual and performance review.** In
[yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
use the first-person study survivor and raised hands. Switch **8 → 2 → 8**
for bare hands, the existing hatchet and bare hands again. Walk, sprint,
stop and look down. The left arm stays down. This covers carrying only.

At `47891432` the grip used dorsal skin across the palm and lengthened
the little finger from 58.2 to 90.6 mm and the thumb from 66.5 to 86.6 mm.
The [new bake](../../authoring/lab_survivor/bake_hatchet.gd) closes all
five digits at their own 05B lengths, opposes the thumb from its base
on the palm and compresses facing pads. The [palm patch](../../authoring/lab_survivor/hatchet_reference.md)
is independent of the shared 05B thumb. [Hatchet](../../addons/addon_character_calibration/anatomy/hatchet.gd)
caches the new mesh only for the study survivor.

| Godot capture | Inspect |
|---|---|
| [Previous](../../.build/survivor-anatomy/20261222T214101220947Z/grip.webp) and [refitted](../../.build/survivor-anatomy/20261226T002952314072Z/grip.webp) | Matching crop of the 4K first-person view at −22°. Check the thumb root, palm folds and fingertip contact. |
| [First fit](../../.build/survivor-anatomy/20261226T002223194350Z/grip.webp), [repositioned thumb](../../.build/survivor-anatomy/20261226T002444589184Z/grip.webp), [pad contact](../../.build/survivor-anatomy/20261226T002835413712Z/grip.webp) | Intermediate versions. Wood clearance missed the overlapping pads. A triangular shadow remained at the base of the thumb. |
| [Standing](../../.build/survivor-anatomy/20261226T002952314072Z/stand.webp), [walking](../../.build/survivor-anatomy/20261226T002952314072Z/walk.webp), [sprinting](../../.build/survivor-anatomy/20261226T002952314072Z/sprint.webp), [stopped](../../.build/survivor-anatomy/20261226T002952314072Z/stop.webp) | Look for the free hand entering the view and compare the blade against the horizon. |
| [Looking down](../../.build/survivor-anatomy/20261226T002952314072Z/down.webp) and [six views](../../.build/survivor-anatomy/20261226T002952314072Z/wrist.webp) | Check alignment and the palm-to-thumb transition at two pitches. |

These are isolated Godot renders by TerraForest contributors with Codex.
See the [hashes](../../.build/survivor-anatomy/20261226T002952314072Z/review.json)
and [log](../../reports/checks/20261226T002952314072Z/console.log).
Use the [carry command](#hatchet-carry) with `--proof` for the images
or `--no-captures` for each timed run. All 75 link lengths agree within
0.001 mm. The separation check on 75 pad sections found at most 0.001 mm
of overlap along their centre axes. It cannot rule out every triangle
intersection. Palm and four pad distances to the shaft section are
within 0.61 mm. All 1,488 thumb corners retain their UVs and vertex
tints. Peak wrist bend remains 10.64° over 436 samples.

| 360 ticks | Thread cycles | Elapsed ms | Viewport CPU / GPU ms | Peak bytes |
|---|---:|---:|---:|---:|
| [Previous A](../../reports/checks/20261226T001619413425Z/console.log) | 336,914,518 | 134.48 | 107.80 / 538.04 | 198,762,011 |
| [Previous B](../../reports/checks/20261226T001737446966Z/console.log) | 330,609,539 | 131.16 | 106.14 / 592.82 | 198,762,011 |
| [Refit A](../../reports/checks/20261226T003038180260Z/console.log) | 339,376,176 | 133.81 | 109.68 / 549.53 | 199,619,485 |
| [Refit B](../../reports/checks/20261226T003105160028Z/console.log) | 423,501,419 | 166.38 | 136.21 / 820.65 | 199,619,485 |
| [Refit C](../../reports/checks/20261226T003241533480Z/console.log) | 406,251,365 | 160.76 | 126.95 / 749.28 | 199,619,485 |

All runs ended each phase at the same player position. Draws went from
46,777 to 46,769 and primitives from 59,672,826 to 59,663,642, with
the difference confined to sprinting after lowering the free hand.
Net objects stayed at zero and the timed route retained 2,232–6,792
bytes. These are net changes. Transient allocations remain unmeasured.

Two private headless first-equip probes timed the first `grip_mesh`
call after mounting the belt, with the pickaxe selected. Both meshes
have 2,170 vertices and 12,744 indices. The previous fit took
1,331 / 1,137 µs (3,340,272 / 2,860,916 cycles), retained 96,536 bytes
and one object, and peaked at 215,542,899 / 215,534,323 bytes.
Loading the refit took 1,098 / 1,479 µs (2,757,477 / 3,717,462 cycles),
retained 275,324 bytes and five objects, and peaked at 215,387,753
bytes both times. Compressing the palm before saving reduced retained
memory from the intermediate 940,408 bytes.

Keep this trial uncommitted and out of normal play. Refit B and C were
slower than baseline. The viewport includes the whole yard. Isolate
the cost of the new shader and palm map, reduce retained memory and
repeat the matched route and first equip before promotion. Review the
remaining angular crease under the thumb and the spacing between
fingertips in motion. Other item grips and hatchet strikes are outside
this study.

##### Thumb and finger rebuild

**Study yard only.** Revisit the [one-handed grip](#one-handed-hatchet)
with slot **2** and compare with **8**. An independent full mesh check of
the previous [close-up](../../.build/survivor-anatomy/20261226T002952314072Z/grip.webp)
found 263 intersecting pairs of non-adjacent hand triangles. These
included 84 thumb/index pairs and two folds in the thumb web. The
ring finger pad was 5.22 mm from the palm. Centre and length checks
alone had missed these surface defects.

The [offline authoring script](../../authoring/lab_survivor/bake_hatchet.gd)
reshapes the thumb base and nail bed, staggers the knuckles, and fits
consecutive finger sections to one another and to the actual tapered
shaft faces. All fitting happens before the game loads the mesh.
The original 05B texture seams and empty hands are unchanged.

| Godot view | What to inspect |
|---|---|
| [Neutral grey](../../.build/survivor-anatomy/20261226T010536424091Z/clay.webp) | Thumb web, nail plane and knuckles from six angles. The separate studio keeps the hand pose, joint shader and tool transform. |
| [First person](../../.build/survivor-anatomy/20261226T010536424091Z/stand.webp) and [looking down](../../.build/survivor-anatomy/20261226T010536424091Z/down.webp) | Player camera with the existing belt, tool and yard lighting. |
| [Textured detail](../../.build/survivor-anatomy/20261226T010536424091Z/grip.webp) and [wrist angles](../../.build/survivor-anatomy/20261226T010536424091Z/wrist.webp) | Close-up at −22° and the fitted hand seen from both sides. |
| [Walk](../../.build/survivor-anatomy/20261226T010536424091Z/walk.webp), [sprint](../../.build/survivor-anatomy/20261226T010536424091Z/sprint.webp), [stop](../../.build/survivor-anatomy/20261226T010536424091Z/stop.webp) | Different points on the same carry route. |

Generated in Godot by TerraForest contributors with Codex. [Manifest](../../.build/survivor-anatomy/20261226T010536424091Z/review.json)
and [verification log](../../reports/checks/20261226T010536424091Z/console.log).
Use the [same command](#hatchet-carry) with `--proof` for the views and
`--no-captures` for the 360-tick timing route.

The first [grey fit](../../.build/survivor-anatomy/20261226T005541907561Z/clay.webp)
showed stippling and a flat nail angle. The [second](../../.build/survivor-anatomy/20261226T010325026018Z/clay.webp)
cast a hard shadow across the web. Both intermediate comparisons are
retained. The current studio uses ambient occlusion and neutral lighting.

The final bake checks 4,248 hand triangles against each other and
the rack hatchet. It rejects non-neighbour crossings before saving the
resource. The check uses the indexed surface positions to avoid the
rounding in the collision mesh. A separate headless check applied the
joint rotations to the exposed vertex arrays and measured the posed
surfaces in the handle frame. At −8°, minimum distances from the distal
thumb to the index and middle fingers were 0.293 and 0.372 mm. The four
finger pads cleared the palm by 0.475, 0.395, 0.128 and 0.521 mm in order.
These are small clearances in a fixed mesh, without a live grasp solver.

No thumb, finger, palm or handle crossings were detected at −86°, −8°,
+83°, or at −22° lowered, in third person and back in first person.
At −86° there were 61 separate crossing pairs at the elbow end of the
forearm, 176–326 mm from the wrist in rest coordinates. Leave the wrist
and elbow rig unchanged here. Check elbow skinning with the sleeve at
extreme pitch before extending the grip to other equipment. The six
geometry samples are distinct from the 436-sample wrist angle check.

The [timed rebuild](../../reports/checks/20261226T010604284943Z/console.log)
matched the player endpoints, 46,769 draws, 59,663,642 primitives and
zero net objects of the three refit baselines above. Over 360 ticks
it used 374,935,974 thread cycles, 150.19 ms elapsed, 121.23 ms
viewport CPU and 394.39 ms viewport GPU. Net retained memory was
6,792 bytes and the process peak was 200,785,967 bytes. The two
headless first-equip probes used 2,366 and 1,592 µs (5,831,660 and
4,007,598 cycles) and retained 275,324 bytes and five objects each.
Topology, texture sizes and shader work in play are unchanged.

The process peak rose and other work landed between the baseline
and final run. Keep this uncommitted in the study yard until repeated
same-build checks isolate that change and the first-equip cost. Review
the prominent arch over the thumb web and the angular knuckles up close.

##### Grip pressure and thumb contact

**Earlier fit, superseded by the [hatchet hand rebuild](#hatchet-hand-rebuild).**
The thumb, palm and curled fingers still looked wrong during play.
Open [the study yard](../../addons/addon_character_calibration/yard.study.tscn)
with **F6**. Select the human, first person and raised hands with
**P**, **V** and **F** if needed. Press **2** to carry the rack hatchet,
**8** for empty hands, then **2** again. On the trail (**Alt + 4**),
walk, sprint, stop, lower the tool and look down. No comparison keys
are needed. The left arm stays down.

| In-engine view | What to check |
|---|---|
| [Previous grip and refit](../../.build/survivor-anatomy/20261226T015756136795Z/comparison.webp) | Same lens, light and downward pitch. Compare the thumb root, the slant of the nail and the spaces between fingers. |
| [Neutral grey](../../.build/survivor-anatomy/20261226T015612055952Z/clay.webp) and [textured](../../.build/survivor-anatomy/20261226T015612055952Z/skin.webp) | Six matching orthographic views. Top row shows the palm, web and thumb pad. Bottom row shows the heel of the hand, finger joints and knuckles. |
| [First-person detail](../../.build/survivor-anatomy/20261226T015612055952Z/grip.webp) and [looking down](../../.build/survivor-anatomy/20261226T015612055952Z/down.webp) | A crop of the 3840 × 2160 player view at −22° and the wider downward view. |
| [Normal speed](../../.build/survivor-anatomy/20261226T015519436899Z/hatchet.webp) | 75° vertical FOV. Each of standing, walking, sprinting and stopping occupies 1.5 s. All 360 frames decoded at 960 × 540 and total 6,000 ms. |
| [Wrist](../../.build/survivor-anatomy/20261226T015612055952Z/wrist.webp) and [braking](../../.build/survivor-anatomy/20261226T015519436899Z/brake.webp) | Follow the forearm into the palm at two pitches and as motion settles. |

TerraForest contributors with Codex captured these views in Godot 4.7.2.
Use the [carry command](#hatchet-carry) for the movie, `--proof` for the
close-ups and `--no-captures` for timings. The [still manifest](../../.build/survivor-anatomy/20261226T015612055952Z/review.json)
and [loop manifest](../../.build/survivor-anatomy/20261226T015519436899Z/review.json)
pin the same hand, shaft, survivor, pose, shader and bake inputs.
The [first comparison](../../reports/checks/20261226T015713821672Z/console.log)
failed because the viewport and sheet used different pixel formats.
Converting each tile before copying it fixed the
[repeat](../../reports/checks/20261226T015756136795Z/console.log).
The [higher thumb arch](../../.build/survivor-anatomy/20261226T014313046137Z/skin.webp)
and [shallower bend](../../.build/survivor-anatomy/20261226T014808550074Z/skin.webp)
are retained for comparison.

The [authoring fit](../../authoring/lab_survivor/hatchet_reference.md)
uses the real tapered shaft. It closes the finger pads on the wood,
fits their tips into the palm and wraps the thumb across both index
and middle fingers. The [wrist](../../addons/addon_character_calibration/anatomy/hatchet.gd)
roll changed from 0.41 to 0.22 rad. The bake computes contact shadows
and rejects intersections and folded webs. The worst change of surface
normal across a shared hand edge dropped from 168° to 97.3°. Repeating
the bake preserved the final resource hash.

The [checks](../../reports/checks/20261226T015612055952Z/console.log)
count vertices within 0.7 mm of the opposing triangle surface. The thumb
had 1 and 6 near the index and middle fingers in the prior fit. It now
has 13 and 10. The three adjacent finger pairs went from 14, 8 and 12
to 24, 17 and 23. These counts measure proximity. They do not measure force.
All four fingertips meet the palm. The palm and four pads approach
the reference rim within 0.50 mm. The 75 digit links retain their
lengths within 0.001 mm and all 1,488 thumb corners retain their
05B texture coordinates and tints. Peak wrist bend was 10.64°.

A separate in-memory check replayed the vertex shader on 360 route
ticks and 436 wrist poses. It used the rendered mesh indices and welded
the UV seam copies by position. Swept bounds and segment tests found
no non-neighbour hand or wrist crossings and no intersections with
the tool. The fingers and distal thumb stayed fixed in shaft space.
The thumb root moved at most 1.50 mm. The check excluded pairs wholly
more than 100 mm up the arm. The earlier full-forearm check still
finds 61 overlapping triangle pairs near the elbow at −86°.

###### Cost and remaining checks

The same Godot executable and native binaries ran each trail check.
The route includes presentation, movement and the visible belt. Each run
ended at matching coordinates with 46,769 draws, 59,663,642 primitives
and zero net objects. Camera-relative hand positions intentionally differ.
The preflight checks grew between the first two runs and the refit.

| 360 ticks | Million thread cycles | Elapsed ms | Viewport CPU / GPU ms | Godot peak bytes |
|---|---:|---:|---:|---:|
| [Previous A](../../reports/checks/20261226T011452106490Z/console.log) | 352.51 | 140.91 | 111.11 / 374.10 | 200,785,967 |
| [Previous B](../../reports/checks/20261226T011519944537Z/console.log) | 329.68 | 130.93 | 102.44 / 410.70 | 200,785,983 |
| [Refit A](../../reports/checks/20261226T015317120042Z/console.log) | 315.19 | 125.45 | 100.76 / 722.95 | 203,553,555 |
| [Refit B](../../reports/checks/20261226T015349468597Z/console.log) | 365.96 | 144.56 | 116.99 / 721.15 | 203,553,555 |

The runner sampled 648.28 MiB peak dedicated GPU memory in all four
runs. Peak process private commit was 1,482–1,491 MiB before and
1,487–1,489 MiB after. The route retained 2,232–6,792 bytes before
and 2,232 bytes in each refit run. These figures and the following
object counts are net changes. Transient allocations remain unmeasured.

To separate the hand from the trail, temporary test instrumentation loaded
the [earlier mesh](../../.build/survivor-anatomy/20261226T015756136795Z/earlier.res)
and the [new mesh](../../addons/addon_character_calibration/anatomy/hatchet_hand.res)
with the same survivor atlas. The [comparison manifest](../../.build/survivor-anatomy/20261226T015756136795Z/review.json)
records both hashes and wrist rolls. For each version set
`_wrist_offset = RACK_SOCKET - _wrap * SOCKET` after the roll change.
The two meshes have 2,170 vertices and 4,248 triangles apiece.

* [Alternating views](../../reports/checks/20261226T015903411998Z/console.log)
  used a lit 960 × 540 viewport with just the hand and tool. Each 44-frame
  group issued 88 draws and 203,632 primitives with zero net bytes or
  objects. At player scale the mean GPU times were 5.163 / 5.150 ms
  per group, previous / refit. Magnified timings varied widely.
* [Simultaneous views](../../reports/checks/20261226T020457098719Z/console.log)
  exchanged viewport assignments for eight 36-frame groups per scale.
  Mean CPU / GPU ms per group at player scale were 3.341 / 47.921
  before and 3.445 / 47.526 after. Magnified, they were 3.575 / 52.827
  and 3.530 / 52.833. Compare within each setup only.
* [Previous, new, new, previous](../../reports/checks/20261226T020030591484Z/console.log)
  and [the opposite order](../../reports/checks/20261226T020213595779Z/console.log)
  ran four fresh yards per process, with both resources in memory and
  12 display frames to settle before the 360 ticks. Mean elapsed time
  was 372.82 / 383.99 µs per tick. The two versions averaged 337.64 /
  349.03 million cycles, 107.90 / 110.69 ms viewport CPU and 825.59 /
  521.73 ms viewport GPU per route. Both processes peaked at 204.32 MB
  on the fourth route regardless of grip. The GPU ordering reversed
  compared with the separate launches.

Two headless first equips after mounting the belt and selecting the
pickaxe took 1,741 and 1,349 µs before (4,369,834 / 3,387,328 cycles)
and 1,447 and 1,491 µs after (3,627,524 / 3,747,725 cycles). Retained
bytes fell from 275,324 to 269,864, with five objects each. The process
peaks were 215,409,542 and 215,444,272 bytes respectively. In a separate
warm alternating load check with 32 samples each, median load and bind
times were 1,996.5 and 2,061 µs. A synthetic pose loop of 8,640 advances
and 17,280 wrist transforms per group used 14.54 / 14.69 ms median over
40 warm groups each, with zero net objects or bytes.

**Keep the refit local and uncommitted.** Review the hand on the trail
and resolve the peak and timing differences under controlled load
before promotion. Test on a world with the same HUD. Inspect the sleeve
over the elbow at full downward pitch before applying the fit elsewhere.
The comparison mesh is only for review. Hatchet attacks, other items
and the world player defaults are unchanged.

##### Hatchet hand rebuild

**Earlier study, superseded by the [palm and fingertip fit](#hatchet-palm-and-fingertip-contact).** Run the [study yard](../../addons/addon_character_calibration/yard.study.tscn)
with **F6**. Choose the human (**P**), first person (**V**) and raised hands
(**F**) if needed. Press **2** for the rack hatchet. Return to empty hands
with **8**, then press **2** again. Walk and sprint on **Alt + 4**, stop,
then lower the tool and look down. The left arm stays down. This fit is
automatic on the study human with item 2. The world player, H01,
empty hands, other tools and strikes keep their existing behaviour.

| Review | What to compare |
|---|---|
| [Matched comparison](../../.build/survivor-anatomy/20261226T093638848271Z/comparison.webp) | Previous on the left and rebuilt on the right. The [paired render](../../.build/survivor-anatomy/20261226T093638848271Z/review.json) holds the tool, hand and lens transforms fixed while the mesh changes. |
| [Earlier](../../.build/survivor-anatomy/20261226T015612055952Z/grip.webp) and [rebuilt](../../.build/survivor-anatomy/20261226T092458677060Z/grip.webp) | Same first-person crop at −22°. Follow the thumb from the palm to its nail, then trace how each finger turns into the palm. |
| [Neutral grey](../../.build/survivor-anatomy/20261226T092458677060Z/clay.webp) and [skin](../../.build/survivor-anatomy/20261226T092458677060Z/skin.webp) | Six matching views of the thumb, finger pads and back of the hand. Some angular edges remain at the fingertips under magnification. |
| [Wrist](../../.build/survivor-anatomy/20261226T092458677060Z/wrist.webp) and [looking down](../../.build/survivor-anatomy/20261226T092458677060Z/down.webp) | Inspect where the palm meets the wrist at different pitches. |
| [Six seconds at normal speed](../../.build/survivor-anatomy/20261226T092653172030Z/hatchet.webp) | First-person trail at 75° vertical FOV. Standing, walking, sprinting and stopping each last 1.5 s. All 360 frames decoded at 960 × 540. |

TerraForest contributors with Codex made these renders in Godot 4.7.2.
Use the [carry command](#hatchet-carry) for the movie, add `--proof` for
close-ups or `--no-captures` for timings. The [stills](../../.build/survivor-anatomy/20261226T092458677060Z/review.json)
and [animation](../../.build/survivor-anatomy/20261226T092653172030Z/review.json)
use the same study human, item, pose and inputs. Two consecutive
[bakes](../../authoring/lab_survivor/hatchet_reference.md#regenerate-the-grip)
gave the same 213,387-byte resource with SHA-256
`d3ff9335a39a445e8cf2e893431677833d84b89e85b9d7291086c6836e4408d6`.

The [prior hand](../../.build/survivor-anatomy/20261226T022927117240Z/earlier.res)
kept all 75 link lengths, but the centres bowed up to 1.835 mm between
joints and 1.590 mm under the nails. Each finger pair separated near
its base. The thumb correction also erased nine palm blend weights.
The [new fit](../../authoring/lab_survivor/bake_hatchet.gd) bends at
the knuckles and seats the fingertip pads against the cupped palm.
The [texture bake](../../authoring/lab_survivor/grip_light.gd) restores
the nine weights and maps the thumbnail and joint skin separately from
the palm. The [shader](../../authoring/lab_survivor/grip.gdshader)
uses the two original samplers. All 1,488 primary thumb corners still
match the approved 05B mapping and tints.

The previous mesh failed the straightness check and all three web
checks. The [new checks](../../reports/checks/20261226T092458677060Z/console.log)
put both deviations below 0.001 mm. Within 0.7 mm there are now two
near samples at each finger base, 2 / 4 / 4 / 7 at the fingertips
against the palm and 5 / 8 at the thumb against index and middle.
These counts measure proximity only. The palm and four pads approach
the shaft within 0.54 mm. No sampled skin coordinates hit background.

An in-memory replay used the indexed meshes and joint rotations for
360 trail frames and 436 wrist poses. Segment tests found no hand
or wrist self-crossings and no tool crossings. The four fingers and
distal thumb stayed fixed relative to the shaft. The thumb root moved
up to 1.03 mm. Maximum wrist bend was 10.64°. Pairs wholly more than
100 mm up the arm were excluded from the hand self-test. A separate
full-arm check still finds 61 crossing pairs near the elbow under the
sleeve when looking down at −86°. They lie 176–326 mm from the wrist.

###### Hand rebuild cost and review

The separate trail runs used the same Godot executable and native binaries,
with fresh private desktops. The independent launches include different
preflight checks. Each completed 360 ticks with matching end positions,
46,769 draws, 59,663,642 primitives and zero net objects.

| Route | Million thread cycles | Elapsed ms | Viewport CPU / GPU ms | Godot peak bytes |
|---|---:|---:|---:|---:|
| [Prior A](../../reports/checks/20261226T022716098680Z/console.log) | 314.07 | 125.20 | 97.79 / 378.30 | 203,553,555 |
| [Prior B](../../reports/checks/20261226T022833886759Z/console.log) | 436.47 | 172.87 | 308.63 / 1,185.55 | 203,553,555 |
| [Rebuild A](../../reports/checks/20261226T092746299747Z/console.log) | 395.64 | 155.57 | 115.91 / 752.53 | 206,696,925 |
| [Rebuild B](../../reports/checks/20261226T092959224885Z/console.log) | 384.46 | 150.86 | 119.50 / 637.17 | 206,696,909 |

The runner sampled peak private commit of 1,457–1,488 MiB before and
1,475–1,483 MiB after. Peak dedicated GPU memory was 631.43–648.28 MiB
and 631.36 MiB respectively. Net bytes across the four trail phases
fell from 6,792 to 2,232. Transient allocations remain unmeasured.

Two protected headless first equips after the pickaxe used 1,565 / 1,629 µs
before and 1,432 / 1,273 µs after. Thread cycles were 3.87 / 4.09 million
and 3.60 / 3.12 million respectively. Each retained five objects, 269,864
bytes before and 244,500 after. Godot peaked at 215,444,272 and 215,495,416
bytes. In two further processes alternating load and bind in A B B A order,
median times for 32 samples per mesh were 1,070 versus 1,020.5 µs and
1,521 versus 1,369 µs. Both meshes have 2,170 vertices and 4,248 triangles.

Temporary instrumentation placed the hand and tool in two lit 960 × 540
viewports and [swapped assignments](../../reports/checks/20261226T093116512547Z/console.log)
in [both orders](../../reports/checks/20261226T093203660273Z/console.log).
Each 36-frame group issued 72 draws and 166,608 primitives per viewport,
with zero net objects. Over 16 groups per scale, mean CPU / GPU ms
at player scale were 3.665 / 9.410 before and 3.669 / 6.925 after.
Median GPU time was 3.028 versus 3.027 ms. Magnified mean CPU / GPU
was 3.385 / 17.033 versus 3.416 / 17.941 ms.

The [first paired trail test](../../reports/checks/20261226T093309727744Z/console.log)
stopped at a duplicate local variable in temporary instrumentation.
The corrected [A B B A](../../reports/checks/20261226T093337384401Z/console.log)
and [B A A B](../../reports/checks/20261226T093421035400Z/console.log) runs
used fresh yards per route and the same preflight on the new hand,
then held both meshes in memory, selected one and settled for 12
display frames. Checks confirmed the selected mesh stayed in use.
All eight routes matched player travel, wrist, bend, blade position
and workload. The four previous / four rebuilt routes averaged
352.34 / 344.33 million cycles, 138.86 / 135.71 ms elapsed, 115.58 /
116.12 ms viewport CPU and 665.84 / 679.58 ms viewport GPU. Both
averaged 1,021 net bytes and zero net objects per route. The peak
on the first route was 206,717,157 bytes in either order. The two
process peaks at the fourth route differed by 752 bytes.

**Keep this hand uncommitted in the study yard.** The player-scale GPU
medians were close, but magnified cost and trail timings remain mixed.
Repeat measurements under stable load, resolve the independent-launch
peak difference and verify first equip and carry with the same HUD
in a world before promotion. Inspect the sleeve at full downward pitch
before reusing the grip on other items. The earlier fit stays available
for comparison.

##### Hatchet palm and fingertip contact

**Previous fit.** Review of the end view exposed a thumb that pointed
away from the fingers. See the [thumb tip correction](#hatchet-thumb-tip).
In [yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn),
use **P** for the human, **V** for first person and **F** for raised hands
as needed. **2** equips the rack hatchet. Alternate **8** and **2** to
inspect the empty hand and the grip. The comparison uses the same hatchet,
right wrist, lens, light and stance. The left arm stays down.

| View | What to inspect |
|---|---|
| [Matched first person](../../.build/survivor-anatomy/20261226T111634049353Z/comparison.webp) · [mesh identities](../../.build/survivor-anatomy/20261226T111634049353Z/review.json) | Previous left, revised right. Look for the step beside the middle and ring fingertips and the outline of the thumb. |
| [Earlier skin](../../.build/survivor-anatomy/20261226T092458677060Z/skin.webp) · [revised skin](../../.build/survivor-anatomy/20261226T111601045765Z/skin.webp) | The first, fourth and fifth angles match the palm, underside and thumb views flagged in review. |
| [Neutral grey](../../.build/survivor-anatomy/20261226T111601045765Z/clay.webp) · [wrist](../../.build/survivor-anatomy/20261226T111601045765Z/wrist.webp) · [looking down](../../.build/survivor-anatomy/20261226T111601045765Z/down.webp) | Check the nail tip and the transition between the heel of the hand and wrist with the skin switched off or the wrist rotated. At high magnification there are still facets at the knuckles and a narrow shadow under the thumb. |
| [Trail at normal speed](../../.build/survivor-anatomy/20261226T111520473198Z/hatchet.webp) · [record](../../.build/survivor-anatomy/20261226T111520473198Z/review.json) | 180 distinct frames over six seconds, 960 × 540 and 75° vertical FOV. Each phase lasts 1.5 s. The player stands, walks, sprints and stops. |

The earlier tests could pass with just two nearby vertices at the tip.
The palm had a ledge and the finger bases could flatten between the
shaft and knuckles. The [offline fit](../../authoring/lab_survivor/bake_hatchet.gd)
reshapes the thumb saddle, finger arcs, nail beds and palm together.
It distributes fingertip contact across palm triangles and checks the
fitted surfaces against the real handle. The [texture bake](../../authoring/lab_survivor/grip_light.gd)
uses the same reference sheet, follows the curled knuckles and avoids
sampling dark gaps between fingers. The changes are in the baked study
mesh. No additional fitting runs during play.

The [study checks](../../tests/character_calibration.gd) reconnect the
UV seam and estimate pad area within 0.7 mm of the opposing skin using
16 equal-area samples per triangle. This measures proximity in a fixed
pose. It cannot establish pressure or visual quality. The [saved hand](../../.build/survivor-anatomy/20261226T094823202146Z/earlier.res)
failed eight new assertions. The [revised fit](../../reports/checks/20261226T111601045765Z/console.log)
passes them and the earlier length, orientation, belt, wrist and skin checks.

| Check | Previous | Revised |
|---|---:|---:|
| Index, middle, ring and little finger near palm (mm²) | 7.9 / 18.3 / 10.6 / 25.8 | 24.1 / 66.8 / 72.0 / 35.8 |
| Thumb near index and middle fingers (mm²) | 53.7 / 73.7 | 59.0 / 63.5 |
| Narrowest base relative to the next section, by finger | 0.67 / 0.99 / 0.38 / 0.43 | 0.72 / 0.76 / 0.76 / 0.62 |
| Thumb cross section near the tip relative to the nail bed | 0.57 | 0.31 |
| Largest adjacent face turn across hand, palm and thumb tip | 96.8° / 64.8° / 59.4° | 67.7° / 43.4° / 43.1° |

The [repeat bake](../../authoring/lab_survivor/hatchet_reference.md#regenerate-the-grip)
matched the published study mesh. A separate headless replay used the
shader's wrist blend at 360 trail ticks and 436 wrist poses. There were
no triangle crossings in the hand or with the tool. A full arm replay
at −86° still found 61 crossing triangle pairs in the forearm under the
sleeve, 176–326 mm back from the wrist. The earlier fit reproduces
the same count. All 281 vertices more than 170 mm back from the wrist
were identical. Inspect that separate deformation before extending the
pose to other items.

###### Palm fit cost comparison

Use the [carry command](#hatchet-carry) with `--no-captures` for the
360-tick path, `--proof` for close-ups or `--compact` for the movie.
The standalone timings used two unchanged runs per hand. The new
assertions ran before timing. The engine and native hashes matched.
The baseline revision changed between launches in unrelated streaming
source. The comparison also replays both fits in one process.

| Work over the same trail | Previous [A](../../reports/checks/20261226T094601743613Z/console.log) / [B](../../reports/checks/20261226T094731588266Z/console.log) | Revised [A](../../reports/checks/20261226T111424078672Z/console.log) / [B](../../reports/checks/20261226T111449250882Z/console.log) |
|---|---:|---:|
| Thread cycles (millions) | 388.74 / 314.88 | 341.95 / 328.68 |
| Elapsed (ms) | 152.36 / 123.23 | 135.19 / 129.44 |
| Viewport CPU (ms) | 121.48 / 96.38 | 111.77 / 104.27 |
| Viewport GPU (ms) | 710.49 / 496.61 | 714.53 / 716.42 |
| Godot peak (bytes) | 206,696,909 / 206,696,909 | 206,756,401 / 206,756,401 |

Cold headless equip used five objects and 244,500 retained bytes in all
four launches. Thread cycles were 3.58 / 3.83 million before and
3.00 / 3.16 million after. Godot peak was 215,495,416 / 215,555,220
bytes before / after. In 32 alternating loads of each mesh, median
time was 1,415 / 1,288.5 µs and median retained bytes 224,000 /
223,976, both with five objects. Both meshes have 2,170 vertices and
4,248 triangles. These are net allocations. Transient allocations
and per-mesh GPU memory were not measured separately.

The [paired surface trial](../../reports/checks/20261226T111715055305Z/console.log)
swapped the meshes between two lit viewports over eight 36-frame samples
at each scale. Each sample used 72 draws and 166,608 primitives per
viewport. Mean CPU / GPU milliseconds per sample at player scale were
3.00 / 5.59 before and 3.04 / 5.65 after. Magnified, they were 2.84 /
11.09 before and 2.94 / 11.23 after. The combined process peak was
206,786,597 bytes, with zero net objects per sample.

The [ABBA](../../reports/checks/20261226T111834946629Z/console.log) and
[BAAB](../../reports/checks/20261226T111927234563Z/console.log) replays
kept the assigned hand throughout each route. All eight trails matched
player movement, wrist, bend, blade position, 46,769 draws and 59,663,642
primitives. Both versions averaged zero net objects and 2,161 retained
bytes. First-route peak was 206,774,297 bytes in either order. The two
process peaks at the fourth route differed by 704 bytes. The mean before /
after was 322.26 / 326.66 million cycles, 126.28 / 129.01 ms elapsed,
99.86 / 101.97 ms viewport CPU and 679.65 / 614.98 ms viewport GPU.

**Keep this fit uncommitted in the study yard.** Timings were mixed and
the independent-launch peaks differed. Repeat with matched preflight
and stable load, then verify the same HUD and equipment path in a world
before considering promotion. The regular survivor, H01, empty hands,
punch and other equipment retain their own meshes.

##### Hatchet thumb tip

**Snapshot only. The player rejected this grip in first person.**
In [the study yard](../../addons/addon_character_calibration/yard.study.tscn)
use **P** for the human, **V** for first person and **F** for raised hands
as needed. Switch between **2** for the rack hatchet and **8** for empty
hands. The new grip applies on equip. The [carry test](#hatchet-carry)
still exercises walking, sprinting, stopping and raising the hand.

In the 2026-12-26 playtest at 1920 × 1080, 77° FOV and 1.65 m eye
height, the curled fingers looked like four stacked bullets. The palm
looked small and rectangular beside the open 05B hand. The two views
used different look angles. At zero stride and neutral breath, the
[hatchet](../../addons/addon_character_calibration/anatomy/hatchet.gd)
targets a wrist depth of 345 mm. The [empty hand](../../addons/addon_character_calibration/anatomy/hand_rest.gd)
targets 202 mm. These are camera-space targets before the arm solver
adjusts reach. The grip also reshapes the palm and finger sections.

**Historical result.** The next [05B comparison](#05b-hatchet-grip)
replays this snapshot at the same camera pose as the open hand. The
contact checks here quantify the older fit. They do not establish visual
acceptance.

[Matched close-ups](../../.build/survivor-anatomy/20261226T121034199549Z/comparison.webp)
show the previous fit on the left and the revision on the right. From
the top, compare the thumb end, the same view in grey, the palm and
the first-person crop. Both columns use the same scene, wrist, tool
and camera transforms. The [comparison record](../../.build/survivor-anatomy/20261226T121034199549Z/review.json)
identifies both meshes. The [previous fit](../../.build/survivor-anatomy/20261226T113123395063Z/earlier.res)
remains available by receipt.

A side of the previous pad touched the middle finger while the end
turned away. The outline stayed round and the thumbnail was almost
edge-on in the fifth view. The [bake](../../authoring/lab_survivor/bake_hatchet.gd)
turns the last bone back towards the fingers, tapers the pulp past the
knuckle and flattens the nail bed. The contact solve lets the supporting
fingers settle again. The secondary chart uses one outline for the
cuticle, free edge and nail roughness. The primary mapping, camera,
arm motion and grip shader are unchanged.

| Inspection | Previous | Revised |
|---|---:|---:|
| Last segment towards the middle finger along the grip's Z axis | −3.51 mm | +3.87 mm |
| Tip vertex to closest middle-finger triangle | 9.50 mm | 4.11 mm |
| Projected nail-bed area, thumb-end view | 22% | 75% |
| Projected nail-bed area, palm view | 86% | 50% |
| Thumb within 0.7 mm of the index / middle finger | 59.0 / 63.5 mm² | 62.6 / 31.0 mm² |

The projection is the signed area of the dorsal triangles in rings 9–12,
sectors 12–15, divided by their surface area. It ignores occlusion.
The first three measurements failed on the previous hand when replayed
against the new [checks](../../tests/character_calibration.gd). The
middle-finger contact area fell close to the existing 30 mm² floor.
Keep checking it if the handle or hand changes. Area alone cannot
establish a convincing thumb pose.

The [rounder trial](../../.build/survivor-anatomy/20261226T114840831836Z/detail.webp)
widened again beyond the joint. The top row of the
[rotation trial](../../.build/survivor-anatomy/20261226T115419665616Z/detail.webp)
showed the nail end-on but lost it in the palm view. The middle row of
the [last comparison](../../.build/survivor-anatomy/20261226T120547209378Z/detail.webp)
supplied the revised shape. The final texture restricts the joint
samples to skin and keeps nail roughness beyond the crease.
The measurements below use the final local study mesh.

[Six textured views](../../.build/survivor-anatomy/20261226T121111893610Z/skin.webp) ·
[Neutral grey](../../.build/survivor-anatomy/20261226T121111893610Z/clay.webp) ·
[First person](../../.build/survivor-anatomy/20261226T121111893610Z/grip.webp) ·
[Full check](../../reports/checks/20261226T121111893610Z/console.log) ·
[Input hashes](../../.build/survivor-anatomy/20261226T121111893610Z/review.json)

In the study lens, compare [standing](../../.build/survivor-anatomy/20261226T121111893610Z/stand.webp),
[walking](../../.build/survivor-anatomy/20261226T121111893610Z/walk.webp),
[sprinting](../../.build/survivor-anatomy/20261226T121111893610Z/sprint.webp),
[rest after stopping](../../.build/survivor-anatomy/20261226T121111893610Z/stop.webp)
and [looking down](../../.build/survivor-anatomy/20261226T121111893610Z/down.webp).

A repeat bake matched `46327fe11eff6a7a8549d5844772c9bb89e47598de69d38d38a478b5319caf0c`
and found zero hand or handle crossings in the grip. All 75 link
lengths and 1,488 primary thumb UV corners still matched. At this
magnification the outline of the tip still shows individual facets.

The protected headless movement check replayed the shader's joint
blend for 796 poses (765 distinct rotations). Skin from the wrist to
the tip stayed clear of the tool and of non-adjacent hand faces.
The thumb root moved up to 1.58 mm, while the nail and tip stayed
fixed relative to the shaft. With the lens pitched down 86°, the
separate whole-arm check found the same 61 forearm triangle pairs on
both meshes, 176–326 mm up the arm under the sleeve. The lab ability
checks passed on H01, the regular human and the study human.

###### Thumb comparison cost

Four independent launches used Godot 4.7.2, the same native binary and
a fixed standing, walking, sprinting and stop sequence. The two controls
preceded the edits. The revised test also measures the thumb before the
timed route. Each run drew 46,769 times, processed 59,663,642 primitives
and ended at the same positions with zero net objects.

| Route | Thread Mcycles | Elapsed ms | Viewport CPU / GPU ms | Retained B | Static peak B | Working set / private peak MiB |
|---|---:|---:|---:|---:|---:|---:|
| [Previous 1](../../reports/checks/20261226T113027179814Z/console.log) | 323.19 | 129.77 | 103.37 / 493.73 | 2,232 | 206,756,449 | 817.81 / 1,473.93 |
| [Previous 2](../../reports/checks/20261226T113052783828Z/console.log) | 339.72 | 135.31 | 102.90 / 629.36 | 6,792 | 206,756,401 | 823.32 / 1,478.33 |
| [Revised 1](../../reports/checks/20261226T121153684219Z/console.log) | 353.57 | 141.35 | 110.84 / 542.00 | 2,232 | 206,778,450 | 827.57 / 1,482.82 |
| [Revised 2](../../reports/checks/20261226T121219521563Z/console.log) | 357.66 | 142.82 | 115.87 / 613.48 | 2,232 | 206,778,450 | 829.34 / 1,486.84 |

Dedicated GPU peak was 631.36 MiB in all four. Static peak includes
the test script. Independent first equips took 1,373 / 1,513 µs before
and 1,472 / 1,398 µs after. All four retained 244,500 bytes and five
objects. Both grips have 2,170 vertices, 4,248 triangles and the same
shader and texture dimensions. Alternating 32 uncached resource loads
per hand in one protected headless process gave median 1,173.5 / 1,139.5 µs,
2.92 / 2.83 million cycles, 224,000 / 223,976 bytes and five objects
each. Combined static peak was 217,826,743 bytes. Retained bytes are
net changes. Transient allocations and individual mesh GPU memory
were not measured.

The [ABBA](../../reports/checks/20261226T121339688387Z/console.log)
and [BAAB](../../reports/checks/20261226T121422557071Z/console.log)
replays switched only the visible mesh after identical checks. All
eight routes matched motion, draws and primitives and retained a mean
2,161 bytes and zero objects per version. The first route in each order
peaked at 206,798,822 bytes. Final process peaks were 207,455,149 and
207,455,933 bytes. Mean previous / revised CPU cycles were 367.56 /
317.82 million, elapsed time 145.14 / 125.37 ms, viewport CPU 123.51 /
105.32 ms and GPU 649.21 / 491.74 ms. CPU timing reversed relative to
the independent launches.

The [direct comparison](../../reports/checks/20261226T121251227605Z/console.log)
put each mesh and the same tool in a separate lit 960 × 540 viewport.
After warming up, the grips swapped viewports in balanced groups.
The [reverse-order repeat](../../reports/checks/20261226T121555732566Z/console.log)
added the end view that exposed the original issue. Each viewport drew
72 times and processed 166,608 primitives per 36-frame sample.
Combined static peaks were 206,808,646 and 206,808,802 bytes with zero net
objects and −144 retained bytes per sample.

| Camera and samples | Mean CPU ms, previous / revised | Mean GPU ms, previous / revised |
|---|---:|---:|
| First person, 8 | 2.92 / 2.91 | 7.21 / 8.10 |
| Palm, 8 | 3.07 / 3.03 | 7.49 / 7.92 |
| First person, 12 | 3.10 / 3.32 | 9.53 / 7.32 |
| Palm, 12 | 2.73 / 2.75 | 8.45 / 8.07 |
| Thumb end, 12 | 2.77 / 2.77 | 13.48 / 12.53 |

**Keep this snapshot in the study yard.** Timing
and peak memory comparisons are mixed. Both direct runs include GPU
spikes. Repeat under stable load with the same test script, and check
the world HUD and equipment path before considering promotion.

##### 05B hatchet grip

**Study snapshot `1fec190c`.** See the [subsequent palm refit](#palm-first-hatchet-grip).
On 2026-12-26 the player rejected the [saved grip](#hatchet-thumb-tip)
in `be1060d3`. The palm
looked small and boxy beside 05B. The curled fingers looked uniform
even where the open fingers had different girth and taper.

[Watch the 5.5 second comparison at normal speed](../../.build/survivor-anatomy/20261226T135659122725Z/05B-hatchet.mp4)
or [open the original animated WebP](../../.build/survivor-anatomy/20261226T135659122725Z/comparison.webp).
The left column shows empty 05B. The right column shows the existing
rack hatchet in the right hand. The lower row shows equal, unscaled
crops from the same images. The [standing](../../.build/survivor-anatomy/20261226T135525310248Z/stand.webp)
and [walking](../../.build/survivor-anatomy/20261226T135525310248Z/walk.webp)
stills also have full-size [standing](../../.build/survivor-anatomy/20261226T135525310248Z/stand_full.webp)
and [walking](../../.build/survivor-anatomy/20261226T135525310248Z/walk_full.webp)
views. Inspect the [thumb and palm](../../.build/survivor-anatomy/20261226T135624215655Z/grip.webp)
and [six textured](../../.build/survivor-anatomy/20261226T135624215655Z/skin.webp)
or [six grey angles](../../.build/survivor-anatomy/20261226T135624215655Z/clay.webp).
These are TerraForest Godot captures of the [survivor and existing tool](../../addons/addon_character_calibration/PROVENANCE.md).
No source image was substituted for a frame.

Use the study yard, slot **2** and an empty slot (**8**, **9** or **0**).
The [recorded run](../../reports/checks/20261226T135659122725Z/console.log)
uses two instances of the actual yard with identical inputs. Both
use a 1.65 m eye, 77° vertical FOV, −8° pitch and hidden HUD. It
compares 120 stationary and 210 walking ticks at 60 Hz. The camera
transforms and footfalls matched throughout. The walk covered 4.84 m
and reached 1.42 m/s. The blade stayed on the right, between 60.1%
and 94.5% of the viewport width. The hand stays at unit scale and the tool
keeps its original 51 cm length.

The [bake](../../authoring/lab_survivor/hatchet_reference.md) now
starts from `HandR` fitted to 05B. It takes the index from the refined
surface and keeps the corrected thumb seams. It measures the contours of
the open fingers, rotates each band around its phalanx and compresses the
pads locally to meet the handle and palm. It uses the knuckle stagger
and the curve of the palm to seat the fingertips. The [socket](../../addons/addon_character_calibration/anatomy/hatchet.gd)
moved about 10.6 cm towards the head of the same tool. The right hand
comes closer to the lens. The left stays down. This affects the study
survivor with item 2 only.

| Check | Saved grip | 05B rebuild |
|---|---:|---:|
| Mean projection scale at the same palm point, standing | 63.9% | 99.2% |
| Mean projection scale at that point, walking | 64.0% | 98.8% |
| Index / middle diameter vs open hand | 123 / 117% | 93 / 93% |
| Ring / little diameter vs open hand | 123 / 146% | 95 / 95% |
| Thumb diameter vs open hand | 105% | 99% |
| Depth at the upper heel of the palm | 65.2 mm | 54.6 mm |

Projection is the ratio of empty to equipped depth at the wrist-local
point (0, 43, −4) mm. It measures apparent scale independently of the
shorter silhouette that results from closing the fingers. The diameter
check averages equivalent diameters from nine cross sections on each
digit. The [regression test](../../tests/character_calibration.gd)
rejected 34 measurements on the saved grip and passed on the rebuild.
The bake found no self-intersections or triangle crossings with the
tool. All 75 link lengths matched within 0.00002 mm. All 1,488 primary
thumb corners kept the same UVs and vertex colours. Sampled finger
clearances from the actual shaft faces ranged from 0.13 to 0.27 mm.
The wrist reached 10.64° across 436 look, stance, height and view samples.
The largest movement per degree of continuous look was 8.30 mm, up from
4.47 mm. Inspect low pitch and the thumb-end view in particular.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 180 --require "CALIBRATION failures=0" -- --yard-review --survivor --study-survivor --hands-05b --hatchet-study --compare-05b
```

Append `--proof` for the stills. Replace `--compare-05b` with `--proof`
for the grip angles or `--no-captures` for the timed carry test. The
[study storage limits](../../docs/DEVELOPMENT_RETENTION.md#hatchet-carry)
cover the whole comparison, including the rejected versions. Reuse
the saved views when free space is below the runner reservation.

###### Arm and grip checks

The [fit and ability checks](../../reports/checks/20261226T142913562727Z/fit-checks.json)
include both elbow blends and the rack, climbing and swimming tests
on H01, the regular human and the study human. The nearer target
flexed the elbow further, even with the same 300 mm upper arm and
260 mm forearm. Replaying the joint uniforms for
360 carry and 436 view and stance samples produced 765 distinct pairs
of rotations. An edge against triangle check on moving faces, excluding
neighbours and duplicate seams, found overlapping forearm faces in
142 rotations with the snapshot and 707 with the new pose and the old
elbow blend. All were at least 176 mm up the arm from the wrist.

The [grip shader](../../authoring/lab_survivor/grip.gdshader) keeps the
rings on opposite sides of the elbow along the bisector of the bent arm.
It only adjusts the compressed side of the crease. Replaying the same
rotations found zero crossings with the new blend, including the hand
against the shaft. Check cuff coverage in third person with the player.
The finger pads and the end of the thumb were fixed relative to the shaft.

The movie used the first successful close fit
(`f1f829fa81cc0e985d66e7d71f1ff65ff904bb22dbca3bb28cd4c0bfdffd6847`). The final bake
(`d92327aca35ee258eddbcdf73f8a29813e2ede0e327b13aae340856f4da97495`) has identical geometry and
texture bytes. The changed embedded shader decodes the thumb tint,
protects the elbow and skips joint rotation for the rigid fingers.
An [isolated replay](../../reports/checks/20261226T142828632300Z/console.log)
compared the two shaders on the fitted mesh at 1792 × 1008. All 330
first-person frames matched byte for byte. The carry calculation also
skips an unused sine for the lowered hand. Its standing and walking
transforms matched. The largest sprint difference in the input replay
was below 0.00002 mm.

Earlier trials include the [overexposed thumb seam](../../.build/survivor-anatomy/20261226T125231916048Z/grip.webp),
[smaller first fit](../../.build/survivor-anatomy/20261226T130424137652Z/stand.webp)
and [intermediate carry](../../.build/survivor-anatomy/20261226T133926138671Z/stand.webp).
The [shaft trial](../../reports/checks/20261226T124901765342Z/console.log)
failed during stop and exposed a check that assumed indexed triangles.
The [first seam check](../../reports/checks/20261226T130045031882Z/console.log)
did not decode the signed secondary UV. Both checks were corrected
before the final runs.

###### 05B grip cost

The two controls preceded the edits. All four isolated routes used
Godot 4.7.2, the same native libraries and 90 ticks each standing,
walking, sprinting and stopping. They ended at the same positions and
issued 46,769 draws and 59,663,642 primitives each. All retained 2,232
bytes and zero net objects. Peaks include the test and preflight.

| Route | Thread Mcycles | Elapsed ms | Viewport CPU / GPU ms | Godot peak B | Working set / private / dedicated GPU peak MiB |
|---|---:|---:|---:|---:|---:|
| [Saved 1](../../reports/checks/20261226T123530240052Z/console.log) | 380.04 | 149.96 | 114.24 / 762.26 | 206,778,466 | 826.67 / 1,486.25 / 631.36 |
| [Saved 2](../../reports/checks/20261226T123555911834Z/console.log) | 318.60 | 124.93 | 99.02 / 572.24 | 206,778,498 | 828.77 / 1,484.27 / 631.36 |
| [05B 1](../../reports/checks/20261226T142913562727Z/console.log) | 309.59 | 122.04 | 94.59 / 713.53 | 208,517,644 | 836.35 / 1,508.02 / 648.28 |
| [05B 2](../../reports/checks/20261226T142938595124Z/console.log) | 342.36 | 136.52 | 111.16 / 524.75 | 208,517,644 | 829.81 / 1,499.00 / 648.28 |

To control for different preflight work, [ABBA](../../reports/checks/20261226T143009684925Z/console.log)
and [BAAB](../../reports/checks/20261226T143048485391Z/console.log)
replayed the complete routes with both grip resources, attachment
transforms and carry scripts in each process. The saved and new grips
respectively averaged 325.11 / 322.81 million cycles, 129.33 / 127.15 ms
elapsed, 101.88 / 101.61 ms viewport CPU and 801.27 / 705.31 ms viewport
GPU. Both retained a mean 1,305 bytes and zero objects. The two combined
static peaks differed by 64 bytes. GPU timing varied widely between routes.
The first two attempts at this temporary experiment failed to parse an
inferred shaft type ([first](../../reports/checks/20261226T141157192215Z/console.log),
[repeat](../../reports/checks/20261226T141211213126Z/console.log)).
The measurements use an explicit vector type.

Both assets have 2,170 vertices, 4,248 triangles and one 288 × 512
secondary texture. The [earlier shader](../../reports/checks/20261226T142913562727Z/elbow-control.gdshader.txt)
[preserved the hand colours](../../reports/checks/20261226T140917283600Z/console.log)
and saved 1,756 retained bytes against the snapshot before the elbow fix.
[Skipping texture samples](../../reports/checks/20261226T141741309330Z/console.log)
changed skin pixels and gave no reliable saving, so the final shader
keeps both samples. A [scale check](../../reports/checks/20261226T141901509916Z/console.log)
with the tool hidden before the elbow fix found +0.2 µs per GPU frame
at equal depth. Bringing the same hand closer cost +17.0 µs. A repeat
with identical views differed by −0.9 µs.

Each grip retained five objects on first load in a fresh headless
process. The final skinning correction changed the memory cost. Four
loads per version retained 244,484 bytes on the snapshot and 249,968
bytes on the final grip, a 5,484-byte increase. Alternating 32 uncached
loads per version in one process took a median 1,308 / 1,482 µs and
3.27 / 3.70 million cycles. The median for 36,000 motion updates with both
wrists over 16 batches was 201.64 / 199.59 million cycles and 81.02 /
81.73 ms. No bytes or objects were retained during those updates. The
combined static peak was 215,776,335 bytes. These are net allocations.
The runner does not count transient allocations or individual mesh GPU
memory.

The [direct render](../../reports/checks/20261226T143136432536Z/console.log)
and [reverse order](../../reports/checks/20261226T143241741739Z/console.log)
swapped the old and new hand with their respective hatchets between
two lit 960 × 540 viewports. Each of twelve 36-frame samples per view
drew 72 times and processed 166,608 primitives per viewport. Both
processes peaked at 208,627,812 static bytes. The sampling windows
retained zero net objects and bytes.

| View | Mean CPU ms per sample, saved / new | Mean GPU ms per sample, saved / new |
|---|---:|---:|
| First person | 3.32 / 3.34 | 19.99 / 22.22 |
| First person, reversed | 3.00 / 2.93 | 15.34 / 17.43 |
| Palm | 3.12 / 3.11 | 21.95 / 20.54 |
| Palm, reversed | 3.23 / 3.23 | 19.35 / 16.14 |
| Thumb end | 3.20 / 3.16 | 18.13 / 18.74 |
| Thumb end, reversed | 3.24 / 3.27 | 21.52 / 19.65 |

**Keep this player-requested snapshot in the study yard.** The larger
first-person presentation added 0.062 and 0.058 ms of GPU time per frame
in isolation.
The whole-route GPU results varied and independent process memory peaks
increased. Repeat with matched HUD and equip work before promotion.
The next player check is whether the knuckle stagger, little finger,
thumb crease and heel of the palm read naturally in motion.

##### Palm-first hatchet grip

**Lab checkpoint, awaiting visual review.** On December 26 the player
reported that the shaft still looked supported only by the fingers.
The [previous fit](#05b-hatchet-grip) could pass the palm check with
one close point near the little finger, leaving space up to the thumb web.

Use the human in [the study yard](../../addons/addon_character_calibration/yard.study.tscn).
Choose **2** for the right-handed hatchet and **8** for empty hands.
**Alt + 4** starts the trail. Set the eye to 1.65 m and vertical FOV
to 77° for comparison with the recording. The regular yard, other items,
empty hands, attacks, HUD and world player are unchanged.

* [Normal-speed first person](../../.build/survivor-anatomy/20261226T224012262371Z/palm-first.mp4)
  and [the original WebP](../../.build/survivor-anatomy/20261226T224012262371Z/comparison.webp)
  show 05B on the left and the refit on the right. The bottom row is
  cropped from the same frames. [Standing](../../.build/survivor-anatomy/20261226T153523444598Z/stand_full.webp)
  and [walking](../../.build/survivor-anatomy/20261226T153523444598Z/walk_full.webp)
  show the two complete 1920 × 1080 views.
* Compare the [earlier](../../.build/survivor-anatomy/20261226T135624215655Z/grip.webp)
  and [current](../../.build/survivor-anatomy/20261226T153455643522Z/grip.webp)
  grip at −22° pitch. Check [six textured views](../../.build/survivor-anatomy/20261226T153455643522Z/skin.webp),
  [the same views in grey](../../.build/survivor-anatomy/20261226T153455643522Z/clay.webp)
  and [wrist alignment at two pitches](../../.build/survivor-anatomy/20261226T153455643522Z/wrist.webp).

The [matched capture](../../reports/checks/20261226T224012262371Z/console.log)
uses 120 standing and 210 walking ticks at 60 Hz. Both camera paths
matched through 4.84 m on the trail at up to 1.42 m/s. Mean projected
scale at the same palm landmark was 98.84% standing and 98.80% walking.
The closest approach of the blade to the top of the frame was 3.61% of
the image height. A [rolled wrist](../../reports/checks/20261226T152117556058Z/console.log)
shrank the projected palm to 73%. A [high carry](../../reports/checks/20261226T153019000059Z/console.log)
left just 0.31% above the blade. Both were rejected.

The [authoring fit](../../authoring/lab_survivor/hatchet_reference.md#palm-and-handle)
moves the socket 10.6 mm towards the wrist and 9.7 mm into the palm.
It fits two rows of skin to the tapered shaft, closes the fingers into
shallow seats, then rolls the thumb pad towards them. All 75 digit links
match the 05B lengths within 0.00002 mm. Both hand resources have the
[same primary UVs, colours, index buffer, shader and palm texture](../../reports/checks/20261226T225356349175Z/skin.log).
The only secondary chart difference was rounding below 0.008 texel.
The baked contact shading follows the changed surface.
The [final bake](../../reports/checks/20261226T225356349175Z/bake-final.log)
found no self-intersections or triangle crossings with the hatchet.
The mesh SHA-256 for the close-ups, movie and current asset is
`c528423e37e35e8c890299903cfbe179189ceb8060f4e1e1aab3f1544bf5ce20`.

The [test](../../tests/character_calibration.gd) excludes all five digits
when measuring the palm. At six levels behind each finger it casts
24 rays at 5° intervals from the centre of the shaft through the wood
and skin. Each section must have some palm within 0.7 mm of the wood.
Each band must also have at least 30 near samples, including at least
12 on the thumb-facing arc for the first two bands. The [first check](../../reports/checks/20261226T150116094889Z/console.log)
extended the planes of the shaft faces beyond their edges. The
[triangle replay](../../reports/checks/20261226T225356349175Z/shaft-repeat.log)
measures the finite triangles directly. It still fails five checks on
the snapshot and passes on the refit. Each gap below is the largest
of the six nearest sampled distances, rounded to 0.01 mm.

| Palm behind | Earlier gap, mm | Refit gap, mm | Near samples out of 144, earlier → refit |
|---|---:|---:|---:|
| Index | 2.23 | 0.13 | 0 → 69 |
| Middle | 1.34 | 0.37 | 0 → 72 |
| Ring | 1.19 | 0.40 | 18 → 36 |
| Little | 0.64 | 0.20 | 49 → 52 |

An [independent cut through the triangles](../../reports/checks/20261226T225356349175Z/palm-sections.json)
agrees on all four bands. These distances describe a fixed grasp.
They cannot establish force transfer. The [look and stance sweep](../../reports/checks/20261226T225356349175Z/console.log)
measured a maximum wrist bend of 10.64° across 436 samples. The
largest step for a one-degree look change was 8.41 mm.

Run the [same isolated command](#05b-hatchet-grip) for playback and
stills. To repeat the contact, movement, wrist and belt checks without
capturing images, use this command from `TerraForest`.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 180 --require "CALIBRATION failures=0" -- --yard-review --survivor --study-survivor --hands-05b --hatchet-study --no-captures
```

###### Palm fit cost

The [first offline fit](../../reports/checks/20261226T225356349175Z/authorship.log)
took 1.94 s to fit the surfaces and 3.76–3.81 s for the complete bake.
The [earlier implementation of the fit](../../reports/checks/20261226T225356349175Z/palm-before-acceleration.patch)
is a patch against `1fec190c`. The current baker bins nearby palm
triangles, tests the previous separating plane first and projects three
pad directions together. It keeps all contact passes.

The [bake replay](../../reports/checks/20261226T225356349175Z/bake-replay.log)
ran two controls followed by three alternating pairs in fresh protected
headless processes. Each build checked the arrays, shader code and palm
pixels against its saved mesh. The median fit took 1.293 / 0.984 s and
3.053 / 2.377 billion thread cycles for the saved / refitted grip.
Median total bake time was 3.057 / 2.942 s, with a slow refit of 3.549 s.
Both held 31,740,350 additional bytes and 58 objects before comparison.
The whole-process static peak rose from 143,497,076 to 143,554,278
bytes. Equipping the hatchet loads the baked hand, which still has
213,559 bytes, 2,170 vertices and 4,248 triangles.

The [carry replay](../../reports/checks/20261226T224457205832Z/parallel-replay.gd.txt)
uses the [saved](../../reports/checks/20261226T145733221907Z/05b-hand.res)
and [refitted](../../reports/checks/20261226T145733221907Z/palm-fit.res)
meshes in the same process, alternating in ABBA order. Use the
[protected bake command](../../authoring/lab_survivor/hatchet_reference.md#regenerate-the-grip)
with this replay as the script in the temporary directory. The first
[mixed script test](../../reports/checks/20261226T224457205832Z/direct.log)
and [repeat](../../reports/checks/20261226T224457205832Z/matched-direct.log)
used an embedded control and a preloaded candidate. They differed by 192
bytes per load. With both scripts embedded and equal path lengths, the
[paired run](../../reports/checks/20261226T224457205832Z/parallel-direct.log)
retained 224,472 bytes and five objects on both loads. After warmup,
32 uncached loads each took a median 1,100 / 1,060 µs and 2.69 / 2.63
million cycles. Over 16 batches per grip, 36,000 motion updates and
72,000 wrist transforms per batch took a median 60.88 / 60.49 ms and
140.30 / 142.51 million cycles. Neither retained bytes or objects during
motion. Combined peak was 95,800,913 static bytes. Counters measure net
allocations, excluding the timing arrays. They cannot count every
transient allocation.

Two controls before edits and two refit runs used the same Godot 4.7.2
and native binaries at 960 × 540. Each replayed 90 ticks per phase
of standing, walking, sprinting and stopping. All four
ended each phase at the same position, drew 46,769 times, processed
59,663,642 primitives and retained 2,232 bytes and zero objects.
Process peaks include the additional preflight checks.

| Route | Thread Mcycles | Elapsed ms | Viewport CPU / GPU ms | Godot peak B | Working set / private / dedicated GPU peak MiB |
|---|---:|---:|---:|---:|---:|
| [Saved 1](../../reports/checks/20261226T145733221907Z/console.log) | 332.28 | 131.70 | 106.92 / 679.91 | 208,517,596 | 826.71 / 1,482.10 / 631.36 |
| [Saved 2](../../reports/checks/20261226T145850231624Z/console.log) | 365.38 | 143.41 | 111.30 / 629.86 | 208,517,596 | 827.42 / 1,488.36 / 631.36 |
| [Refit 1](../../reports/checks/20261226T224306260564Z/console.log) | 329.94 | 131.68 | 106.40 / 610.36 | 208,787,417 | 795.18 / 1,480.99 / 656.72 |
| [Refit 2](../../reports/checks/20261226T224457205832Z/console.log) | 321.27 | 127.85 | 102.14 / 731.49 | 208,785,707 | 783.87 / 1,465.98 / 648.28 |

###### Paired rendering and review

The [first render comparison](../../reports/checks/20261226T225013659261Z/console.log)
and [reverse order](../../reports/checks/20261226T225134042707Z/console.log)
used 960 × 540 and two independent yards. The runner declined the
[initial attempt](../../reports/checks/20261226T224913752172Z/run.json)
with extra arguments before launch. The comparisons extend the same
isolated `--no-captures` check with temporary instrumentation. The
[probe](../../reports/checks/20261226T224457205832Z/palm-compare.gd.txt)
runs after the normal checks, with a new `hand_stage` and the final
`palm_benchmark` argument set first to false, then true. In both orders,
cameras matched and each yard drew 6,135 visible calls and 18,934,294
primitives across 360 frames. Two lit viewports replayed the actual
meshes, attachment offsets, transforms and joint inputs. They exchanged
draw order every 36-frame sample. Mean GPU differences per frame across
24 pairs were −3.6 µs standing, −16.7 µs walking, −15.8 µs at the palm
and +40.6 µs at the thumb end.

The [full-size probe](../../reports/checks/20261226T224457205832Z/palm-full.gd.txt)
repeated this at the movie's 1792 × 1008 source size, starting each view
with two samples of the saved hand against itself. The [first run](../../reports/checks/20261226T230208328901Z/console.log)
and [reverse run](../../reports/checks/20261226T230429266481Z/console.log)
used 60 frames per sample, 120 draws and 277,680 primitives per viewport.
The table gives the means over 24 refit pairs. The last column gives
the largest absolute difference per frame in the four control pairs.

| View | CPU ms per sample, saved / refit | GPU ms per sample, saved / refit | GPU change per frame | Control spread |
|---|---:|---:|---:|---:|
| Standing | 5.29 / 5.28 | 90.12 / 88.51 | −26.7 µs | 231.7 µs |
| Walking | 4.97 / 5.00 | 80.38 / 79.97 | −6.9 µs | 36.9 µs |
| Palm | 5.07 / 5.11 | 92.49 / 92.26 | −3.8 µs | 33.7 µs |
| Thumb end | 4.82 / 4.81 | 117.10 / 122.20 | +85.1 µs | 107.0 µs |

Both orders retained zero objects and released 64 bytes per shared
sample. The two static peaks were 233,643,178 and 233,643,174 bytes.
Full-yard viewport GPU totals in the same processes were 750.69 / 808.50
and 794.02 / 741.81 ms. Across the 359 intervals between measured draws,
p95 / p99 / worst / highest rolling 60-frame mean were 17.22 / 17.69 /
18.31 / 16.69 ms and 17.34 / 17.65 / 19.12 / 16.70 ms. The two 60 Hz
comparisons exceeded 16.3934 ms on 310 and 281 intervals. These paired
views measure two active yards together. They cannot qualify game pacing.

**Performance review remains open.** The [first clock trace](../../reports/checks/20261226T230208328901Z/clocks.json)
and [second trace](../../reports/checks/20261226T230429266481Z/clocks.json)
span 300–2,130 MHz across the samples. The small first-person differences
fall inside the control spread. The enlarged thumb-end view cost more
in 23 of 24 pairs, including all ten with a 405 MHz sample. The textured
thumb-end crop covers about 45% of its background in the snapshot and
49% after the refit. Counting pixels more than 12, 16, 20 or 24 RGB
units from the studio background changed this difference by less than
0.1 percentage point. That estimate includes the tool and uses the
700 × 574 studio crop.

The [coverage probe](../../reports/checks/20261226T224457205832Z/palm-area.gd.txt)
measured the hand and tool directly using the alpha channel at 1792 × 1008.
The [first pass](../../reports/checks/20261226T230835144769Z/console.log)
and [reverse pass](../../reports/checks/20261226T230957064383Z/console.log)
both counted 744,595 pixels for the snapshot and 793,444 for the refit
at the same magnification, an increase of 6.56%. The probe adjusted one
orthographic camera at a time until the areas agreed within 0.05%.
The playable camera and the mesh stayed fixed.

| Thumb end, 24 pairs each | GPU change per frame | Pairs with higher refit cost | Control spread |
|---|---:|---:|---:|
| Same magnification | +71.3 µs | 16 | 72.2 µs |
| Both at the earlier area | +15.4 µs | 12 | 72.0 µs |
| Both at the refit area | −7.2 µs | 12 | 118.2 µs |

The extra visible surface accounts for much of the difference in this
close-up. The matched runs cannot establish equal shading cost because
GPU clocks varied and each camera change also changes texture sampling.
Repeat the equip and carry comparison with the same world HUD before
any use outside the study. Review the thumb crease, finger spacing and
how firmly the shaft appears to sit in the palm while walking.

###### Straightened hatchet thumb

The [first-person comparison](../../.build/survivor-anatomy/20261227T004921001455Z/grip.webp)
shows the previous thumb on the left and the straight tip on the right.
The [matched check](../../reports/checks/20261227T004921001455Z/console.log)
measured a 30.55° bend at the last joint, which projected to 34.27° in
this view. Both measurements are now below 0.01°. Only the 113 original
vertices from thumb ring 8 through the tip moved. The nail follows that
axis. The [baker](../../authoring/lab_survivor/bake_hatchet.gd) keeps the
05B segment lengths. That pass left the palm, wrist and four supporting
fingers fixed.

The [hatchet study](../../reports/checks/20261227T005214517987Z/console.log)
checks alignment through rings 7 and 9 and the tip alongside the contact
tests. The thumb lies within 0.7 mm of the index and middle fingers over
94.5 mm² and 33.8 mm² respectively. Select **2** in the first-person human
view. Compare the [grip](../../.build/survivor-anatomy/20261227T005214517987Z/grip.webp)
and [six angles](../../.build/survivor-anatomy/20261227T005214517987Z/skin.webp).

Two [offline](../../reports/checks/20261226T153455643522Z/thumb-verifyStraight1.log)
[replays](../../reports/checks/20261226T153455643522Z/thumb-verifyStraight2.log)
reproduced the saved arrays with 2,170 vertices and 12,744 indices.
Neither replay found a triangle crossing in the hand or against the wood.

###### Thumb base and palm

The straight tip left a hollow and a sharp fold where the thumb joins
the palm. Check the third view in the [saved grip](../../.build/survivor-anatomy/20261227T005214517987Z/skin.webp).
The shaft and fingertips were seated, but the skin between them had
collapsed. The old checks allowed this because they measured contact,
joint angles and intersections without measuring the shape of the pad.

The [matched Godot comparison](../../.build/survivor-anatomy/20261227T020037450948Z/grip.webp)
shows the saved grip above the refit. From left to right the columns
show the 75° first-person crop, the reported side and that same side
with grey material. The [other angles](../../.build/survivor-anatomy/20261227T015924168569Z/grip.webp)
include the underside of the web and the view along the thumb.

The [baker](../../authoring/lab_survivor/bake_hatchet.gd) reshapes the
ball of the thumb into the heel of the hand. It positions the first
three links from the contact end and blends the normals before the UV
split. The [mesh comparison](../../reports/checks/20261226T153455643522Z/thumb-padCheckFinal.log)
found 252 changed source positions. The wrist, four fingers and thumb
from ring 9 through the nail and tip stayed fixed. All 75 link lengths
remain within 0.001 mm of the original. The solver runs only at bake time.

The [new checks](../../tests/character_calibration.gd) failed on the
saved grip and passed on the refit. Depth here means distance in the
outward direction from the handle's centre plane, measured at 20 points
along the pad. It is specific to the [hatchet frame](../../authoring/lab_survivor/hatchet_reference.md#fingertips-and-thumb).

| Measurement | Saved | Refit |
|---|---:|---:|
| Range of surface depths | 9.13–19.02 mm | 29.04–38.23 mm |
| Largest change over 1 mm | 5.90 mm | 1.08 mm |
| Rays missing the web from below | 13 of 63 | 0 of 63 |

Use the [carry command](#hatchet-carry) with `--proof`. The
[yard run](../../reports/checks/20261227T020231530296Z/console.log)
passed 90 ticks each of standing, walking, sprinting and stopping.
The thumb remained straight through the last joint. The areas within
0.7 mm of the index and middle fingers were 95.5 and 33.8 mm².
Inspect the [first-person crop](../../.build/survivor-anatomy/20261227T020231530296Z/grip.webp),
[textured hand](../../.build/survivor-anatomy/20261227T020231530296Z/skin.webp)
and [grey hand](../../.build/survivor-anatomy/20261227T020231530296Z/clay.webp).
In the study yard use **2** for the hatchet and **8** for empty hands.
Player review of the profile and grip in motion remains open. The
finger outlines still show facets at high magnification.

Two [saved](../../reports/checks/20261226T153455643522Z/thumb-padBefore0.log)
[bakes](../../reports/checks/20261226T153455643522Z/thumb-padBefore1.log)
took 3.398 and 3.144 seconds. Both [refit](../../reports/checks/20261226T153455643522Z/thumb-padAfter1.log)
[replays](../../reports/checks/20261226T153455643522Z/thumb-padAfter2.log)
matched the saved refit arrays and took 3.251 and 3.161 seconds. Each
had 2,170 vertices, 12,744 indices, no intersections within the hand
or against the tool, 58 additional objects and 31,740,350 additional
bytes at the end of the bake. Peak static memory increased from
143,995,357 to 144,134,543 bytes in the offline tool.

The [paired probe](../../reports/checks/20261226T153455643522Z/pad-cost.gd.txt)
used the saved straight thumb and refit at 1792 × 1008. The [first](../../reports/checks/20261227T020313202788Z/console.log)
and [reversed](../../reports/checks/20261227T020450816263Z/console.log) runs
each began each view with two saved-hand control pairs, then eight
saved and refitted pairs. All 60-frame samples used 120 draws and
277,680 primitives per viewport, released 64 bytes across the pair
and retained zero objects. The measured CPU / GPU changes in µs per
frame were −0.39 / −1.33 standing, −2.24 / −11.85 walking, −0.39 /
−19.54 at the palm, −1.27 / −4.47 at the tip and +0.82 / +12.14 from
the reported side. All fell inside the spread of the controls.

The [two](../../reports/checks/20261227T010202078709Z/console.log)
[controls](../../reports/checks/20261227T010245787215Z/console.log)
and [two](../../reports/checks/20261227T020640857275Z/console.log)
[refit runs](../../reports/checks/20261227T020718737214Z/console.log)
with `--no-captures` matched all four sets of motion measurements,
46,769 draws, 59,663,642 primitives and zero retained objects over
360 ticks. Total viewport CPU rose from 109.87 / 101.34 to 117.83 /
120.96 ms. GPU totals were 536.11 / 394.86 and 426.98 / 440.62 ms.
Peak static memory rose by about 20 KiB including the new test code.
The player requested this checkpoint for the lab only. Repeat the yard
CPU comparison in alternating order with the same test harness before
considering the fit for normal play.

###### Hatchet little finger

The player marked where the lowest finger should end on the handle.
The [first](../../.build/survivor-anatomy/20261227T022724470046Z/grip.webp)
and [second](../../.build/survivor-anatomy/20261227T022924411931Z/grip.webp)
attempts and the [rejected taper](../../.build/survivor-anatomy/20261227T023119815633Z/grip.webp)
addressed shape and missed this target. The study returned to `b3d0e712`.
The [saved patch](../../reports/checks/20261226T153455643522Z/rejected-little-finger.patch)
preserves the rejected version against that checkpoint.

Compare the [matched views](../../.build/survivor-anatomy/20261227T025741788935Z/grip.webp).
The top row shows the saved grip and the bottom row shows the correction.
Red marks on the left pair indicate the requested edge. In the yard use
the study survivor and slot **2**. See [standing](../../.build/survivor-anatomy/20261227T025823291332Z/stand.webp),
[walking](../../.build/survivor-anatomy/20261227T025823291332Z/walk.webp)
and the [full grip detail](../../.build/survivor-anatomy/20261227T025823291332Z/grip.webp).

The [baker](../../authoring/lab_survivor/bake_hatchet.gd) moves three fingers
down the handle and carries their bases into the palm. The index and thumb
remain fixed. Along the shaft the middle, ring and little finger anchors
moved 2.35, 7.51 and 11.87 mm. All 75 centreline links kept their lengths
to within 0.001 mm. The [first spread](../../.build/survivor-anatomy/20261227T024854819755Z/grip.webp)
lost contact under the thumb. Reseating the pads restored contact but
[widened the heel](../../.build/survivor-anatomy/20261227T025213230803Z/grip.webp).
The last pass reduced that change near the wrist. The lower fingers fill
more of the grip. Their thickness still needs player review.

The [4K proof](../../reports/checks/20261227T025823291332Z/console.log) measures the
bottom of each digit in the same 1,056 × 832 crop at −22° pitch. The
[yard check](../../tests/character_calibration.gd) tests all four positions.
The little finger target is row 608 in that crop.

| Lower edge in pixels | Saved | Corrected |
|---|---:|---:|
| Index | 287.9 | 287.9 |
| Middle | 383.3 | 413.5 |
| Ring | 469.0 | 526.7 |
| Little | 526.4 | 607.5 |

The [original run](../../reports/checks/20261226T153455643522Z/thumb-littleBefore1.log)
and [repeat](../../reports/checks/20261226T153455643522Z/thumb-littleBefore2.log)
took 3.626 and 3.501 s to bake. The [corrected run](../../reports/checks/20261226T153455643522Z/thumb-fingerReady1.log)
and [repeat](../../reports/checks/20261226T153455643522Z/thumb-fingerReady2.log)
took 4.328 and 4.275 s. Both reproduced the local mesh. The extra fitting
work runs offline. Peak static memory went from 144,134,575 to 144,187,506
bytes. All four bakes retained 31,740,350 bytes and 58 objects during
measurement. The mesh remains 213,559 bytes with 2,170 vertices and
12,744 indices. The corrected grip passed the hand and handle intersection
checks and measured 21.6 mm² of little finger support.

Run the yard check from the Godot project directory with the study allowance.
Use `--proof` in place of `--no-captures` for the camera projections and images.

```text
python -B tools/run_godot_check.py character_calibration --isolated-render --timeout 180 --require "CALIBRATION failures=0" -- --yard-review --survivor --study-survivor --hands-05b --hatchet-study --no-captures
```

The [paired probe](../../reports/checks/20261226T153455643522Z/little-cost.gd.txt)
used two identical-mesh controls and four comparisons per view in each
order for the final grip. The separate [first control](../../reports/checks/20261227T020640857275Z/console.log)
and [second control](../../reports/checks/20261227T020718737214Z/console.log)
used the saved grip. In the [final comparison](../../reports/checks/20261227T030041032843Z/console.log)
each yard rendered 6,135 draws and 18,934,294 primitives over 360 ticks
with identical camera positions. Across both orders, mean viewport CPU
totals were 118.97 ms saved and 120.51 ms corrected. GPU totals were
603.74 and 606.00 ms. All 60 paired samples across five views recorded
120 draws and 277,680 primitives per viewport in 60 frames. Each pair
released 64 bytes and retained no objects. The process peaked at
243,265,722 bytes with both yards loaded.

The single-yard sections matched motion, 46,769 draws, 59,663,642
primitives and zero retained objects. Viewport CPU totals were
117.83 / 120.96 ms before and 102.98 ms after. GPU totals were
426.98 / 440.62 ms before and 687.37 ms after. The isolated side
view also took 34.64 µs more GPU time per frame on average, above
the two identical-mesh differences of 24.08 and 10.02 µs. Results
are mixed. Keep this study local to the lab and repeat the side and
single-yard checks at comparable GPU clocks before promotion.

###### Hatchet thumb shape

The [finger placement pass](../../.build/survivor-anatomy/20261227T025741788935Z/grip.webp)
left the 241 thumb vertices fixed. The visible outline of the last
segment stayed the same in first person. The fuller middle finger sat
behind it. The thumb already lay only 8.57° below horizontal in the
4K carry view. The old straightness check could pass at that angle.
The [projection check](../../reports/checks/20261226T153455643522Z/thumb-projection.py.txt)
compares the visible thumb from ring 7 to the tip at half-pixel spacing.
The [first two masks](../../reports/checks/20261226T153455643522Z/thumb-projection.log)
match exactly. The new shape changes 14,867 sample locations.

Compare the [same three views](../../.build/survivor-anatomy/20261227T032826049054Z/grip.webp)
with the previous pose above and the new one below. Left to right, the
cameras show first person, the palm and the end of the handle.
Use the study survivor and item **2** in the yard. Check the nail,
the silhouette of the knuckle and the small shadow over the middle finger.
See [standing](../../.build/survivor-anatomy/20261227T033047508815Z/stand.webp),
[walking](../../.build/survivor-anatomy/20261227T033047508815Z/walk.webp),
[detail](../../.build/survivor-anatomy/20261227T033047508815Z/grip.webp),
[grey](../../.build/survivor-anatomy/20261227T033047508815Z/clay.webp) and
[textured](../../.build/survivor-anatomy/20261227T033047508815Z/skin.webp) views.

The [baker](../../authoring/lab_survivor/bake_hatchet.gd) now seats the
four fingers first, then raises the thumb knuckle and directs the last
link across the index and middle fingers. The tip continues straight.
The [skin bake](../../authoring/lab_survivor/grip_light.gd) leaves more
skin around the nail. The first three thumb rings, palm, wrist and all
four fingers have identical positions to the previous study.

| Check | Previous | Revised |
|---|---:|---:|
| Ring 7 to tip, first person | 8.57° | 34.38° |
| Ring 7 to tip length | 20.39 mm | 20.39 mm |
| Tip to middle finger | 2.53 mm | 1.88 mm |
| Thumb pad within 0.7 mm of index / middle | 95.5 / 37.3 mm² | 157.7 / 50.1 mm² |
| Little finger lower edge | 607.5 px | 607.5 px |

The [4K proof](../../reports/checks/20261227T033047508815Z/console.log) measures the
projected angle and all four lower edges. The [yard test](../../tests/character_calibration.gd)
also rejects thumb triangles whose altitude is at most 3% of their longest
edge. Compare [previous, A and B](../../.build/survivor-anatomy/20261227T031450558162Z/grip.webp),
[A, C and D](../../.build/survivor-anatomy/20261227T031924077292Z/grip.webp) and
[C, E and F](../../.build/survivor-anatomy/20261227T032300517083Z/grip.webp).
E compressed a triangle at the thumb base to 0.098 mm and a ratio of
0.013. The revised fit G keeps a minimum altitude of 0.317 mm and a
minimum ratio of 0.052. The [previous pose](../../.build/survivor-anatomy/20261226T153455643522Z/saved-finger-positions.res)
and [source patch against b3d0e712](../../reports/checks/20261226T153455643522Z/thumb-shape-baseline.patch)
preserve the baseline for this comparison.

The offline [first](../../reports/checks/20261226T153455643522Z/thumb-profileBefore1.log)
and [second](../../reports/checks/20261226T153455643522Z/thumb-profileBefore2.log) controls
took 3.390 and 3.488 s. The [first](../../reports/checks/20261226T153455643522Z/thumb-profileAfter1.log)
and [second](../../reports/checks/20261226T153455643522Z/thumb-profileAfter2.log) revised
bakes took 4.937 and 4.660 s during other Godot activity. The measured
peaks were 144,187,522 and 144,294,403 bytes respectively. Each retained
31,740,350 bytes and 58 objects. Both versions have 2,170 vertices and
12,744 indices, take 213,559 bytes and pass the hand and handle crossing
checks.

Repeat the preceding yard command with the thumb shape study allowance.
The four runs matched all 360 ticks of motion, 46,769 draws, 59,663,642
primitives and zero retained objects.

| Yard run | Main thread million cycles | Update and present ms | Viewport CPU ms | GPU ms | Retained B | Peak B |
|---|---:|---:|---:|---:|---:|---:|
| [Previous 1](../../reports/checks/20261227T031018972962Z/console.log) | 321.89 | 126.74 | 102.22 | 354.26 | 2,232 | 217,552,266 |
| [Previous 2](../../reports/checks/20261227T031047570511Z/console.log) | 329.11 | 130.34 | 101.60 | 604.36 | 2,232 | 217,552,266 |
| [Revised 1](../../reports/checks/20261227T033229326076Z/console.log) | 377.60 | 149.35 | 119.01 | 578.85 | 6,792 | 217,561,829 |
| [Revised 2](../../reports/checks/20261227T033349891079Z/console.log) | 392.60 | 154.80 | 128.68 | 370.91 | 6,792 | 217,560,119 |

The [alternating authoring replay](../../reports/checks/20261226T153455643522Z/thumb-bake-verify.log)
matches both the mesh arrays and compressed skin bytes in all eight
bakes. [Replay script](../../reports/checks/20261226T153455643522Z/replay-thumb.gd)
arguments are `-- AABBBABA` with A for previous and B for revised. The
first two A bakes took 3.25 and 3.33 s. The last two A bakes took 5.09
and 4.61 s, spanning the B times of 4.61 to 4.90 s. These measurements
include other activity. The fitting and texture generation run offline.

The [paired render comparison](../../reports/checks/20261227T033456238083Z/console.log)
put both grips in separate yards in one process, then reversed their
render order. Camera positions matched. Mean CPU time across orders
was 93.10 ms previous and 92.94 ms revised, with GPU totals of 700.04
and 693.32 ms. The [probe](../../reports/checks/20261226T153455643522Z/thumb-profile-pair.gd.txt)
then checked five views with two identical-mesh controls and four
comparisons per order. All 60 pairs drew 120 calls and 277,680
primitives per viewport over 60 frames. Each pair released 64 bytes
with zero net objects. Process peak was 243,498,626 bytes.

| View | CPU change µs/frame | GPU change µs/frame | Identical-mesh GPU differences µs/frame |
|---|---:|---:|---:|
| Standing | +2.16 | −0.44 | −25.91 / −11.65 |
| Walking | +1.48 | −1.68 | +13.23 / −23.93 |
| Palm | −3.16 | −2.21 | −98.53 / −0.87 |
| Thumb end | +1.26 | −3.09 | +27.69 / +16.37 |
| Side | +1.99 | +13.19 | +23.63 / −36.97 |

The [carry replay](../../reports/checks/20261227T033746459409Z/console.log)
alternates which yard updates first each tick. It compares all 360 hand
transforms, joint rotations, camera paths and rendered work, then swaps
the viewport order. The [script](../../reports/checks/20261226T153455643522Z/thumb-carry-check.gd.txt)
runs both orders with the old mesh in both yards, compares the two grips
twice in both orders, then repeats the identical-mesh controls. Each yard
used 6,135 draws and 18,934,294 primitives. Motion matched exactly. The
update and presentation calls retained zero bytes and zero objects in
both yards. This measures net retention only. Process peak was
242,792,860 bytes.

| Mean per 360 ticks | Previous | Revised | Two identical-mesh differences |
|---|---:|---:|---:|
| Update and present, million cycles | 265.712 | 266.095 | −0.313 / −1.949 |
| Update and present, ms | 105.210 | 105.577 | +0.168 / −0.715 |
| Viewport CPU, ms | 94.241 | 95.050 | +0.782 / +0.116 |
| Viewport GPU, ms | 745.242 | 739.130 | +2.285 / −5.123 |

The [matched single-yard check](../../reports/checks/20261226T153455643522Z/thumb-single-matched.patch)
repeats the separate runs with identical preflight checks. Set
`TF_GRIP_STUDY_ARM` to A for the previous hand or B for the revised
one with this diagnostic patch. The log verifies the selected mesh
hash. The first diagnostic draft had a [local name conflict](../../reports/checks/20261227T034130489124Z/console.log)
and produced no samples. The following five runs used the corrected
probe. They matched the motion and work counts above. Each retained
2,232 bytes and zero objects, with peak memory of 217,567,693 bytes
except B1 at 217,565,999 bytes.

| Run | Update and present, million cycles | Elapsed ms | Viewport CPU ms | GPU ms |
|---|---:|---:|---:|---:|
| [A1](../../reports/checks/20261227T034304031418Z/console.log) | 325.62 | 128.59 | 104.36 | 627.73 |
| [A2](../../reports/checks/20261227T034336386935Z/console.log) | 318.35 | 126.20 | 100.22 | 784.93 |
| [B1](../../reports/checks/20261227T034408021239Z/console.log) | 312.46 | 123.85 | 103.74 | 697.16 |
| [B2](../../reports/checks/20261227T034440118129Z/console.log) | 317.50 | 126.34 | 112.94 | 868.51 |
| [A3](../../reports/checks/20261227T034511054809Z/console.log) | 312.37 | 123.84 | 109.57 | 794.00 |

Keep the pose local to the study survivor. The 4,560-byte difference
did not recur. Update times stayed within the controls, but B2 exceeded
the other viewport CPU and GPU totals. The paired viewport CPU
comparisons also differed in sign. Review rendering under comparable
load and GPU clocks before promotion. Player review of the new shape
is open. Empty hands and the production player are unchanged.

###### First-person pitch stability

**Study checkpoint, 27 December 2026.** In `yard.study.tscn`, use the first-person
study survivor at station 1 with hands raised. Select **2** for the hatchet or
**8–0** for empty hands. Look from level to 55° down, then to the 86° limit.
At `9a207bb7` the grip moved almost off the right edge and came back. A test
that bounded each one-degree step allowed a large cumulative shift. Empty
wrists stayed in place but the elbows changed direction as the camera turned.

The wrist limit used a shoulder fixed to the body while the grip followed
the camera. In `mannequin.gd` the study survivor now solves raised hands and
elbows relative to the level view, then turns the pose with the camera.
`joint.gdshader` fits the sleeve back to the vest. Switching to third person
clears the offset. `anatomy/right_straight.gd` applies the same rule during
the punch while the torso can still turn. The hatchet and 05B meshes,
movement, belt input and camera controls are unchanged.

- [Before and after](../../.build/survivor-anatomy/20261227T075057528739Z/comparison.webp)
  shows the same yard and camera for each pair. The [comparison script](../../reports/checks/20261227T072234777546Z/pitch-match-poseA.txt)
  replayed the saved arm functions and sleeve shader. All six socket positions
  [match the two measured runs](../../reports/checks/20261227T075057528739Z/console.log).
- [Raised hands and hatchet](../../.build/survivor-anatomy/20261227T074821486782Z/pitch.webp)
  shows level, 55° and 86° down with a 1.65 m eye and 77° vertical FOV.
  At 1080p the hatchet's maximum displacement fell from 412.41 px to below
  0.002 px. Across 170 angles per slot the maximum arm drift was below
  0.001 mm. The 436-sample moving wrist test still limits bend to 10.64°.
- [Prior grip](../../.build/survivor-anatomy/20261227T071107957206Z/grip.webp)
  and [current grip](../../.build/survivor-anatomy/20261227T074821486782Z/grip.webp)
  use 4K crops at 22° down, 1.68 m and 75° FOV. The old [finger test](../../reports/checks/20261227T072557101544Z/console.log)
  assumed the displaced wrist position. Keep the four marked edges checked at
  that origin and independently require the live projection to match the
  original level view within one pixel. These are isolated Godot 4.7.2 renders
  of the existing lab assets. [Source hashes and settings](../../.build/survivor-anatomy/20261227T074821486782Z/review.json)
  include the unchanged grip mesh.

The [first trial](../../.build/survivor-anatomy/20261227T072436720288Z/pitch.webp)
left a [217 mm discrepancy](../../reports/checks/20261227T072234777546Z/pitch-one.log)
between the virtual shoulder and the vest. After fitting the sleeve, the
[root check](../../reports/checks/20261227T072234777546Z/pitch-combined-b.log)
measured less than 0.001 mm residual. A [further check](../../reports/checks/20261227T072234777546Z/pitch-items-trail.log)
found up to 474 mm of elbow drift with other tools and 14.6 px of wrist
drift during a punch. [Repeating the movement and punch poses](../../reports/checks/20261227T072234777546Z/pitch-items-after.log)
kept wrist drift below 0.01 px. The permanent check covers six other tools
and 27 interpolated strike poses at four angles.

From `TerraForest/`, run the following for the motion and pitch checks.
Replace `--no-captures` with `--proof` for the six views and grip crop.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 180 --require "CALIBRATION failures=0" -- --yard-review --survivor --study-survivor --hands-05b --hatchet-study --pitch-study --no-captures
```

**Cost remains open.** Both control runs failed the new stability assertions.
The 340 pitch samples at 960 × 540 yielded the following totals.

| Run | Update and present, million cycles | Elapsed ms | Viewport CPU ms | GPU ms | Draws | Primitives | Process peak bytes |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Control 1](../../reports/checks/20261227T072234777546Z/console.log) | 280.42 | 111.44 | 121.03 | 856.83 | 79,429 | 171,200,608 | 218,122,528 |
| [Control 2](../../reports/checks/20261227T072329202810Z/console.log) | 262.55 | 103.78 | 115.89 | 1,086.36 | 79,429 | 171,200,608 | 218,122,528 |
| [Revised 1](../../reports/checks/20261227T074115045764Z/console.log) | 254.95 | 103.54 | 119.45 | 1,138.69 | 79,453 | 171,223,568 | 218,826,144 |
| [Revised 2](../../reports/checks/20261227T074856897580Z/console.log) | 256.47 | 103.72 | 123.74 | 1,044.44 | 79,453 | 171,223,568 | 218,903,824 |

All four sweeps retained 464 bytes and zero objects. Peak includes the test
script and resources. These counters measure net retention. For six batches
of 10,880 solves each, median cycles per solve changed from 34,672 to 33,067
with empty hands and from 32,012 to 33,007 with the hatchet. Each batch
retained 160 bytes and zero objects. In the separate 360-tick carry replay,
draws fell from 46,769 to 46,763 but both revised viewport CPU and GPU
totals exceeded both controls.

The [paired test](../../reports/checks/20261227T072234777546Z/pitch-pairs-warmA.txt)
ran two identical controls and four comparisons with alternating viewport
order. [Mean GPU time per 96 frames](../../reports/checks/20261227T074429142140Z/console.log)
went from 234.11 to 228.57 ms for the hatchet, 242.36 to 244.45 ms in
stride, 245.20 to 243.24 ms for a generic tool and 247.31 to 247.84 ms for
the strike. Keep the correction limited to the study survivor. Repeat the carry and
pitch tests with matched GPU clocks, load and preflight checks. Verify
the visible seam while lowering near a wall and get player feedback on
the framing before considering normal play.

#### Third-person crouch

The old human crouch extended both arms in front of the face, put both
feet on the same line and kept an upright walk's 1.4 m stride. On a
two-metre crouch walk the knees rose 121 mm above the hips. The torso
stopped turning and a planted boot moved 107 mm in a single tick.

The [study pose](../../addons/addon_character_calibration/anatomy/crouch.gd)
only runs for the grounded study human in third person. The torso hinges
at the hip, the neck brings the face back up and the free arm balances
the tool side. The elbow tracks the outside of its knee. The feet take
short alternating steps, transfer weight and roll the rear heel. A turn
can interrupt a swing. The free boot lands before a new step starts.
The motor, collider, view transform, FOV and first-person targets are
unchanged. No new model, tool or animation library is required.

Use the [study yard controls](../../addons/addon_character_calibration/README.md)
and the existing [study bake](../../authoring/lab_survivor/README.md#survivor-shape-and-workwear).
Select the human, **V** to third person and **8** for empty hands. Hold
**Ctrl** while still, walk, reverse and stop without releasing crouch.
Compare **2** for the hatchet. Press **F** to lower the arms while still.
Review the body from the side as well as over the shoulder.

Run the [comparison](../../tests/crouch_study.gd) from the Godot project
within the [study allowance](../../docs/DEVELOPMENT_RETENTION.md#third-person-crouch-study).

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 210 --require "CALIBRATION failures=0" -- --yard-review --survivor --study-survivor --crouch-study --no-captures --gait-regression
```

Omit `--gait-regression` for the timed yard and joint checks alone.
Append `--original-crouch` to that shorter command for the control.
Replace `--no-captures` with `--proof` for stills or remove it for 30 fps
videos. The two five-second shots use the same 60 Hz simulation, 1.65 m
standing eye setting and 77° lens. Three additional perspective cameras
capture the front quarter, side and rear quarter outside timing runs.
The actual chase camera runs in all cases.

Local captures are under `.build/survivor-gait/<receipt>/`. The control
is `20261227T111519787848Z` and the rebuilt motion is
`20261227T113650103758Z`. Compare the previous and rebuilt rows in
`crouch-comparison.mp4` or see the larger `poses.webp` and `sequence.webp`.
`review.json` identifies the model and recordings. `conversion.json`
identifies the playback copy, the three review frames and the incomplete
first encode, which was rejected at the size limit.

The [test](../../tests/crouch_study.gd) uses the floor below each ankle to
classify contact. On the flat forward walk the largest displacement in
consecutive contact samples was 0.36 mm. Peak knee flexion fell from
136.8° to 118.7°. The hips remained at least 11.5 mm above the knees and
the torso turned through 12°. The recorded motor and stance-height trace
had the same hash `381221844` for both poses and both equipment states.
These are joint and contact measurements. A centreline clearance check
does not guarantee separation of every fabric or finger vertex.

The direction sweep originally found a 45 mm crossover on a lateral
reversal. After correcting that, the diagonal test still found only 94 mm
between ankles. The sweep in `reports/checks/20261227T113524484536Z/`
kept at least 181 mm between ankle centres across 3,000 samples. It also
checked constant bone lengths, rest, switching views, the 436-sample
first-person wrist sweep and the earlier upright walking and stair cases.
The stair checks cover the established upright gait. Visual acceptance
of the new low stance in play remains with the player.

The [crouch snapshot](https://github.com/BoQsc/TerraForest/commit/ca0f85355b4a9ba0dc1bd77647075fb0f7c45309)
preserves the reported [sleeve overlap](#crouch-sleeve-alignment).

**Timing remains open.** The two unchanged yard runs
`20261227T111351691942Z` and `20261227T111413229299Z` took 490.3 and
422.7 million thread cycles for 600 ticks. The table gives subsequent
alternating controls and trials. Each row combines 300 empty and 300
hatchet ticks. The final column measures the pose alone over 3,600
additional ticks, including settling and reuse.

| Private desktop receipt | Pose | Yard cycles, millions | Yard elapsed, ms | Viewport CPU / GPU, ms | Pose only, µs/tick |
|---|---|---:|---:|---:|---:|
| 20261227T113847998439Z | Original | 580.2 | 239.1 | 227.9 / 1789.8 | 12.31 |
| 20261227T113908648460Z | Rebuilt | 442.2 | 173.5 | 190.6 / 1112.6 | 11.94 |
| 20261227T113928951751Z | Original | 459.0 | 180.8 | 197.3 / 1370.1 | 12.44 |
| 20261227T114119514998Z | Rebuilt | 428.2 | 167.2 | 202.1 / 1626.0 | 14.64 |

The longer transitions required 2,290 solves against 2,098 before.
Both pose loops retained 160 bytes and zero additional objects. Their
static memory peaks were within 136 bytes of each other. Peak dedicated
GPU memory was 662,003,712 bytes in all four runs. The empty view kept
48,507 draws. The changed hatchet silhouette reduced the total in that
view by five draws and 21,240 primitives. Post-draw p99 intervals across
the 600 ticks were 19.45, 17.53, 19.99 and 17.66 ms in table order.
The runner recorded clocks from 450 to 2,130 MHz. Pose time and viewport
GPU time varied in both directions. Keep this in the study yard pending
visual review and paired runs at comparable clocks and load in the target
host. These samples cannot establish cost parity for gameplay.
The final regression replay `20261227T114253922577Z` repeated the contact
and separation results with zero failures. Its unpaired joint loop took
18.34 µs per tick, outside the paired range above.

#### Crouch sleeve alignment

The shirt cut into the arm when the crouched survivor turned his chest.
The sleeve began in the rotated shoulder frame but bent from a fixed
T-pose axis at the cuff. [Arm fitting](../../addons/addon_character_calibration/mannequin.gd)
now derives both rotations from the same shoulder frame in sleeve space.
The mesh, wrist and grip transforms, animation timing and camera are unchanged.

Hold **Ctrl** and walk with **V** set to third person in the study yard.
Watch the right elbow from behind, then the left as it swings forward.
Compare empty hands on **8** with the hatchet on **2**. To capture the
same close-ups in an isolated yard, run this from the Godot project.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 210 --require "CALIBRATION failures=0" -- --yard-review --survivor --study-survivor --crouch-study --cuff-review
```

In `.build/survivor-gait/<receipt>/cuffs.webp` the top row shows empty
hands and the bottom row shows the hatchet. Left to right, the views
show the right arm at rest and the left and right arms in motion.
The local captures use the study survivor and the lab's own cameras.
The matching `review.json` identifies the mesh, scripts and image hash.

| Godot receipt | Cuff centre offset, maximum | Least projected cloth clearance |
|---|---:|---:|
| 20261227T115253035780Z, reproduced | 58.25 mm | −22.67 mm |
| 20261227T115624951033Z, corrected | <0.001 mm | 7.31 mm |

The [check](../../tests/crouch_study.gd) follows the two shader axes
43 mm above each elbow for 300 ticks with each loadout. Halfway between
physics samples the largest offset was 1.96 mm or less. At the six
photographed poses it also projects actual arm and cuff vertices onto
the sleeve cross section. This checks the rolled edge. Inspect the
surrounding folds and motion in play before accepting the appearance.

The movement replay `20261227T115735390050Z` passed 3,000 direction
samples, including reversals and lowered arms. Maximum cuff drift was
below 0.001 mm. The existing wrist, squat, walking and stair checks passed.

Run the same command with `--no-captures` in place of `--cuff-review`
for the yard and 9,600 direct sleeve updates. The control used the
snapshot's `_fit_arm` with the same test. Both variants retained zero
bytes and zero additional objects in the sleeve loop. Each yard run
produced 98,209 draws and 272,089,980 primitives over 600 ticks. All
four peaked at 662,003,712 bytes of dedicated GPU memory.

| Private desktop receipt | Sleeve fit | Sleeve cycles, millions | µs/update | Viewport CPU / GPU, ms |
|---|---|---:|---:|---:|
| 20261227T115541038911Z | Original | 50.76 | 2.12 | 192.6 / 1776.3 |
| 20261227T115603586730Z | Original | 59.20 | 2.48 | 190.1 / 1561.3 |
| 20261227T115652889342Z | Corrected | 48.18 | 2.01 | 185.6 / 1807.6 |
| 20261227T115714211008Z | Corrected | 48.86 | 2.11 | 190.9 / 1291.0 |

The additional movement replay took 2.86 µs per sleeve update. GPU
clocks differed and the direct timings varied. This checkpoint is limited
to the study yard. Repeat the comparison at matched load before promotion.

#### Supply grips

**27 December 2026 checkpoint. Visual and performance review remain open.**
The study survivor's [right hand](../../addons/addon_character_calibration/anatomy/survivor_hands.gd)
owns the current 05B pose and fitted hatchet grip. The bottle, grass and
twig bundle use the axe mesh directly. Other holds rotate sections of
05B, with the fitted grip's palm and thumb saddle. The
[shared poses](../../addons/addon_character_calibration/anatomy/hand_standard.gd)
and [item placements](../../addons/addon_character_calibration/anatomy/palm_item.gd)
are separate. The host supplies the original item mesh. In the yard
press **Tab**, try **1–8**, and left-click. Use **9** for empty hands,
then **Tab** and **2** for the axe.

| Local captures from the isolated Godot replay | Review |
|---|---|
| [Flat support](../../.build/world-hands/20261227T151305316162Z/food.webp) and [earlier grip](../../.build/world-hands/20261227T155614267403Z/food.webp) | Rejected. The flat palm and item obscured the hand. |
| [Folded packet trial](../../.build/world-hands/20261227T164453258637Z/after-219.webp) and [stock tray](../../.build/world-hands/20261227T165511500300Z/food.webp) | Discarded the local replacement food meshes. The second view hides most fingers. |
| [Checkpoint close-ups](../../.build/world-hands/20261227T165720125185Z/food.webp) and [eight gestures](../../.build/world-hands/20261227T170218298488Z/TerraForest-supplies.mp4) | The loop samples 256 frames at 20 Hz. Each use starts from a settled slot. Review the berry hold at 6.4 seconds, especially the two free fingers when the palm turns up. |
| [World hold](../../.build/world-hands/20261227T170459343586Z/held-219.webp), [pinch](../../.build/world-hands/20261227T170459343586Z/pinch-219.webp), [recovery](../../.build/world-hands/20261227T170459343586Z/after-219.webp) | Same study human with the gameplay HUD. A stack debit used to restart the draw and [jump 255 mm](../../reports/checks/20261227T155948602828Z/console.log). [Retaining the attachment](../../reports/checks/20261227T160103714276Z/console.log) prevents the jump. |

The [mesh check](../../tests/study_supply_grip.gd) compares topology,
primary UVs, palm coverage, finger widths and joint lengths with the
references. It checks contacts on principal surfaces, using an approximate
envelope. A pass cannot judge the silhouette, pinch or weight of an item.
The [yard](../../reports/checks/20261227T165834598992Z/console.log) checked
37 items, including 29 additional inventory models. The
[world replay](../../reports/checks/20261227T170459343586Z/console.log)
passed 193 checks, including consumption and interrupted uses.

**Performance exception for this checkpoint only.** Across the same
864 ticks and camera sequence, [control A](../../reports/checks/20261227T160318779069Z/console.log)
and [control B](../../reports/checks/20261227T160345630786Z/console.log)
used 423 and 429 million cycles. The [checkpoint](../../reports/checks/20261227T165834598992Z/console.log)
used 482 million, while first equips fell from 123 and 110 million to
23 million. Total measured GPU time was 4164, 3887 and 3864 ms.
Draw calls changed from 143022 to 143052, primitives from 430299968 to
430341468, retained objects from 12 to 8 and peak memory from 217.48
to 217.65 MB. The poses and visible work differ. Repeat the comparisons
under matching load and check allocation counts before promotion.
Original stays the default. The editor study still requires the local bake.

Run from the Godot project with the study bake present. For the rack movie
append `--world-frames --grip-movie`. For the world sequence replace
`--yard-only` with `--items-only --world-frames`. The
[capture limits](../../docs/DEVELOPMENT_RETENTION.md#world-hand-actions)
apply to all runs.

```powershell
py -3 -B tools/run_godot_check.py world_player_actions --isolated-render --timeout 110 --require "failures=0" -- --world-hands --lab-study-survivor --supply-grip --rest-grip --yard-only
```

##### Outer palm and book support

**27 December 2026. Local review only.** The player saw a straight edge
from the wrist to the lower cover, with all four fingers hidden. The 05B
curl rotated vertices according to height. On the shorter little finger
this pulled opposite sides of its pad together. The original tests
preserved the already flattened shape across every supply pose.

The [new checks on the old meshes](../../reports/checks/20261227T174405710586Z/console.log)
reproduced a 5.14 mm pad instead of 12.43 mm in all eleven intermediate
grips. The [rest fit](../../addons/addon_character_calibration/anatomy/hand_rest.gd)
with `--rest-grip` turns complete rings and rounds the outer palm
between fixed wrist and web rows. The [item rig](../../addons/addon_character_calibration/anatomy/hand_standard.gd)
tracks UV seam copies by source vertex. Earlier trials
[clipped the tin and bread](../../reports/checks/20261227T173255160913Z/console.log) or
[missed the index seam](../../reports/checks/20261227T174507528555Z/console.log).

| Isolated Godot captures at 77° vertical FOV and 1.65 m eye level | What to check |
|---|---|
| [Manual before and after](../../.build/world-hands/20261227T174736973833Z/manual.webp) | Lower row hides the item without releasing the grip. The little fingertip now sits 6.8 mm below the cover. |
| [Berry hold](../../.build/world-hands/20261227T174736973833Z/berries.webp) and [contact views](../../.build/world-hands/20261227T175715843747Z/contact.webp) | The index and middle fingers carry the tray. Check the overlap of the two free fingers and skin stretching along the outer edge. |
| [Hold, use and return](../../.build/world-hands/20261227T175715843747Z/in-game.webp) | Unchanged stock items, reading and eating timing. The [world check](../../reports/checks/20261227T175730525020Z/console.log) exercised inventory use and cancellation in TerraForest. |
| [Both empty hands, manual and berries](../../.build/world-hands/20261227T180246420656Z/palms.webp) | See the palm, little-finger side and back without the prop. The observer hides the object without changing the fingers. |

The [first capture](../../reports/checks/20261227T180246420656Z/console.log)
saved the palm views but then hit a shader error on stone. In first person
[a bottle's material survived](../../reports/checks/20261227T180418441273Z/console.log)
switching to an empty slot. Foreground depth had no surfaces left on
which to clear the overrides. The trial hides the attachment and keeps
its mesh until the next equip. The [slot replay](../../reports/checks/20261227T181050953744Z/console.log)
passed 721 checks over 37 items. The [capture replay in memory](../../reports/checks/20261227T181137404844Z/console.log)
completed all seven sheets and 545 checks. Follow the [hand checks](../../docs/PLAYER_VIEWS.md#supply-hand-checks)
when authoring another pose.

**Performance remains open.** Before the attachment change,
[two runs per grip in one process](../../reports/checks/20261227T175913701454Z/console.log)
averaged 434.5 and 425.7 million cycles for the previous and revised
hands over 864 draws. Both averaged 187.5 ms of thread CPU time.
Viewport CPU time averaged 299 and 289 ms and GPU time 4346 and 4213 ms.
The book enters the viewport at a different angle. Draw counts varied
from 143052–143054 to 143040–143044. Both last runs retained two objects
and 4004 bytes. In separate [previous](../../reports/checks/20261227T180039748223Z/console.log)
and [revised](../../reports/checks/20261227T180125150314Z/console.log)
setup runs the live rig retained ten objects each. Its live memory fell
from 610808 to 610656 bytes while Godot's peak rose from 217.715 to
217.870 MB. This peak includes startup and script loading.

For the empty-slot check, warm the three items, then repeat **9, 6, 5, 1**
24 times. Clearing the mesh on the empty slot reproduced 72 incorrect
materials and retained 24 extra materials in both [first](../../reports/checks/20261227T181406251889Z/console.log)
and [second](../../reports/checks/20261227T181428216121Z/console.log)
controls. Both [trial A](../../reports/checks/20261227T181444084659Z/console.log)
and [trial B](../../reports/checks/20261227T181500427775Z/console.log) had
zero wrong and zero extra materials. All drew 15792 calls and 47756160
primitives. Retained memory fell from 569691 to 370875 bytes and live
objects from 71 to 47. The corrected materials took more GPU time in
these separate runs, 228–236 ms against 192–209 ms.

In the [alternating replay](../../reports/checks/20261227T181553441633Z/console.log)
of 64 switches per block, excluding two warmups, equip and foreground sync
averaged 71.6 against 70.3 million cycles. Each block drew 10528 calls.
Mean viewport CPU time went from 24.7 to 23.8 ms and GPU time from 145.9
to 151.9 ms. The GPU difference of 0.09 ms per frame was smaller than
the 0.36 ms control spread. The updated material is visible in the
corrected path. Keep the study opt-in. Repeat at matched clocks and
check the startup peak before promoting the correction.

The [longer paired check](../../reports/checks/20261227T181934407616Z/console.log)
held each selection for three rendered frames. After two warmups, eight
pairs of 32 switches each took 35.04 and 33.12 million cycles on average,
27.34 and 23.44 ms of thread CPU and 229.74 and 225.11 ms of viewport GPU
time per block. Viewport CPU averaged 35.65 and 35.68 ms. Paired GPU
variation was 8.23 ms per 96 frames, about 0.086 ms per frame. Smaller
differences remain hard to distinguish. Both paths drew 15792 calls,
retained 288 bytes with zero net new objects and set no new peak after
warmup. All 192 nonempty selections used their own materials on the
revised path. The earlier one-frame GPU increase did not repeat here.

##### Bread thumb placement

**27 December 2026, opt-in checkpoint.** The user inspected and approved
the first-person Trail bread grip in the interactive lab and requested
this snapshot with performance review still open. Start
`res://addons/addon_character_calibration/yard.study.tscn` with
`-- --rest-grip --bread-grip`. Press **Tab**, then **3**. Omit
`--bread-grip` for the saved hold. Only the wide Trail bread hold uses the
new thumb placement. The first trial seated the thumb root but left the tip
turned out. Moving the tip alone either cut into the crust or reopened the
gap. The final pass rotates the thumb toward the index finger from the
same trial palm, preserving 05B section sizes, UVs, textures, the other
digits, the loaf and the eating motion.

Compare the previous trial above the latest in the
[uncovered hand](../../.build/world-hands/20261227T192015830175Z/bread-web.webp)
and [three angles](../../.build/world-hands/20261227T192015830175Z/bread-grip.webp).
The [first-person comparison](../../.build/world-hands/20261227T192015830175Z/bread-match.webp)
has the latest on the right. Check the [lab](../../.build/world-hands/20261227T192015830175Z/bread-first-person.webp)
and [world](../../.build/world-hands/20261227T192158463079Z/lab-held-218.webp)
at gameplay scale. Fresh captures compare the saved hold with the latest pose.

```powershell
py -3 -B tools/run_godot_check.py world_player_actions --isolated-render --timeout 175 --require "failures=0" -- --world-hands --lab-study-survivor --supply-grip --rest-grip --bread-grip --yard-only
```

Append `--world-frames` for pictures. Substitute `--items-only` for the
world replay. The [yard check](../../reports/checks/20261227T192038334860Z/console.log)
passed 734 checks. From saved to revised, thumb-to-index span fell from
59.58 to 51.63 mm. The tested thumb had zero nonadjacent skin crossings
and zero bread intersections, down from 20 and 7 respectively. Sixteen
pad faces came within 1 mm of the crust, nearest 0.21 mm.

The [paired test](../../reports/checks/20261227T192320571089Z/console.log)
measured five blocks of 192 uncached assemblies per pose. Median cycles
per build were 1.328 and 1.290 million, retaining 2424 bytes and one
object each. A cached 108-tick block took 51.72 and 51.68 million cycles,
37.10 and 37.52 ms viewport CPU, 204.5 and 270.9 ms GPU. Both drew
17820 calls and 54180360 primitives, retained 216 bytes with zero net
objects and peaked at 219.14 MiB static memory.

The [first](../../reports/checks/20261227T183719982896Z/console.log) and
[second](../../reports/checks/20261227T183814579698Z/console.log) controls
and the revised yard run covered 864 ticks, 37 items and 11 poses each.
Camera hash 1089153544, 143040 draws, 430271292 primitives, 150415 retained
bytes and eight net objects matched. Cycles were 428.8, 437.7 and 498.0
million. Thread CPU took 171.9, 218.8 and 234.4 ms, viewport CPU
289.7, 292.5 and 353.6 ms and GPU 1436, 1369 and 2465 ms. Peak static
memory was 217.88, 217.88 and 218.10 MiB.

In the world [first](../../reports/checks/20261227T185800934691Z/console.log)
and [second](../../reports/checks/20261227T190034272218Z/console.log)
controls and [revised run](../../reports/checks/20261227T192158463079Z/console.log),
one loaf took 78 ticks, one debit and 720000 nutrition. Bread used 98.4,
108.3 and 127.9 million cycles and 689, 550 and 602 ms GPU. All drew
85910 calls and 298855040 primitives and retained 1588 bytes with zero net
objects. Concurrent work and varying clocks limit attribution. Keep this
opt-in until a quiet matched rerun rules out a cost regression.

##### Held item thumb review

Opt-in snapshot, pending cost review and player feedback. The previous
[supply poses](../../.build/world-hands/20261227T193758333125Z/eye-all.webp)
kept rotating the thumb from the old palm even after the bread fix.
The approved bread hand and the fitted hatchet still serve as the controls.
Use the [study yard](../../addons/addon_character_calibration/yard.study.tscn)
with `-- --rest-grip --grip-fit`, then **Tab** for supplies. For the control
replace `--grip-fit` with `--bread-grip`. The user approved bread only.

The [right-hand rig](../../addons/addon_character_calibration/anatomy/hand_standard.gd)
reuses the 05B loops, textures and bread web. It rotates successive thumb
sections about their own centres. Shared contacts reuse the same mesh.
[Item mounts](../../addons/addon_character_calibration/anatomy/palm_item.gd)
seat the bottle, nails, sheet pieces and rods. The [tool mount](../../addons/addon_character_calibration/anatomy/survivor_hands.gd)
clears the assembly handle. Original joint and mount data are CC0-1.0,
fitted with Codex and local numerical measurements of the existing game
meshes. New code is 0BSD. No new food, tool or character art.

Compare the previous and fitted grips in columns one and two, then the
same pair with the item hidden in columns three and four.
[Apple, tin, berries, manual](../../.build/world-hands/20261227T200152535385Z/thumb-match-1.webp) and
[letter, stone, plant, nails](../../.build/world-hands/20261227T200152535385Z/thumb-match-2.webp) use the same
camera and current item attachment for both poses. See the [complete
first-person set](../../.build/world-hands/20261227T200152535385Z/eye-all.webp) in the following row order.
Each link shows palm, thumb edge, back, little edge and fingertips.

| Held items in row order | IDs |
| --- | --- |
| [Bread, apple, tin, berries](../../.build/world-hands/20261227T200152535385Z/held-218-229-217-219.webp) | 218, 229, 217, 219 |
| [Manual, letter, journal, bottle](../../.build/world-hands/20261227T200152535385Z/held-214-215-216-230.webp) | 214, 215, 216, 230 |
| [Minerals](../../.build/world-hands/20261227T200152535385Z/held-201-202-203-211.webp) | 201, 202, 203, 211 |
| [Stems and flowers](../../.build/world-hands/20261227T200152535385Z/held-204-206-207-208.webp) | 204, 206, 207, 208 |
| [Bushes, grass and twigs](../../.build/world-hands/20261227T200152535385Z/held-209-212-205-210.webp) | 209, 212, 205, 210 |
| [Nails and loose supplies](../../.build/world-hands/20261227T200152535385Z/held-213-220-224-225.webp) | 213, 220, 224, 225 |
| [Coil, rods and equipment](../../.build/world-hands/20261227T200152535385Z/held-226-227-301-302.webp) | 226, 227, 301, 302 |
| [Bags](../../.build/world-hands/20261227T200152535385Z/held-221-222-223-228.webp) | 221, 222, 223, 228 |
| [Wearable items](../../.build/world-hands/20261227T200152535385Z/held-303-304-305-306.webp) | 303–306 |
| [Coins, pickaxe, hatchet, hammer](../../.build/world-hands/20261227T200152535385Z/held-601-1-2-3.webp) | 601, 1, 2, 3 |
| [Assembly tool, shovel, torch, bucket](../../.build/world-hands/20261227T200152535385Z/held-4-5-6-401.webp) | 4, 5, 6, 401 |

The 27 distinct hands without props appear once per pose, in first-use order.
[218 through 215](../../.build/world-hands/20261227T200152535385Z/uncovered-1.webp),
[230 through 209](../../.build/world-hands/20261227T200152535385Z/uncovered-2.webp),
[212 through 226](../../.build/world-hands/20261227T200152535385Z/uncovered-3.webp),
[227 through 304](../../.build/world-hands/20261227T200152535385Z/uncovered-4.webp) and
[305, 306, 601](../../.build/world-hands/20261227T200152535385Z/uncovered-5.webp) use the same five viewpoints.
The log gives exact IDs under `HAND_ROW`.

Read left to right for carry, approach, use and return. Compare
[supplies](../../.build/world-hands/20261227T200152535385Z/supplies-use.webp) with the [uncovered hand](../../.build/world-hands/20261227T200152535385Z/supplies-hand.webp),
then [tools](../../.build/world-hands/20261227T200152535385Z/tools-use.webp) with the [uncovered fist](../../.build/world-hands/20261227T200152535385Z/tools-hand.webp).
The [supporting hand](../../.build/world-hands/20261227T200152535385Z/support.webp) shows two angles, each with
and without the item, for tin, berries, manual, letter, scoop and pour.
This pass changes only the carrying hand. See the separate
[left-hand review](#left-hand-support) for the stiff open supporting palm.

```powershell
py -3 -B tools/run_godot_check.py world_player_actions --isolated-render --timeout 235 --require "failures=0" -- --world-hands --lab-study-survivor --supply-grip --rest-grip --bread-grip --grip-review --grip-fit --yard-only --world-frames
```

Omit `--world-frames` for timing, omit `--grip-fit` for the control,
and substitute `--items-only` for `--yard-only` for world use.
The [first fit](../../reports/checks/20261227T194541121796Z/console.log)
missed tin and letter support. The [later trial](../../reports/checks/20261227T200029266714Z/console.log)
caught one ring finger triangle in the rods. Moving the bundle 0.35 mm
toward the wrist cleared it. The [final yard](../../reports/checks/20261227T200152535385Z/console.log)
passed 1,032 checks. The [replay](../../tests/study_supply_grip.gd)
checked 496 thumb triangles per item. All 44 cleared the tested thumb and
web crossings. On 34 open holds the nearest sampled pad was within 0.915 mm
and the tested nail side cleared 1.5 mm. All 33 revised open grips also
cleared the other four fingers against the attached item at rest. Section
change was under 0.00005 mm. The ten closed holds reused the axe fist.
These checks do not certify every internal palm contact or the finger
interiors of the unchanged bread and handle grips. Multi-part pickups
such as rods and wearable pairs still move as one stock mesh.

The two controls and two fitted [yard replays](../../tests/study_supply_grip.gd)
each cover eight equips, eight uses, 864 ticks and camera hash 1089153544.
The first two runs used 11 open shapes. The last two used 26 over
the full 37-item rack and resource check. Each rack retained 63,052
bytes and 17 net objects on equip, then 150,415 bytes and eight net
objects during use. These are allocation deltas, not transient totals.

| Run | Equip M cycles | Use M cycles | Thread CPU ms | Viewport CPU / GPU ms | Static peak MB | Private / GPU peak MB |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Control 1](../../reports/checks/20261227T193548303999Z/console.log) | 20.92 | 421.53 | 109.4 | 294 / 2849 | 219.21 | 1694 / 680 |
| [Control 2](../../reports/checks/20261227T193732166393Z/console.log) | 22.31 | 504.15 | 140.6 | 357 / 2988 | 219.21 | 1684 / 680 |
| [Fit 1](../../reports/checks/20261227T200252763245Z/console.log) | 33.20 | 521.87 | 234.4 | 329 / 3664 | 219.46 | 1685 / 662 |
| [Fit 2](../../reports/checks/20261227T200322403186Z/console.log) | 21.85 | 506.51 | 109.4 | 333 / 3639 | 219.46 | 1680 / 662 |

Yard submissions changed from 143,040 draws and 430,271,292 primitives
to 143,036 and 430,247,900. The geometry is posed once per cached shape.
GPU time rose on both replays. The inputs match but concurrent rendering
and small visibility differences limit attribution. The user requested
this checkpoint after the higher GPU times were reported. Keep it
disabled by default pending a quiet interleaved comparison and cache
measurement.

World manual and bread use took 195.57, 195.71 and 169.60 million cycles
in [control 1](../../reports/checks/20261227T194743488092Z/console.log),
[control 2](../../reports/checks/20261227T194827959173Z/console.log) and
[the candidate](../../reports/checks/20261227T200350978592Z/console.log).
Thread CPU was 93.75, 140.63 and 140.63 ms, viewport CPU 309, 283 and
275 ms and GPU 1353, 1352 and 1023 ms. All three drew 171,944 calls and
596,956,988 primitives. Net objects stayed at zero with 17,628, 12,164
and 11,996 retained bytes. Static peaks reached 690.82, 690.91 and
690.97 MB. The candidate passed 184 checks including one debit per use,
25 XP for reading, nutrition, water and pickup. The existing direct image
load warning for `general_world.png` still limits export conclusions.

#### World hand actions

**Local editor trial, 27 December 2026.** Original remains the normal
player. The installed H01 and the earlier human can carry a mesh but
lack these actions. The world used to reject both mouse buttons when
the lab was mounted. In the [first](../../reports/checks/20261227T124913053542Z/console.log)
and [second](../../reports/checks/20261227T125105233184Z/console.log) controls,
Original felled a tree in three strikes and the mounted lab received
zero contacts. The [first](../../reports/checks/20261227T130258209277Z/console.log)
and [second](../../reports/checks/20261227T130342901525Z/console.log) item controls
also left the lab unable to read or eat.

**Try it.** Use the [world switch and controls](../../docs/PLAYER_VIEWS.md#world-hand-actions)
with the existing local survivor bake. Face a nearby tree, select the
hatchet and left-click. Change slot during windup, then repeat without
interrupting. Check the bark at the strike, count wood and check wear.
Try **E** on a door and on a loose pickup. Compare the same inventory
after toggling Original. In [yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn),
use **Tab** to swap racks. Try first person, **V**, then a second use.
The yard samples are unlimited. A world spends its own inventory.

| Captured in an isolated Godot desktop | What to check |
|---|---|
| [Real tree, 3.50 s](../../.build/world-hands/20261227T134837068701Z/harvest.webp) | Three strokes, the falling trunk and wood counter. [Contact](../../.build/world-hands/20261227T125423245074Z/lab-hit.webp) is frame 34 at 60 ticks per second. |
| [Yard rack, 12.80 s](../../.build/world-hands/20261227T135316464234Z/supplies.webp) | Water, apple, bread, beans, berries, manual, letter, journal at normal speed. Both loops use 50 ms samples of the display in the deterministic replay. |
| [Bottle carry](../../.build/world-hands/20261227T133223464747Z/held-230.webp), [sip](../../.build/world-hands/20261227T133223464747Z/using-230.webp) and [external view](../../.build/world-hands/20261227T135316464234Z/side-230.webp) | Check grip, spout and head tilt. A single serving of sweetened water restores five percentage points on the existing food meter. No thirst or refilling. |
| [Pinch](../../.build/world-hands/20261227T133223464747Z/pinch-219.webp), [open manual](../../.build/world-hands/20261227T133223464747Z/lab-use-214.webp), [pickup](../../.build/world-hands/20261227T133223464747Z/pickup.webp) | The second hand takes a portion, supports the open pages or reaches with the other hand occupied. |
| [Scoop](../../.build/world-hands/20261227T132758401251Z/scoop-tilt.webp), [full](../../.build/world-hands/20261227T132758401251Z/bucket-full.webp), [pour](../../.build/world-hands/20261227T132758401251Z/pour-tilt.webp) | Check the bail, the left palm under the bucket and the level on recovery. |
| [Ladder](../../.build/world-hands/20261227T133002641689Z/climb-first-43.webp), [water](../../.build/world-hands/20261227T133002641689Z/swim-first-30.webp) | Check alternating palm contact, stopping on a rung and the forward stroke. The selected tool is hidden during traversal. |

**Ownership.** The [host](../../addons/player_runtime/tool_view.gd)
disconnects the presenter before returning control to R11. The
[study presenter](../../addons/addon_character_calibration/anatomy/world_actions.gd)
splits a long frame at contact and forwards an identity once. The existing
world attack still selects the live target and resolves damage, drops
and wear. [Item use](../../addons/player_runtime/world_item_use.gd) validates
the held stack again on completion. The native water owner transfers
liquid, including deferred transfers. The actor only displays the result.
A successful door or pickup operation starts a cosmetic reach. Opening
a full-screen menu retains the existing UI flow.

The [replay](../../tests/world_player_actions.gd) uses actual game objects,
a temporary world and isolated Godot input. Natural trunks use live
residency. The mineral, concrete, door, ladder and finite lake are placed
fixtures. It does not exercise a saved game, a network peer or an export.
Run from the Godot project folder, one case at a time, within the
[storage allowance](../../docs/DEVELOPMENT_RETENTION.md).

```powershell
py -3 -B tools/run_godot_check.py world_player_actions --isolated-render --timeout 300 --require "failures=0" -- --world-hands --lab-study-survivor
```

Append one of `--items-only`, `--bucket-only`, `--traversal-only`,
`--yard-only` or `--clearance-only` for the other checks. The yard
records 768 measured intervals in `pose.csv`. Add `--pose-control`
to a yard replay to disable reuse of settled leg poses. On the clearance
replay it disables foreground depth while preserving the motion.
Only add `--world-frames` for an admitted visual review. Use
`--tree-only --world-frames` or `--yard-only --world-frames` for the loops.
Plain `--blocked-lab` asserts the historical failure for the original
source at the start of the study.

**World observations.** The [full replay](../../reports/checks/20261227T141626806044Z/console.log)
recorded three contacts and eight wood (1, 1, 6), three wear points
and one removed trunk for each player. After a mined block lost 30
health the hammer restored 25. One iron strike yielded one ore. The
shovel changed the terrain revision once, with one wear. A paid block
used one wood. In chase view the hatchet hand travelled 39 cm and a
single hit took ten health from concrete. The [bucket](../../reports/checks/20261227T132758401251Z/console.log)
filled to one game unit and returned to zero with one slot revision
per transfer. The [supply handoff](../../reports/checks/20261227T135833873957Z/console.log)
spent nothing on an interrupted sip or a stale callback. Three complete
uses in different views restored fifteen percentage points and emptied
the stack. A [real ladder and lake](../../reports/checks/20261227T133002641689Z/console.log)
exercised both camera modes. The idle hands stayed on their rungs,
the swimmer moved 3.44 m and attacks stayed blocked in both states.

**First-person visibility.** The earlier [clipped blade](../../.build/world-hands/20261227T140250635456Z/wall-contact.webp)
was a rendering problem. The [discarded experiment](../../.build/world-hands/20261227T141734197416Z/wall-hit.webp)
redirected the hand near the wall. That changed the swing, so the trial
now leaves the authored motion alone. Approaching a surface does not
lower the study survivor's arms. The reference mannequin keeps its
original proximity demonstration. In third person, a tool can enter
the material being struck. The world still checks the actual target.

The [normal depth pass](../../addons/player_runtime/first_person_depth.gd)
operates on just the local arm roots and attached meshes. With detailed
shadows enabled, the existing hand camera instead follows the mounted
eye. Compare the same 45th frame at 36.5 cm from concrete with
[the pickup shader unprotected](../../.build/world-hands/20261227T143407649322Z/wall-contact.webp),
[the protected blade](../../.build/world-hands/20261227T143831683879Z/wall-contact.webp)
and [more room](../../.build/world-hands/20261227T143831683879Z/air-contact.webp).
The HUD remains above the tool in every view.

[Two](../../reports/checks/20261227T143047750517Z/console.log)
[controls](../../reports/checks/20261227T143148707618Z/console.log)
and the [rendered candidate](../../reports/checks/20261227T145146671128Z/console.log)
matched 2,395 frames across six distances for the six tool motions.
The camera-relative hatchet signatures were identical at both ranges.
Two live hits spent one wear each. At frame 45 the blade still extended
167 mm into the concrete. With the pose frozen, 112 pixels in the blade
region changed against a hidden-tool frame without protection, 1,430
with normal protection and 1,440 with detailed shadows. This checks
coverage against the same surface, without requiring identical lighting.

The [frozen frame with protection off](../../.build/world-hands/20261227T150522036218Z/depth-off.webp),
[with normal protection](../../.build/world-hands/20261227T150522036218Z/depth-on.webp)
and [with detailed shadows](../../.build/world-hands/20261227T150522036218Z/depth-detailed.webp)
uses one camera and a single held pose. The first shader check passed
motion and wear but still lost the blade. The pickup uses its own shader.
The current check also measures visible blade pixels and tests the
actual menu switches. A diagnostic initially expected a non-null
material on a hidden proxy (`143521757720`), corrected in `143617057279`.

**Protection cost.** Each `--yard-only` check measures two unchanged
controls and ten groups in protected, control, control, protected order.
The control runs the three earlier proximity rays, the candidate syncs
local foreground meshes. Each batch times 4,096 calls separately from
12 measured draws after six warm-up frames. Each file has 504 intervals.
In each column the first value is the control and the second is protected.

| Intervals | Median µs per call | Median thread cycles per call | Mean viewport CPU ms per frame | Mean GPU ms per frame |
| --- | --- | --- | --- | --- |
| [First](../../reports/checks/20261227T145521168089Z/foreground.csv) | 6.90 / 3.88 | 17,129 / 9,363 | 0.408 / 0.409 | 3.311 / 3.340 |
| [Second](../../reports/checks/20261227T145629465140Z/foreground.csv) | 4.16 / 2.68 | 10,164 / 6,662 | 0.327 / 0.320 | 4.487 / 4.406 |
| [Third](../../reports/checks/20261227T145845793159Z/foreground.csv) | 3.83 / 2.69 | 9,333 / 6,641 | 0.314 / 0.320 | 4.458 / 4.586 |

The foreground update used fewer thread cycles in all 30 groups.
Each draw had 165 calls and 494,206 primitives. One of 2,073,600 pixels
passed the difference threshold on the open station. No additional
nodes, resources, material variants or retained bytes appeared in
the warmed batches. Peak Godot memory was 223.1 MB. These counters
cannot count transient allocations. GPU times varied across repeats.
In the [streaming replay](../../reports/checks/20261227T144433961470Z/console.log)
the near strike took 48.7 M cycles versus 49.8 and 54.5 M in the
controls above. The far strike took 48.2 M versus 44.1 and 46.9 M.
No full-world cost conclusion or promotion follows from these checks.

**Idle shadow camera.** With protection on and detailed shadows off,
the study now leaves the disabled viewport's camera alone. The first
detailed frame copies the active eye and lens. The original character
retains its camera synchronization. In the log-only `--clearance-only`
replay, each of eight batches calls the game renderer's update 2,048
times on the frozen strike. Twelve subsequent draws measure the world
separately. Per-run medians follow.

| Receipt | µs per update | Thread cycles per update | Viewport CPU ms per frame | GPU ms per frame |
| --- | --- | --- | --- | --- |
| [Control 1](../../reports/checks/20261227T150220638454Z/console.log) | 9.07 | 22,583 | 1.490 | 5.468 |
| [Control 2](../../reports/checks/20261227T150307360698Z/console.log) | 9.07 | 22,438 | 1.419 | 5.230 |
| [Study 1](../../reports/checks/20261227T150402918990Z/console.log) | 4.32 | 10,445 | 1.406 | 5.143 |
| [Study 2](../../reports/checks/20261227T150439716682Z/console.log) | 3.62 | 8,771 | 1.307 | 5.021 |

All four runs drew 776 calls per frame and added no nodes or resources
during the update loops. World streaming varied from 2.71 to 2.77 M
primitives per frame. Process-wide changes during those loops ranged
from −65 to +521 kB. Godot peak memory ranged from 674 to 679 MB.
This establishes a local CPU saving. The world workload varied and
transient allocation counts remain unknown. The detailed shadow check
now captures its own hidden-tool reference immediately after the mode
switch to avoid comparing lighting across the timing batches.
The [final capture replay](../../reports/checks/20261227T150522036218Z/console.log)
passed 179 checks. Without timing delays it reproduced the same 112,
1,430 and 1,440 changed pixels in the blade region. The HUD clock and
session identifiers differ across launches.

The original view passed [protection](../../reports/checks/20261227T145350696005Z/console.log),
[world](../../reports/checks/20261227T145428273197Z/console.log)
and [lighting parity](../../reports/checks/20261227T145609261184Z/console.log).
The [first shop comparison](../../reports/checks/20261227T145412257141Z/console.log)
could not resolve furnishings. The fixture now registers the same
models as the game. Substitute `first_person_protection` or
`first_person_world` for the other checks.

```powershell
py -3 -B tools/run_godot_check.py first_person_parity --isolated-render --timeout 300 --require "failures=0" -- --world-hands --no-captures
```

**Measurement and follow-up.** The [first](../../reports/checks/20261227T134415551696Z/console.log)
and [second](../../reports/checks/20261227T134448649434Z/console.log)
unchanged timed yard controls used 357.81 and 362.51 million thread
cycles. The [first candidate](../../reports/checks/20261227T134540239680Z/console.log)
used 330.47 M. An [alternating control](../../reports/checks/20261227T134603939938Z/console.log)
and [repeat candidate](../../reports/checks/20261227T134627405561Z/console.log)
used 386.12 and 364.82 M. All 768 pose checksums matched, with 592
active intervals, 127,568 calls and 381,776,352 primitives per run.
The five runs added no nodes or resources after warm-up. Godot peak
memory was about 216 MB. The retained measurement data was about
238 kB. Viewport CPU totals ranged from 228 to 247 ms and GPU totals
from 3,167 to 3,364 ms. The longest interval was 28.24 ms on a candidate
and 33.67 ms on a control. Coarse thread CPU samples varied widely.
There is evidence for reusing settled legs. Full frame stability and a
cost win in a streaming world remain unproven. Blocked actions also did
less work. Compare completed actions and track allocations, streaming,
GPU work, visibility at oblique angles, moving targets, and camera and slot
changes on a matching route before promotion. Automatic checks do not
establish user approval of hand poses.

**Retained corrections.** The first replay advanced presentation twice
after an equipment change (`125318664102`). The fixed replay stops
automatic updates while sampling. A separate [viewport input check](../../reports/checks/20261227T134200737876Z/console.log)
lets Godot run both clocks. Item and traversal scripts initially failed
to load (`130841236512`, `132154455585`). Early captures revealed a lid
too near the lens, a low swim stroke and excessive wrist flexion.
A full-meter check also depended on startup time (`131408364900`).
The fixture now sets that precondition. Merchant checks first assumed
a pre-apple catalog and then needed an explicit index type. The initial
yard film exceeded its reservation and was rejected before writing.
The 640-by-360 replay retained all 256 frames. The first pail check
started on the supplies rack (`135710862954`). The corrected test
selects tools explicitly. Previous captures and failed logs stay
available under the corresponding 20261227 receipts.

New code is 0BSD. Original gesture data, bottle geometry, icon and
supply detail shapes are CC0-1.0, authored locally. Existing models,
materials, hand fit and survivor art keep their original provenance.

#### Third-person actions

**Study yard snapshot, pending visual and cost review.** On 27 December 2026,
left-click in the study yard only started a punch or tool action when
the first-person arms were raised. Both the input check and the tool's
update rejected the chase camera. The arm motion seen in third person
came from the gait. The HUD still named the first-person hand profile.

In [yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn)
use **P** for the study survivor and **V** for the chase camera. Give
the camera room to follow. Try the following while stationary, moving
and holding **Ctrl**. A click starts one action even with the hands down.
The original stance returns after recovery.

| Input | Check |
|---|---|
| **8** then left-click | The right hand closes, the chest turns into a straight punch and the free hand comes up. Hold **L** to point instead. |
| **2** then left-click | The hatchet travels outside the shoulder on the lift, comes forward and follows through. Try the other tools on **1** and **3–6**. The assembly tool uses a short tap. |
| **7** then two separate left-clicks | Scoop, settle, pour. The bucket hangs below the grip and pivots on the bail with the other palm under its base. |
| **Alt + 6** then right-click | An accepted placement points with the free hand while keeping the tool in the right hand. **Z** undoes the block. Left-click does not damage blocks. |
| During a stroke | Try switching slots, camera or character. Check for a stuck hand, floating tool or unintended follow-up action. Climbing and swimming interrupt use. |

[Camera and second angle at normal speed](../../.build/survivor-actions/20261227T122731232467Z/third-person-actions.mp4)
shows 587 samples at 30 Hz, with the chase frame cropped around the
character. The second camera follows the same actor in the same tick.
The torso can obscure the fist at full extension. See the [strike poses](../../.build/survivor-actions/20261227T122731232467Z/actions.webp),
[tool and scoop poses](../../.build/survivor-actions/20261227T122731232467Z/tools.webp)
and [pour, point and low poses](../../.build/survivor-actions/20261227T122731232467Z/low.webp).
Columns show rest, preparation, contact and follow-through. The
[initial comparison](../../.build/survivor-actions/20261227T121329065844Z/low.webp)
shows the previous sideways bucket and elevated hands. Local captures
stay with their [receipt](../../reports/checks/20261227T122731232467Z/run.json)
and conversion record per [retention](../../docs/DEVELOPMENT_RETENTION.md#third-person-action-study).

[Study input](../../addons/addon_character_calibration/anatomy/yard_study.gd)
selects the [shared action clock](../../addons/addon_character_calibration/anatomy/tool_motion.gd).
The [full-body pose](../../addons/addon_character_calibration/anatomy/third_person.gd)
works on the interpolated torso and arms. The existing fitted hand,
item meshes, timing, gait, camera, toolbelt and block edits stay independent.
The empty-hand gesture blends use the actual study hands. The bucket
solves the supporting palm along its base, keeping the left elbow on
the same side through the pour. Original new code is 0BSD and new
authored pose data is CC0-1.0. No new art or external clips. These are
yard animations only. Damage, water transfer and multiplayer events
remain outside this study.

Run [the isolated replay](../../tests/third_person_actions.gd) from TerraForest.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 280 --require "CALIBRATION failures=0" -- --yard-review --survivor --study-survivor --third-actions --no-captures
```

Append `--first-actions` to check the original first-person actions. For
capture, replace `--no-captures` with `--proof` for the sheets or omit it
for the movie if storage admission permits. The two unchanged controls
used `--no-captures --expect-blocked` before the animation edits. That
assertion is expected to fail with the fix installed.

Both unchanged runs returned zero active ticks. Both revised runs
registered all 12 action markers over 873 active ticks. All four had the
same 1,173 samples of player, pelvis and camera positions (trace hash
`3947220852`), 237,597 draws and 700,045,660 primitives. The launch
receipts record the dirty shared checkout, native hashes, engine version
and isolated desktop. The replay used the 1.65 m eye, 77° vertical FOV,
a 960 × 540 viewport and 60 Hz simulation. Timing covers input, physics
and presentation. It excludes readback, capture and assertion code.

| Run | Thread cycles, M | Thread CPU, ms | Elapsed per tick, µs | Viewport CPU / GPU, ms total | Max draw gap, ms |
|---|---:|---:|---:|---:|---:|
| [Blocked A](../../reports/checks/20261227T120556843291Z/console.log) | 766.17 | 218.75 | 258.10 | 437.6 / 5207.2 | 31.81 |
| [Blocked B](../../reports/checks/20261227T120658508948Z/console.log) | 779.30 | 296.88 | 262.44 | 469.0 / 3878.6 | 33.03 |
| [Actions A](../../reports/checks/20261227T123302403371Z/console.log) | 870.94 | 250.00 | 292.00 | 490.0 / 5094.0 | 20.45 |
| [Actions B](../../reports/checks/20261227T123356875871Z/console.log) | 875.72 | 484.38 | 294.27 | 497.1 / 3507.0 | 21.37 |

Each replay retained 112 additional objects including rack and trace
setup. Static memory growth was 6,901,999 bytes before and 7,015,126
after. Engine peak rose from 220,183,037 to 220,582,685 bytes. These
measurements show retained objects and bytes. They do not count every allocation. Each log
retains 1,161 within-action frame intervals. CPU cycles and elapsed time
increased with the new motions. Viewport timings varied. **Keep these
actions in the study yard.** Before promotion, isolate the remaining
pose and skin updates, repeat paired checks including allocation events
and matched GPU clocks, then verify the actual host and user feedback.

Additional checks cover input interruption, returning to 05B, selecting
H01, cycling tools, pausing, a real bench edit, undo and rejection.
The 396 intermediate draws at −66°, 0° and 26° produced contact wrist
heights of 1.119, 1.351 and 1.560 m. During the walk into crouch, the
supporting wrist reached 19.74° with less than 0.002 mm of palm error
over 325 fully supported samples. The sleeve endpoint stayed within
0.001 mm of the elbow through the timed sequence.

Earlier evidence includes the [initial script error](../../reports/checks/20261227T121201352464Z/console.log),
[steep gripping wrist](../../reports/checks/20261227T121245378969Z/console.log),
[42° support bend](../../reports/checks/20261227T122110569103Z/console.log),
[wrong elbow branch during the pour](../../reports/checks/20261227T122347450648Z/console.log)
and a [stale variable after renaming](../../reports/checks/20261227T123230443941Z/console.log).
The last two successful runs include continuity checks and confirm
the corrected script loads. The [first-person suite](../../reports/checks/20261227T121841109640Z/console.log)
also exercises the original item and hand controls. The [final first-person
replay](../../reports/checks/20261227T123441912813Z/console.log) passed after the HUD and interpolation edits.
The [final views](../../.build/survivor-actions/20261227T123738393335Z/review.json)
repeat all 12 markers with the same travel hash as the recording. The
tool sheet matched exactly. Across the four sheets, 241 of 5,464,368
pixels changed by more than four levels in any 8-bit RGB channel.
The largest channel difference was 16.

#### Shared tool poses

**Lab checkpoint, awaiting visual and performance review.** The previous
study had a fitted hand for the hatchet, a generic fist for the other
six pickups and no tool action on left-click. Select the study human,
first person and raised hands in [yard.study.tscn](../../addons/addon_character_calibration/yard.study.tscn).
Use the [belt and controls](../../addons/addon_character_calibration/README.md)
to compare the slots. Stand, walk, sprint, stop, jump, crouch and look down.
Try a second click during recovery, change tools, then climb or swim.
The grip must not slip or leave an extra tool or hand behind.

The [attachment table](../../addons/addon_character_calibration/anatomy/hatchet.gd)
places each existing pickup in the same baked 05B grip. The hammer and
shovel lean to keep the near edge in view. The bucket hangs from its
horizontal bail. The [swing](../../addons/addon_character_calibration/anatomy/tool_motion.gd)
poses the wrist and arm during presentation. The held mesh stays fixed to
the hand. The 05B hand supplies the point and the left support pose.
The [bucket motion](../../addons/addon_character_calibration/anatomy/bucket_pose.gd)
uses the original split meshes, pivots at the ears and restores the pickup.

The [former player](../../addons/characters/runtime/human_view.gd) and
[assembly tool](../../addons/player_runtime/tool_view.gd) provide the timing
references in the check suite. The yard loads no old player for animation.
The original hatchet draw, idle, walk, run, jump and holster names correspond
to the shared draw, breathing, stride, sprint, takeoff, landing and lowering
states. The locomotion follows the lab motor. Crouch keeps the first-person
frame stable. A new equip raises the selected model. Slot changes cancel
the old motion immediately. Existing empty-hand rest and punch remain.

| Belt or input | Game reference | Contact and end in seconds |
|---|---|---|
| 1 | `FP_Pickaxe_Fresh_Swing` | 0.833 / 1.700 |
| 2 | `FP_Axe_Swing` | 0.567 / 1.100 |
| 3 | `FP_Hammer_Swing` | 0.467 / 1.000 |
| 4 | `tool_swing` | 0.100 / 0.280 |
| 5 | `FP_Shovel_Swing` | 0.567 / 1.400 |
| 6 | `FP_Torch_Swing` | 0.433 / 1.100 |
| 7 | `FP_Bucket_Scoop`, `FP_Bucket_Pour` | 2.400 and 2.800 total |
| L or accepted bench placement | `FP_Place_Relaxed` | 0.433 / 0.900 |

Hold **L** on an empty slot to pause at extension. Release to relax.
**Right-click** still edits the bench immediately. The gesture follows a
successful edit and never changes the inventory. Undo and rejected edits
should not point. **Left-click** rehearses one strike, or alternates scoop
and pour on slot 7. These gestures do not apply damage or transfer water.
The action bindings belong to the study scene. World input stays with its host.

Reproduce the isolated review from the project directory with the local
study bake, native inventory, HUD and pickup models installed.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 210 --require "CALIBRATION failures=0" -- --yard-review --survivor --study-survivor --hands-05b --tool-study
```

Add `--proof` for stills only. Add `--no-captures` instead for the timed
checks and regressions. Use `--carry-only --no-captures` as the control
with the same scripted inputs. Observe the [storage limits](../../docs/DEVELOPMENT_RETENTION.md)
before repeating. Each run uses a private desktop and an isolated yard.

Local evidence is under `.build/survivor-anatomy/<receipt>/` and
`reports/checks/<receipt>/`. The fitted hand SHA-256 begins with
`033e5cedd65a`. The [test](../../tests/study_tool_actions.gd) records
the hand, motion scripts, pickup sources and outputs in `review.json`.
Keep prior receipts for comparison.

- `20261227T095648493336Z` includes the source clip inventory and pickup
  sections. `20261227T100149389961Z` shows the old carry.
  `20261227T101041289933Z` shows why a straight swap failed on the bucket.
- The early geometry probe needed support for unindexed surfaces. The first
  capture expected metadata missing on the bucket (`20261227T095947749479Z`).
  An intermediate test failed to parse (`20261227T102324610201Z`).
  The first contact check missed the edge (`20261227T102411656527Z`).
  A station reset then replayed equip over the arm raise
  (`20261227T102613371891Z`). Both the edge path and reset were corrected.
- `20261227T104242514748Z` contains normal-speed Godot renders at 77°,
  1.65 m and 30 frames/s. `hatchet.webp` shows the trail and two chops,
  `tools.webp` shows the rack swings and point, `placement-motion.webp`
  shows a real bench edit and `bucket-motion.webp` shows the dry cycle.
  The combined `lab-tool-poses.mp4` has the same 674 frames. `mp4.json`
  records the FFmpeg command, source hashes and playback check.
  See `rack.webp`, `strikes.webp`, `chop.webp`, `placement.webp`,
  `trail.webp` and `bucket.webp` for keyframes.
- `20261227T104135426193Z` passed the release, interruption, view,
  model, traversal and timing checks. At 960 × 540 the hatchet edge came
  within 0.58 px of centre at rest and walking. The maximum measured
  camera-relative displacement was 0.00065 mm over 544 pitch samples.
  The bucket check found 163 fully supported samples. Both the hinge and
  the sampled support point stayed within 0.001 mm of their targets.
  These checks cover geometric alignment only.
- `20261227T105354736351Z` repeated the checks after adding a rejected
  bench edit and six more point-and-release cycles. An invalid target kept
  the tool visible and the history unchanged. All six cycles reused the
  original mesh. At rest the deltas were zero bytes, resources, objects and
  nodes relative to the warmed pose. The 436-sample wrist trial stayed
  below 10.64° of bend.
- `20261227T105545214590Z` repeated the still review with the final test
  harness. All six sheets and runtime source hashes matched the movie
  receipt. The silent H.264 playback copy decodes at 30 fps for 22.47 s.

**Cost comparison, still open.** Use the same command with `--no-captures`
for the active rack and a second pass that cancels at the trigger so the
same hand stays in carry. The `--carry-only` switch restores the earlier
generic grips and suppresses gestures for the control. Each pass has eight
120-tick rows, with step and presentation timed together. Rendering includes
visible and shadow work. Times below are totals over 960 ticks in the
960 × 540 study viewport. CPU cycles use the main thread. The two viewport
columns measure rendering separately. Compare the same row across runs.

| Receipt in reports/checks | Rack | M cycles | Step ms | View CPU ms | GPU ms | Draws | M primitives |
|---|---|---:|---:|---:|---:|---:|---:|
| 20261227T105158067792Z | Previous carry | 532 | 212 | 378 | 3516 | 196320 | 721.82 |
| 20261227T105242035391Z | Previous carry | 502 | 197 | 379 | 3388 | 196320 | 721.82 |
| 20261227T104846776994Z | Fitted carry | 640 | 255 | 374 | 3485 | 199920 | 721.82 |
| 20261227T105027342760Z | Fitted carry | 653 | 262 | 368 | 3940 | 199920 | 721.82 |
| 20261227T104846776994Z | Fitted with actions | 692 | 277 | 388 | 3195 | 199920 | 723.28 |
| 20261227T105027342760Z | Fitted with actions | 669 | 264 | 369 | 4125 | 199920 | 723.28 |

Two unchanged runs before authoring (`20261227T100051033808Z` and
`20261227T100120988500Z`) reproduced the missing swing. The earlier
harness had a different final row, so the table uses the repeated controls
from the final workload. A separate pair before folding the gesture into
the normal wrist solve (`20261227T102717012481Z`, `20261227T102813289422Z`)
used 726 and 758 M cycles for the rack. The first single-solve pair
(`20261227T103005012028Z`, `20261227T103108502560Z`) used 663 and
704 M cycles with the same draw and primitive counts.

The six formerly generic slots add five calls each frame with the fitted
carry. Active strikes add no calls to that carry. The rack retained zero
additional objects in all six rows of the table. Static memory peaked at
219,527,481 bytes for the control and 219,527,365 for fitted carry and
actions. The summed retained deltas were 5.81, 4.41 and 106.75 KiB
respectively, including first display of the point. These are net deltas.
Transient allocations and separate GPU memory still need profiling.

The same logs include the 312-tick forest trial, 84-tick edit and 342-tick
bucket cycle. Both trials travelled 3.686 m and spent 43 ticks airborne.
The trail drew 16,789 calls with the two swings and 16,553 in the control.
The placed block retained four objects until undo with or without the
gesture. The dry cycle drew 74,214 calls in both fitted passes and used
254–270 M cycles active versus 225–245 M at rest. The generic bucket
control drew 72,504 calls. GPU results varied with load.

This checkpoint preserves the study at the player's request. The performance
review remains open and the normal player settings stay unchanged.
Profile the additional hand surfaces and idle arm updates at matched clocks,
then repeat the paired trace with host events and HUD before promotion.
Visually review the pickaxe at the right edge, the bucket behind the belt
and switching under motion. The wider item-use, wake-up and weapon clips
are outside this seven-item rack. Check those against the corresponding
game actions when they have lab fixtures.

#### Right straight

**01, local study awaiting review.** In the human study yard, select the
first-person human with raised empty hands. The revised 05B thumb is
already selected. At station **4**, left-click once per punch. The shoulder
leads the wrist, which reaches peak speed one tick before extension
at 0.183 s. The left hand tucks in 29 mm. The right hand returns on a
lower arc and opens on the way back to rest by 0.48 s. Further presses
during that motion are ignored. Right-click places blocks. Left-click
punches even when aiming at a placed block. **Delete** removes it.
Equipped items take priority. There are no hits or damage in this trial.

[Revised normal-speed playback](../../.build/survivor-anatomy/20261222T194429634950Z/straight.webp)
shows one second standing and one second walking at 75° vertical FOV.
Compare [wind-up](../../.build/survivor-anatomy/20261222T194429634950Z/load.webp),
[drive](../../.build/survivor-anatomy/20261222T194429634950Z/drive.webp),
[extension](../../.build/survivor-anatomy/20261222T194429634950Z/strike.webp) and
[recovery](../../.build/survivor-anatomy/20261222T194429634950Z/recover.webp).
The [motion check](../../reports/checks/20261222T194429634950Z/console.log) predates the button swap.
The [corrected controls check](../../reports/checks/20261222T195357560425Z/console.log)
verified that right-click places a block, left-click punches while
aiming at it, and Delete removes it. Releasing either button and
clicking to resume leave the bench and hand idle. The ordinary yard
keeps its existing bindings.

The [first baseline](../../reports/checks/20261222T195224288964Z/console.log) completed
the checks but failed the runner's certificate store check in the sandbox.
The [repeat](../../reports/checks/20261222T195332253708Z/console.log) and corrected run
passed on private desktops. Dispatching 8,192 alternating presses during
recovery took 6.99 and 6.72 ms before and 4.16 ms after (17.30, 16.05
and 10.38 million thread cycles). Each recorded 160 retained bytes
and zero net objects. Godot static peaks were 187.44 and 187.48 MB.
Standing and walking draw counts stayed at 3,244 and 3,181 per 60 frames.
Viewport GPU totals varied from 76 to 173 ms standing and 77 to 233 ms
walking. This input check does not establish a rendering improvement.

Both arms kept their lengths and returned to their original poses
in 36 headless combinations of pose, pitch and frame rate.

Two 600-frame headless runs per version with ten warm punches each
gave 17.90–19.32 ms standing and 26.36–27.72 ms walking before,
16.69–17.55 and 25.68–27.67 ms after. Thread cycles in millions were
44.69–46.32 and 65.78–66.18 before, 42.87–44.12 and 65.24–70.32 after.
The standing peak wrist speed rose from 2.32 to 3.43 m/s. Neither
pass retained new objects or increased live bytes. Godot static
peaks were 110.08 and 110.09 MB, respectively.

The [revised proof](../../reports/checks/20261222T194303175658Z/console.log) recorded 3244/3181 draws,
11778784/11530976 primitives and 6.29/5.34 ms presentation CPU for
60 standing/walking frames. First fit took 2.40 ms. One mesh and
325 KB including still buffers remained after the first pass, with
zero net objects or bytes added during the second. Static peak was
187.27 MB. Viewport CPU was 15.93/13.10 ms and GPU was 61.26/102.78 ms.
Movie encoding runs saw highly variable GPU times. Keep this study
uncommitted and recheck GPU cost under controlled load.

**First pass.** [Original normal-speed playback](../../.build/survivor-anatomy/20261222T193327193293Z/straight.webp)
shows one second standing and one second walking, at 75° vertical FOV.
Inspect the [start](../../.build/survivor-anatomy/20261222T193327193293Z/rest.webp),
[closed hand](../../.build/survivor-anatomy/20261222T193327193293Z/load.webp),
[drive](../../.build/survivor-anatomy/20261222T193327193293Z/drive.webp),
[extension](../../.build/survivor-anatomy/20261222T193327193293Z/strike.webp) and
[return](../../.build/survivor-anatomy/20261222T193327193293Z/retract.webp).
The [motion code](../../addons/addon_character_calibration/anatomy/right_straight.gd)
uses a cached hand blend shape and the existing upper arm and forearm
lengths. It poses the character after camera interpolation. The earlier
[bent wrist](../../.build/survivor-anatomy/20261222T192449558992Z/strike.webp),
[gap in the fist](../../.build/survivor-anatomy/20261222T192545760914Z/strike.webp),
[longer reach](../../.build/survivor-anatomy/20261222T192706212460Z/strike.webp) and
[high elbow](../../.build/survivor-anatomy/20261222T193026471039Z/strike.webp) remain for comparison.

Run from TerraForest with the study bake present. Add `--proof` for stills
without movie encoding or `--no-captures` to test the controls and motion
without saving any images.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 90 --require "CALIBRATION failures=0" -- --yard-review --survivor --study-survivor --hands-05b --punch-study
```

[Initial harness parse error](../../reports/checks/20261222T192213759079Z/console.log) fixed with an explicit
boolean. [Baseline A](../../reports/checks/20261222T192258213795Z/console.log) and [B](../../reports/checks/20261222T192312307921Z/console.log) ran
the unchanged hands for the same 60 standing and 60 walking ticks.
[Proof A](../../reports/checks/20261222T193156754024Z/console.log) and [B](../../reports/checks/20261222T193301904664Z/console.log) add one punch
per pass. Each cell below gives totals per 60 frames. CPU covers
presentation and hand motion, including the first fit. Viewport timings
cover the entire scene. Compare proof runs separately from the
[encoded movie](../../reports/checks/20261222T193327193293Z/console.log).

| Work | Baseline standing | Punch standing | Baseline walking | Punch walking |
| --- | ---: | ---: | ---: | ---: |
| CPU ms | 0.58–0.63 | 7.07–7.37 | 3.60–3.71 | 5.32–5.56 |
| Million thread cycles | 2.19–2.36 | 15.64–16.09 | 9.67–9.76 | 13.75–14.70 |
| Viewport CPU ms | 13.18–14.97 | 12.18–12.60 | 11.20–12.46 | 12.99–13.21 |
| Viewport GPU ms | 46.00–48.35 | 79.20–84.35 | 47.97–51.82 | 96.40–107.65 |
| Draw calls | 3180 | 3248 | 3121 | 3189 |
| Primitives | 11604960 | 11789648 | 11368016 | 11552704 |

Idle presentation took 0.48–0.56 ms before and 0.55–0.56 ms after.
First activation took 2.62–3.12 ms and cached one mesh. Standing
retained about 328 KB including still buffers, up from 202–207 KB.
Walking retained zero additional bytes and objects in both proofs.
Godot static memory peaked at 186.98 MB versus 186.37 MB. These are
net allocations and process peaks. Transient allocation counts remain
unknown. Keep the trial uncommitted pending visual review and a repeat
profile of fitting, blend shapes and scene submission.

Checks covered click, release, pause, item and bench priorities, camera,
arm lengths, wrist angle and return to rest. A separate headless check
covered 36 cycles across four poses, three pitch angles and 30/60/144 Hz.
The ordinary survivor passed `--abilities`. The combined
`--study-survivor --survivor --abilities` test originally failed six ladder
and pool assertions at the slower 1.4 m/s gait. The base yard with
study gait and study human enabled reproduced the same six failures
without the punch script. Both passed a separate diagnostic with
160/300/240/215 ticks for ladder approach, deck, pool entry and exit.
The regression now uses those walking deadlines only for the slower
study human. The installed human and H01 keep the original deadlines.
Both human runs passed, including stowing and recovering the item.
No traversal settings, jump, hang, dive or surfacing checks changed.

#### Thumb texture

**Earlier thumb study.** The thumb now ships in the same fit as the
index. The separate anatomy studio keeps its **U** gaze control.

**Thumb base, local review.** The player rejected the [whole-hand trial](../../.build/survivor-anatomy/20261222T181624528355Z/palm_after.webp)
and restored `d2e4ef78`. The [four-point adjustment](../../.build/survivor-anatomy/20261222T182210001648Z/thumb_after.webp)
left a vertical streak. The palm side sampled the same painted fold in
reverse. The [revised mapping](../../.build/survivor-anatomy/20261222T183321435099Z/thumb_after.webp)
continues across both sides of the root. Seven boundary vertices have
separate UVs to confine the change to 18 triangles. Compare the same
75° view [standing](../../.build/survivor-anatomy/20261222T183321435099Z/standing.webp)
and [in stride](../../.build/survivor-anatomy/20261222T183321435099Z/frame_037.webp).
The wrist's separate texture stretching remains outside this correction.

The render test scans for a persistent light and dark pair across the web.
It compares mean luminance in two 5 × 31 pixel windows seven pixels apart
at native scale. In the 4× captures the largest jump fell from 8.81 to
2.25 levels out of 255. The earlier location fell from 8.81 to 0.85.
The test requires a peak below 4.5 on both capture scales and checks
continuous mapping and consistent winding across all 18 triangles.

The same isolated `--thumb-study` check measured first-fit times of
0.769 and 0.801 ms on baselines [A](../../reports/checks/20261222T182004336592Z/console.log)
and [B](../../reports/checks/20261222T182023519896Z/console.log), then 0.757 and
0.799 ms on the [first](../../reports/checks/20261222T182053302255Z/console.log)
and [second](../../reports/checks/20261222T182210001648Z/console.log) four-point checks.
Fitting the continuous mapping took 0.858 and 0.864 ms once in the
[3×](../../reports/checks/20261222T183259090444Z/console.log) and
[4×](../../reports/checks/20261222T183321435099Z/console.log) checks.

| 1,440 solves and 30 frames per pass | Million CPU cycles | Render CPU ms | GPU ms | Peak bytes before capture |
|---|---:|---:|---:|---:|
| Restored | 29.47–31.75 | 5.69–6.08 | 25.95–32.49 | 184,667,381 |
| Four points | 28.92–30.20 | 5.46–5.73 | 31.74–34.40 | 184,688,265–184,808,629 |
| Continuous | 28.97–31.94 | 5.95–6.23 | 46.29–69.57 | 185,141,755–185,141,851 |

All kept 1,590 draws, 5,802,480 primitives, 160 retained bytes and zero
net objects per pass. GPU time also rose on the unchanged comparison
hand to 62.33 and 89.59 ms during the last run. Performance equivalence
is unresolved. Keep the study local and uncommitted pending visual review,
stable timing and allocation measurements.

**Earlier thumb study**

The original thumb projection carried several parallel wrinkles from
the back of the joint across the side and pad. The [fitter](../../addons/addon_character_calibration/anatomy/index_fit.gd)
keeps the thumbnail, unwraps the sides over a clearer part of the same
skin and matches the baked lighting across the cuticle. Some grain
still stretches near the palm at high magnification. Check the joint
and nail in motion before accepting the change.

| Godot captures at 75° vertical FOV | Inspection |
|---|---|
| [Previous](../../.build/survivor-anatomy/20261222T175724334796Z/thumb_before.webp) and [revised](../../.build/survivor-anatomy/20261222T175724334796Z/thumb_after.webp) | Same pose, camera and crop. Compare the diagonal lines behind the nail. |
| [Standing](../../.build/survivor-anatomy/20261222T175724334796Z/standing.webp), [stride A](../../.build/survivor-anatomy/20261222T175724334796Z/frame_037.webp) and [stride B](../../.build/survivor-anatomy/20261222T175724334796Z/frame_052.webp) | Full first-person samples along the 5.609 m trail. |

Append `--thumb-study` to the isolated 05B command below. Add `--proof`
for a smaller pair. The [private desktop check](../../reports/checks/20261222T175724334796Z/console.log)
at `42071601` with local edits passed, including repeated selection,
grip, third person, wrist and all 180 motion samples. Only the thumb's
UV coordinates and RGB tint changed across 1,091 triangle corners.
Positions, normals, tangents and flex weights matched exactly. The
count of sampled corners inside the atlas crease band fell from 408 to
zero. See the [manifest](../../.build/survivor-anatomy/20261222T175724334796Z/review.json)
and [provenance](../../addons/addon_character_calibration/PROVENANCE.md).

| 1,440 solves and 30 frames per pass | Million CPU cycles | Solve µs | Render CPU ms | GPU ms |
|---|---:|---:|---:|---:|
| Baseline A | 36.04 | 14,441 | 7.47 | 21.48 |
| Baseline B | 29.19 | 11,739 | 7.13 | 27.70 |
| Revised | 31.72 | 13,018 | 6.62 | 29.78 |
| Previous | 35.00 | 14,299 | 5.94 | 31.17 |
| Revised | 29.85 | 12,027 | 5.26 | 32.62 |
| Previous | 30.04 | 12,032 | 6.40 | 34.56 |

The index fit took 12.071 ms and retained 286,116 static bytes including
source arrays held until first thumb selection. Building the second
mesh took 1.169 ms and 2.92 million cycles, releasing a net 281,088
bytes and adding zero net objects. Subsequent switches reuse both meshes.
The seams add 37 vertex entries (3,043 to 3,080) with the same 5,848
triangles. Each pass retained 160 bytes and zero net objects, with
1,590 draws and 5,802,480 primitives. Static peak was 184,667,285 bytes
before capture and 248,263,415 after. GPU timings drifted across both
modes. Keep this uncommitted in the yard pending repeatable GPU timing,
transient allocation and GPU memory measurements, and a production bake
that avoids holding the intermediate arrays.

The first attempt [missed tangent entries](../../reports/checks/20261222T175040131428Z/console.log).
Reading the rendered mesh back [changed shading attributes](../../reports/checks/20261222T175124374979Z/console.log).
Both variants now use the same source arrays. The [first unwrap](../../.build/survivor-anatomy/20261222T175227404914Z/thumb_after.webp)
left a hard colour break. The [tone match](../../.build/survivor-anatomy/20261222T175445202289Z/thumb_after.webp)
softened it. [Moving the first ring](../../.build/survivor-anatomy/20261222T175606590172Z/thumb_after.webp)
left a bright patch at the palm. The final fit keeps that ring fixed.

#### Rebuilt index finger

The current pair includes the rebuilt index. Selecting the survivor
builds one fit and keeps no earlier index for comparison.

The [previous texture trial](../../.build/survivor-anatomy/20261222T171630578626Z/index_63_skin.webp)
wrapped creases around the finger. The player reverted it. The
[new mesh](../../addons/addon_character_calibration/anatomy/index_fit.gd)
starts at the web, narrows between joints and has a curved nail plate
and fingertip pad. The sides and pad sample smoother areas of the
[same skin artwork](../../addons/addon_character_calibration/PROVENANCE.md).
The change in skin grain at the root is still visible at high magnification.

| Godot views | Inspection |
|---|---|
| [Grey](../../.build/survivor-anatomy/20261222T173635775539Z/index_grey.webp) and [textured](../../.build/survivor-anatomy/20261222T173635775539Z/index_skin.webp) | Matched profile, nail, palm and three-quarter views. |
| [63° first person](../../.build/survivor-anatomy/20261222T173635775539Z/first_person_63.webp) with [restored](../../.build/survivor-anatomy/20261222T173635775539Z/restored.webp) and [revised](../../.build/survivor-anatomy/20261222T173635775539Z/revised.webp) details | The restored detail is byte-identical to the [earlier reference](../../.build/survivor-anatomy/20261222T161137693819Z/index_63_skin.webp). |
| [75° standing](../../.build/survivor-anatomy/20261222T173635775539Z/standing.webp), [stride A](../../.build/survivor-anatomy/20261222T173635775539Z/frame_037.webp) and [stride B](../../.build/survivor-anatomy/20261222T173635775539Z/frame_052.webp) | 180 samples along 5.609 m of trail at the same 1.4 m/s setting. |

Append `--index-study` to the isolated 05B command below. Add `--proof`
for smaller previews. The [full run](../../reports/checks/20261222T173635775539Z/console.log)
at `7b18285c` with local edits passed on a private desktop. The wrist
and tip stayed fixed. The largest centre shift across 14 cross sections
was 0.58 mm. Other vertices stayed unchanged. Checks found no open edges,
split normals or weights, inverted faces or zero-area triangles. See the
[capture hashes](../../.build/survivor-anatomy/20261222T173635775539Z/review.json).

| 1,440 solves and 30 frames per pass | Million CPU cycles | Solve µs | Render CPU ms | GPU ms |
|---|---:|---:|---:|---:|
| Baseline A | 30.03 | 12,100 | 7.13 | 21.17 |
| Baseline B | 28.01 | 12,051 | 6.53 | 21.18 |
| Rebuilt | 28.61 | 11,953 | 6.37 | 45.72 |
| Restored | 29.22 | 11,778 | 6.20 | 52.91 |
| Rebuilt | 29.09 | 12,259 | 6.53 | 57.95 |
| Restored | 28.84 | 11,631 | 8.19 | 63.25 |

First selection added 17.691 ms elapsed, 15.625 ms CPU, 21.62 million
cycles, 2,648 retained static bytes and one net object. The right hand
grew from 2,126 to 3,043 vertices and 4,248 to 5,848 triangles. Draws
stayed at 1,590 per pass, primitives rose from 5,706,480 to 5,802,480.
Each solve pass retained 160 bytes and zero net objects. Static peak was
183,609,229 bytes before capture and 209,549,179 after. Transient
allocations and GPU memory are unmeasured. GPU time drifted in both
modes. Keep this trial uncommitted and out of normal play pending visual
review, a cheaper first selection and a stable comparison of render cost.

Early runs exposed [manifest](../../reports/checks/20261222T172856813318Z/console.log)
and [curve](../../reports/checks/20261222T172919542066Z/console.log) parse errors,
then a [moving wrist](../../reports/checks/20261222T172941210310Z/console.log)
compared against rest. Disregard the zero centre shift from the
[square nail preview](../../.build/survivor-anatomy/20261222T173010908935Z/index_skin.webp).
Different ring spacing [skipped samples](../../reports/checks/20261222T173330838202Z/console.log).
The final check interpolates all landmarks. Compare the
[curved nail](../../.build/survivor-anatomy/20261222T173358929086Z/index_skin.webp)
and [smoother side texture](../../.build/survivor-anatomy/20261222T173533453331Z/index_skin.webp).

#### Restored middle finger and thumb revision

The requested lift is on the middle finger. All 241 index vertices
match the original 05B pose with 0 mm maximum displacement. The middle
tip moves from (726.25, 567.70) to (720.56, 556.66) pixels in the standing
view. Check the narrow gap between the pad and thumb at both stride extremes.
The original wrist frames, camera, stride and skin artwork are unchanged.

| Restored 05B | Inspection |
|---|---|
| [Standing](../../.build/survivor-anatomy/20261222T154458599295Z/standing.webp) and [detail](../../.build/survivor-anatomy/20261222T154458599295Z/detail.webp) | Same lens, with a higher-resolution crop for the thumbnail and middle finger. |
| [Normal speed](../../.build/survivor-anatomy/20261222T154458599295Z/walk.webp) | Six seconds at 75° vertical FOV. The walk lasts four seconds. The loop resets to the start of the trail. |
| [Stride A](../../.build/survivor-anatomy/20261222T154458599295Z/frame_037.webp), [stride B](../../.build/survivor-anatomy/20261222T154458599295Z/frame_052.webp), [stop](../../.build/survivor-anatomy/20261222T154458599295Z/frame_179.webp) | Compare with the original below. |

The [index lift](../../.build/survivor-anatomy/20261222T153854449651Z/standing.webp)
targeted the wrong finger. The [first middle fit](../../.build/survivor-anatomy/20261222T154147751288Z/detail.webp)
showed stretched skin on the pad and the [next pass](../../.build/survivor-anatomy/20261222T154352304733Z/detail.webp)
put a fold too close to the tip. The current fit uses the existing skin
atlas across the pad and follows the thumbnail over the back of the thumb.
It reads the free sections emitted by [build.py](../../authoring/lab_survivor/build.py)
once per study session and checks the two tip positions before using this layout.

[Isolated replay](../../reports/checks/20261222T154458599295Z/console.log) and
[manifest](../../.build/survivor-anatomy/20261222T154458599295Z/review.json) on
`38897c3e` with local changes. The motor still covers 5.609 m at the same
1.4 m/s pace. All 180 samples ran. The movie stores 128 frames over 6,000 ms
with two static holds and every moving sample at 30 fps. The larger
detail render runs after the timing passes.

First fit used 2.777 ms, 5.45 million cycles, 5,992 retained bytes and
three net objects. Compare the [previous proof](../../reports/checks/20261222T152735854254Z/console.log)
and [original loop](../../reports/checks/20261222T152834289299Z/console.log)
at 2.875 and 2.415 ms, 4.85 and 4.42 million cycles, same retained counts.
The revised enabled passes took 30.05 and 30.39 million cycles for 1,440
solves, 12,041 and 12,559 µs elapsed, 160 retained bytes and zero net objects
each. The 30-frame passes still used 1,590 draws and 5,706,480 primitives.
CPU render totals were 6.39 and 7.20 ms, GPU 45.74 and 54.58 ms. Static peak
before encoding was 179,616,130 bytes. Transient allocations are unmeasured.
GPU time drifted across both modes and the first-fit cycle count was higher.
Keep this uncommitted in the yard pending repeatable cost checks and visual
approval. The world integration requirements below still apply.

#### Original 05B comparison

| First person at 75° vertical FOV, 16∶9 | What to check |
|---|---|
| [Standard](../../.build/survivor-anatomy/20261222T152834289299Z/standard.webp) and [05B](../../.build/survivor-anatomy/20261222T152834289299Z/standing.webp) | Same lens, position and lighting. Check the thumb opening, palm tilt and left edge. |
| [Normal-speed walk](../../.build/survivor-anatomy/20261222T152834289299Z/walk.webp) | 1 s standing, 4 s walking on the trail, 1 s settling. Playback repeats from the original location. |
| [Stride A](../../.build/survivor-anatomy/20261222T152834289299Z/frame_037.webp), [stride B](../../.build/survivor-anatomy/20261222T152834289299Z/frame_052.webp), [stop](../../.build/survivor-anatomy/20261222T152834289299Z/frame_179.webp) | Check gentle opposite motion and return to rest. |

[HandRest](../../addons/addon_character_calibration/anatomy/hand_rest.gd)
fits the survivor's two open meshes once on demand and keeps the original
materials. The [arm solver](../../addons/addon_character_calibration/mannequin.gd)
uses the same optical frame and gait phase at physics and presentation time.
The [first fit](../../.build/survivor-anatomy/20261222T151851082931Z/standing.webp)
showed fingertips instead of left knuckles. The [second](../../.build/survivor-anatomy/20261222T152037084535Z/standing.webp)
showed too much left hand. [Wrist rotation](../../.build/survivor-anatomy/20261222T152129935697Z/standing.webp),
[both hands](../../.build/survivor-anatomy/20261222T152325283642Z/standing.webp),
[finger curl](../../.build/survivor-anatomy/20261222T152454625085Z/standing.webp),
[thumb opening](../../.build/survivor-anatomy/20261222T152630185955Z/standing.webp)
and [final proof](../../.build/survivor-anatomy/20261222T152735854254Z/standing.webp)
remain available. The thumb and index are more angular than the concept.
The projected mesh bounds at rest start 72.7% down on the right, 95.2%
on the left. The right edge of the central trail remains clear.

The [isolated check](../../reports/checks/20261222T152834289299Z/console.log) exercised
the pose switches, segment lengths over five pitches and the same camera
and motor on both sides of the toggle. This checked the grip and traversal
pose flags directly. At the 1.4 m/s study pace the motor covered 5.609 m.
The right wrist rose and fell over a 4.91 mm range, then returned to rest.
The [manifest](../../.build/survivor-anatomy/20261222T152834289299Z/review.json) records the source and media hashes.
All 180 frames decoded at 30 fps over 6,000 ms. With sufficient
[approved storage](../../docs/DEVELOPMENT_RETENTION.md#05b-empty-hands),
append `--proof` for selected stills or reproduce the full capture with

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 210 --require "CALIBRATION failures=0" -- --yard-review --survivor --study-survivor --hands-05b
```

| Recorded order | Standard | Standard | 05B | Standard | 05B | Standard |
|---|---:|---:|---:|---:|---:|---:|
| Thread cycles in millions for 1,440 solves | 25.91 | 27.97 | 34.35 | 25.97 | 28.97 | 29.04 |
| Elapsed µs per solve | 7.70 | 7.86 | 10.18 | 7.62 | 8.58 | 8.20 |
| CPU render ms for 30 frames | 6.24 | 6.55 | 6.32 | 6.00 | 6.02 | 6.52 |
| GPU ms for 30 frames | 21.00 | 40.85 | 45.27 | 51.93 | 54.05 | 55.62 |

First selection used 2.415 ms, 5,992 retained bytes and three net objects.
Each pass replayed 24 identical cycles of 60 solves with 160 retained bytes,
zero net objects, 1,590 draws and 5,706,480 primitives for the rendered cycle.
Static peak was 179,132,492 bytes before encoding. Thread CPU time was
quantized to 0 or 15,625 µs. Transient allocations are unmeasured.
The pose cost rose and GPU timings drifted across both modes. Keep this
experimental pending visual review and a stable comparison. The installed
human lacks the fitted finger weights. Before world use, verify that fit,
measure costs in play and replay item and traversal transitions in a world.

### Upper torso gaze

**Studio only, awaiting visual review.** [Watch the 7.2 second loop](../../.build/survivor-anatomy/20261222T143934073423Z/look-around.webp)
or [inspect the resting pose](../../.build/survivor-anatomy/20261222T143934073423Z/standing.webp).
The uncapped survivor uses the restored face below. All three perspective views
(0°, 42°, −78°) share the same 216 samples at 30 fps. Eyes lead the turns,
the neck and shoulders follow, and the lids close twice. Open
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
with F6 and press **U**. Left and Right orbit in 15° steps during playback.
Press **U** again for the face close-up or **1** to return to the body.
The yard and world remain unchanged.

The [first check](../../reports/checks/20261222T143746305527Z/console.log) tested for the
exact resting pose one sample early. The corrected check evaluates the
endpoint and measures the last step separately (0.056 mm of head travel).
See the [blink preview](../../.build/survivor-anatomy/20261222T143812542689Z/frame_067.webp),
[final check](../../reports/checks/20261222T143934073423Z/console.log) and
[source and capture hashes](../../.build/survivor-anatomy/20261222T143934073423Z/review.json).
Decoding the WebP confirmed a 7,200 ms repeat. In the near-profile crop
the mean channel difference across the seam was 0.90 levels, compared
with 0.92–1.05 on adjacent resting frames. The smaller range of motion
in that view made a peak-to-seam ratio of 10 an unreliable check.

| Isolated studio, totals per pass | Eyes only 1 | Eyes only 2 | Head follow 1 | Head follow 2 |
|---|---:|---:|---:|---:|
| Thread cycles, millions per 648 poses | 4.705 | 4.412 | 13.620 | 13.429 |
| Viewport CPU, ms per 54 frames | 11.493 | 12.002 | 11.865 | 12.027 |
| Viewport GPU, ms per 54 frames | 55.985 | 48.374 | 68.803 | 83.189 |

Each pass uses the same eye and lid commands three times and renders every
fourth sample separately. Head follow computes fixation and rotates four
additional bones. The thread CPU timer read zero at this resolution.
Each pass recorded 1,566 draws, 12,575,412 primitives, 160 retained bytes,
zero net objects and a static peak of 177,079,193 bytes. Transient allocations
remain unmeasured. Separate capture took 31.684 s for 6,711,070 media bytes.
The extra pose work and higher, variable GPU totals keep the motion
in the studio. Before considering gameplay, review likeness and motion,
then profile the playable rig including transient allocations and repeat
the comparison at matching cost.

Reproduce within the [study allowance](../../docs/DEVELOPMENT_RETENTION.md#upper-torso-gaze-animation)
with the retained study resource. Append `--proof` for selected samples.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 240 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --anatomy-review --anatomy-upper --anatomy-girdle --face-fit --restore-face --torso-gaze
```

### Survivor facial identity

**Restored in the studio on `95f5e04e`, awaiting visual review.**
The player reported a progressive loss of identity and seriousness
across two revisions. Open [studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
with F6, press **S** for the restoration, then **I** to glance, blink
and return to rest. Left and Right turn the head and body. **S**
compares the prior sculpt at the same angle. Both experiments remain
available with **F** and **H**. The yard and world are unchanged.

| Uncapped perspective renders | Reading order |
|---|---|
| [Restored portrait](../../.build/survivor-anatomy/20261222T143152435248Z/textured.webp) | Front and 36° above, profile and −55° below |
| [Same light and camera](../../.build/survivor-anatomy/20261222T143152435248Z/comparison.webp) | Previous revision above, restored below |
| [3D eyes and lids](../../.build/survivor-anatomy/20261222T143152435248Z/eyes.webp) | Rest, glance, blink, rest |

The [early uncapped portrait](images/survivor-face-head.jpg) shows
a level mouth, low brows and a clear break below the cheekbones.
It predates the moving eyes and uses different lighting. For a
controlled comparison use the top row of the [first perspective
pair](../../.build/survivor-anatomy/20261222T125612454573Z/comparison.webp)
as the starting point. The first fit lifted both mouth corners and
recessed the chin. The [second pair](../../.build/survivor-anatomy/20261222T142151834652Z/textured.webp)
shows the additional uneven lift, higher brow arches and narrower
lower face. Together they suggest a slight smile at rest.

The [restoration](../../addons/addon_character_calibration/anatomy/survivor_portrait.gd)
uses the difference in front surface depth of the two historical
survivor meshes identified in [provenance](../../addons/addon_character_calibration/PROVENANCE.md).
It bypasses both recent face fits. The first mesh with 3D eyes in
this checkout supplies the reference. The current eyelids, ears, hair,
neck attachments, jaw hinge and skin texture remain. The [first proof](../../.build/survivor-anatomy/20261222T142935964406Z/textured.webp)
showed a crease where the surface samples ended near the jaw.
The [second proof](../../.build/survivor-anatomy/20261222T143049546025Z/textured.webp)
fades the offsets before that edge and lowers the resting lids slightly.
The forehead still has a small change of plane near the hairline.

The [isolated check](../../reports/checks/20261222T143152435248Z/console.log)
measured eight points at the brow, cheek, nose, mouth and chin.
Mean absolute depth error against the reference was 2.35 mm on the
unmodified jaw study and 0.15 mm after restoration, with a maximum
of 0.54 mm. Likeness still needs visual review. All 96 scalp joins
and moving lid positions matched the
rig at bind time. No triangles reversed. Both eye regions changed
on gaze and closure and matched their original sampled luminance
on reopening. The **I** sequence returned the lids to resting closure
and zero vertical tracking.
The [manifest](../../.build/survivor-anatomy/20261222T143152435248Z/review.json)
records hashes, source identity and projection. Append
`--face-fit --restore-face` to the shoulder girdle check below,
with optional `--proof` for smaller sheets.

| Matched walk and viewport | Previous 1 | Previous 2 | Restored 1 | Restored 2 |
|---|---:|---:|---:|---:|
| 600 poses, million thread cycles | 49.60 | 53.07 | 43.87 | 51.42 |
| Thread CPU ms | 31.250 | 31.250 | 15.625 | 15.625 |
| 48 viewport frames, CPU ms | 11.51 | 12.36 | 12.07 | 13.16 |
| 48 viewport frames, GPU ms | 29.05 | 42.11 | 53.95 | 63.35 |

Both restored passes include lid orientation updates. Each pass
reported 1,392 draws, 11,178,144 primitives, 160 retained bytes,
no net object growth and a shared process static peak of 175,783,127
bytes. Building the restored mesh and material took 39.59 ms and
retained 266,295 static bytes before caching. The final GPU totals
rose and the [preview timings](../../reports/checks/20261222T143049546025Z/console.log)
varied. Before considering a playable change, confirm likeness,
separate shader and pose costs with stable GPU timings, measure
transient allocations and check blink and gaze in the yard.

### Perspective face refinement

**Studio only on `95f5e04e`. [Likeness issue open](#survivor-facial-identity).** Start
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
with F6 and press **H**. Toggle **H** for the previous rebuild, **G**
for neutral grey or skin and Left or Right to turn. **F** retains
the earlier jaw comparison. **1** restores the studio body view.

The [grey](../../.build/survivor-anatomy/20261222T142151834652Z/grey.webp) and
[textured](../../.build/survivor-anatomy/20261222T142151834652Z/textured.webp)
sheets show the previous rebuild above the refinement. Each row uses
the same perspective camera and uncapped pose at 0°, 36°, 90° and
−55°. The [manifest](../../.build/survivor-anatomy/20261222T142151834652Z/review.json)
records file hashes, the 860 mm camera distance and the 289 mm field
height at the subject plane. To reproduce within the
[face study allowance](../../docs/DEVELOPMENT_RETENTION.md#face-and-camera-comparison)
run the shoulder girdle check below with `--face-fit --refine`.
Add `--proof` for the smaller sheets.

The [first adjustment](../../.build/survivor-anatomy/20261222T130219287936Z/textured.webp)
left a pointed nose. A new series of bridge and tip sections turned
[one triangle](../../reports/checks/20261222T141708863295Z/console.log) inward.
[Locating it](../../reports/checks/20261222T141840031379Z/console.log) at the
nostril led to a softer blend into the existing rim.
The [next proof](../../.build/survivor-anatomy/20261222T141910641373Z/grey.webp)
showed a deep groove beside the bridge and a dip at the temple.
The final fit softened both transitions and eased the mouth corners.
An [untyped test expression](../../reports/checks/20261222T142029163224Z/console.log)
and a [report reservation](../../reports/checks/20261222T142054235344Z/run.json)
blocked the initial full checks. The expression now declares its type
and the two-sheet review reserves space from measured output sizes
within the existing ceiling.

The [final check](../../reports/checks/20261222T142151834652Z/console.log)
found 1,990 of 3,497 face vertices moved by over 0.01 mm, with a
maximum change of 5.36 mm. No tested triangles reversed. All 96 scalp
seam positions, moving eyelid positions, rig weights, indices and UVs
were preserved. On a vertical line 44 mm from centre, the brow at
18 mm above eye height projected 0.29 mm beyond the average depth
at 9 and 27 mm, previously 1.51 mm. The corresponding measure at the
nose tip, 37 mm below eye height with samples 5 mm above and below,
fell from 1.90 to 1.35 mm. The surface 26 mm to the side and 13 mm
below eye height came forward 2.54 mm. The jaw tapers more below
the cheeks. The chin sits 3.49 mm behind the lower lip.

| Matching poses and viewport | Previous 1 | Previous 2 | Refined 1 | Refined 2 |
|---|---:|---:|---:|---:|
| 600 poses, million thread cycles | 70.65 | 42.43 | 45.31 | 41.30 |
| Thread CPU ms | 31.250 | 15.625 | 15.625 | 15.625 |
| 48 viewport frames, CPU ms | 11.13 | 10.77 | 11.37 | 10.27 |
| 48 viewport frames, GPU ms | 76.72 | 26.81 | 41.62 | 74.91 |

The additional fit took 41.81 ms to build once and retained 22,860
static bytes during construction. Each run recorded 1,392 draws,
11,178,144 primitives, 160 retained bytes, no net object growth and a
process static peak of 174,592,349 bytes. Timings varied and transient
allocations remain unmeasured. Keep the cached study local. Inspect
the thin lower eyelid edge and faceting beside the nose in grey,
check full blink and moving gaze and repeat cost measurements under
stable conditions before considering a yard or world change.

### Face and camera comparison

**Local fitting study on `95f5e04e`. [Likeness issue open](#survivor-facial-identity).** Start
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
with F6 and press **F**. Compare the earlier and rebuilt faces with
**F**, switch grey and skin with **G**, change projection with **O**
and turn with Left and Right. **1** returns to the original studio
lighting and lens. The yard and world retain their existing models.

| Uncapped close-ups | Top row | Bottom row |
|---|---|---|
| [Same perspective camera](../../.build/survivor-anatomy/20261222T125612454573Z/comparison.webp) | Previous jaw fit | Rebuilt face |
| [Neutral grey](../../.build/survivor-anatomy/20261222T125612454573Z/grey.webp) | Perspective | Orthographic |
| [Textured](../../.build/survivor-anatomy/20261222T125612454573Z/textured.webp) | Perspective | Orthographic |

Angles run 0°, 36°, 90° and −55° from left to right. The white
lights, camera position, head pose and 289 mm vertical coverage at
the target plane are shared. The camera sits 860 mm from that plane.
The [sculpt](../../addons/addon_character_calibration/anatomy/face_fit.gd)
keeps the existing mesh topology and portrait registration. On the
front surface 34 mm from centre, the change in depth between 23 and
43 mm below eye height fell from 7.47 to 4.49 mm. The lower cheek
now carries more volume. At the centre, the sampled chin sits 3.73 mm
behind the lower lip, previously 0.35 mm. The resting lids moved up
to 0.75 mm with less than 0.001 mm change in sampled globe clearance.
All 96 shared temple and scalp positions matched. No tested triangles
reversed. The profile still has some angularity at the brow and nose.

The [first fit](../../.build/survivor-anatomy/20261222T124926591461Z/comparison.webp)
had a strong band beneath the cheeks and too much chin setback.
The [next fit](../../.build/survivor-anatomy/20261222T125114010661Z/comparison.webp)
spread out the cheek volume. The [lid study](../../.build/survivor-anatomy/20261222T125242337985Z/textured.webp)
added the opposite view. The [grey light check](../../.build/survivor-anatomy/20261222T125354184505Z/grey.webp)
exposed a temple seam. The [corrected proof](../../reports/checks/20261222T125501950557Z/console.log)
and [final check](../../reports/checks/20261222T125612454573Z/console.log) verify that
the two surfaces meet. Append `--face-fit` to the shoulder girdle
command below, with optional `--proof` for smaller sheets. The
[manifest](../../.build/survivor-anatomy/20261222T125612454573Z/review.json) records the source and image hashes.

| Same motion and viewport workload | Earlier 1 | Earlier 2 | Rebuilt 1 | Rebuilt 2 |
|---|---:|---:|---:|---:|
| 600 poses, million thread cycles | 43.44 | 42.92 | 45.67 | 52.48 |
| Thread CPU ms | 15.625 | 15.625 | 15.625 | 15.625 |
| 48 viewport frames, CPU ms | 11.58 | 11.47 | 11.18 | 11.77 |
| 48 viewport frames, GPU ms | 70.15 | 35.06 | 51.05 | 93.28 |

The new mesh took 58.09 ms to construct and retained 29,528 static
bytes in that interval. The studio caches it. The timed passes each
reported 1,392 draws, 11,178,144 primitives, 160 retained bytes,
zero net objects and a shared process static peak of 174,175,241
bytes. Cycle counts rose in the final run and GPU timings varied.
Transient allocations remain unmeasured. Keep this trial local while
checking cold construction, stable pose costs, the full blink and
moving gaze before any yard integration.

### Jaw, neck and forearms

**Local fitting study on `2b8bafae`, visual review pending.** Start
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
with F6 and press **J**. Use **N** to follow the head and **E** to
follow the elbow. Switch arms with **L**, turn with Left and Right,
walk with **W** and compare the earlier fit with **J** at any point.
The playable yard and world remain unchanged.

| Godot close-ups without the cap | Earlier left, rebuilt right | Rebuilt standing | Rebuilt walking |
|---|---|---|---|
| Jaw and neck at 32°, 90°, 139° | [Profile](../../.build/survivor-anatomy/20261222T124107296645Z/jaw-pair-stand.webp) | [Standing](../../.build/survivor-anatomy/20261222T124107296645Z/jaw-stand.webp) | [Walking](../../.build/survivor-anatomy/20261222T124107296645Z/jaw-walk.webp) |
| Right elbow and forearm at 38°, 90°, 147° | [Profile](../../.build/survivor-anatomy/20261222T124107296645Z/forearm-pair-stand.webp) | [Standing](../../.build/survivor-anatomy/20261222T124107296645Z/forearm-stand.webp) | [Walking](../../.build/survivor-anatomy/20261222T124107296645Z/forearm-walk.webp) |

The [surface fit](../../addons/addon_character_calibration/anatomy/joint_fit.gd)
recesses the throat behind the chin, reshapes the angle below the ear
and lets the skull carry the jaw separately from the nape. Each elbow
has its own corrective as the forearm flexes. The new forearm tapers
from an asymmetric cross section below the rolled cuff into the same
wrist. The narrower shoulders, relaxed pose, face above the jaw and
1.4 m/s gait are shared. Each camera follows the joint through 30
distinct frames in one second. The expression remains fixed. Some
horizontal shading at the nape and stretched forearm hairs are visible.

In bind space, the sampled chin projects 52.8 mm beyond the throat,
up from 42.6 mm. The rear elbow tip rises 4.0 mm above the chord
between samples 28 mm on either side, down from 9.7 mm. Both arm
correctives peaked at 0.728 weight. All 160 shared cuff samples
matched and no movement reached the wrist attachment. The foot,
loop and studio switch checks passed on the private desktop.
Append `--anatomy-walk --posture --joint-fit` to the shoulder girdle
command below. The [manifest](../../.build/survivor-anatomy/20261222T124107296645Z/review.json) records the source
and output hashes.

The [initial check](../../reports/checks/20261222T123723246117Z/console.log) failed type
inference in the test. The [first fit](../../reports/checks/20261222T123742530993Z/console.log)
left a notch at the nape. The [next proof](../../reports/checks/20261222T123909234192Z/console.log)
softened the nape and elbow. The [camera proof](../../reports/checks/20261222T124035678976Z/console.log)
also checked the new framing controls. The
[full run](../../reports/checks/20261222T124107296645Z/console.log) timed the same walk twice
per fit with 600 poses and 48 viewport frames per pass.

| Measurement | Earlier 1 | Earlier 2 | Rebuilt 1 | Rebuilt 2 |
|---|---:|---:|---:|---:|
| Thread cycles, millions | 49.43 | 51.05 | 40.03 | 45.62 |
| Thread CPU ms | 15.625 | 15.625 | 15.625 | 15.625 |
| Viewport CPU ms | 16.01 | 17.53 | 11.22 | 10.36 |
| Viewport GPU ms | 81.93 | 29.75 | 69.05 | 76.30 |

All passes reported 1,008 draws, 7,495,968 primitives, 160 retained
bytes, zero net objects and a shared 172,679,512-byte static peak.
First construction took 189 ms and 256 ms respectively. Timing varied
and the launcher tests overlapped part of the full run. Transient
allocations and GPU memory for the extra blend shapes remain unmeasured.
Keep this comparison local until repeatable cold construction, pose
and render costs are established. Review full neck turns and equipment
grips in the yard before adopting this fit.

### Relaxed posture

**Fitting studio trial on `b695f6cb`, pending visual review.** From
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
with F6, press **P** to see the revised shoulders with relaxed posture.
Use **W** to walk, **C** for the upper body and Left or Right to turn.
In workwear, **P** compares the poses at the same angle and point in
the stride. **B** still changes shoulder width independently. The yard
and world do not use this experiment.

| Uncapped Godot views | Standing | Walking at 1.4 m/s |
|---|---|---|
| Earlier left, relaxed right | [Profile](../../.build/survivor-anatomy/20261222T121240327263Z/profile-stand.webp) | [Matched stride](../../.build/survivor-anatomy/20261222T121240327263Z/profile-walk.webp) |
| Relaxed at 24°, 90°, 151° | [Whole body](../../.build/survivor-anatomy/20261222T121240327263Z/body-stand.webp) | [Full stride](../../.build/survivor-anatomy/20261222T121240327263Z/body-walk.webp) |
| Relaxed at 12°, 90°, −136° | [Upper body](../../.build/survivor-anatomy/20261222T121240327263Z/shoulders-stand.webp) | [Shoulder and head motion](../../.build/survivor-anatomy/20261222T121240327263Z/shoulders-walk.webp) |

The earlier walk distributed one turn across the spine and straightened
the neck to level the head. [Workwear](../../addons/addon_character_calibration/anatomy/workwear.gd)
now has an optional curve through the lower back and ribcage with a
separately balanced head. The chest settles after the pelvis, then the
shoulders, elbows and wrists follow. Both comparisons use the same
57 bones, outfit, shoulder width, stride length and camera.

The standing head joint leads the neck by 29.8 mm, previously 8.0 mm.
Across 60 samples the mean walking lead rose from 11.5 to 31.8 mm.
Vertical head travel fell from 63.7 to 50.0 mm peak to peak. Maximum
absolute head pitch rose from 1.72° to 3.15°. The expression stays
fixed and the whole sole stays flat through support. Review the heel
and toe transition before judging the remaining stiffness.

The [first trial](../../reports/checks/20261222T121039974191Z/console.log)
misidentified the supporting foot and failed the contact test. The
[corrected run](../../reports/checks/20261222T121240327263Z/console.log)
preserves the original right foot lead, opposite arm swing and weight
over each support foot. Both mid-stride posture switches passed.
At 61 sampled times, sole, ankle and slide errors stayed below
0.001 mm. All bones returned to the starting pose. Each view has
30 distinct frames in 1,000 ms. See the [source and image hashes](../../.build/survivor-anatomy/20261222T121240327263Z/review.json).
Append `--anatomy-walk --posture` to the shoulder girdle command below.

| Same timed work per pass | Earlier 1 | Earlier 2 | Relaxed 1 | Relaxed 2 |
|---|---:|---:|---:|---:|
| 600 poses, million thread cycles | 39.52 | 40.29 | 39.23 | 44.85 |
| Thread CPU ms | 15.625 | 15.625 | 15.625 | 15.625 |
| 48 viewport frames, CPU ms | 10.09 | 9.72 | 10.99 | 9.97 |
| 48 viewport frames, GPU ms | 25.12 | 48.53 | 80.69 | 18.70 |

Each pass reported 1,008 draws, 7,495,968 primitives, 160 retained
bytes, zero net objects and the same process peak of 171,642,637
static bytes. Transient allocations remain unmeasured. Repeat with
stable clocks and allocation tracing, then check gaze, hand clearance
and downstream cost in the yard before considering gameplay use.

### Shoulders in motion

**Local studio comparison, visual review pending.** Start
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
with F6. **B** from the opening view selects the revised grey figure.
Use **T** and **R** for the extended and resting poses. **W** starts
the fitted walk, **C** changes framing and **B** switches shoulder
fits at the same stride phase. **5** returns to the selected grey
torso. The playable yard and world remain unchanged.

| Godot review | Stationary | Moving or extended |
|---|---|---|
| Grey at 0°, 36°, 144°, 180° | [Rest](../../.build/survivor-anatomy/20261222T120007869435Z/torso-rest.webp) | [T-pose](../../.build/survivor-anatomy/20261222T120007869435Z/torso-t.webp) |
| Other grey angles | [85° and 122°](../../.build/survivor-anatomy/20261222T120007869435Z/profile.webp) | [Full arm span](../../.build/survivor-anatomy/20261222T120007869435Z/span.webp) |
| Uncapped outfit | [Full body](../../.build/survivor-anatomy/20261222T120007869435Z/body-stand.webp) | [Walking](../../.build/survivor-anatomy/20261222T120007869435Z/body-walk.webp) |
| Sleeves and vest | [Standing](../../.build/survivor-anatomy/20261222T120007869435Z/shoulders-stand.webp) | [Arm swing](../../.build/survivor-anatomy/20261222T120007869435Z/shoulders-walk.webp) |

The [width comparison](../../.build/survivor-anatomy/20261222T120007869435Z/breadth.webp) uses the wide original on
the left. Compare the previous narrow [resting pose](../../.build/survivor-anatomy/20261222T115248291609Z/torso-rest.webp)
for the tip and inner arm changes alone. The narrow figure stays at
493.1 mm across the relaxed deltoids. The top outline now slopes across
the shoulder tip. In T-pose the largest local rise sampled every 5 mm
fell from 1.56 mm to zero. On the hanging arms, the largest change
between successive lateral displacements sampled 10 mm apart fell from
3.48 to 1.86 mm on the left and from 2.77 to 1.62 mm on the right.
The [initial diagnostic](../../reports/checks/20261222T115614947051Z/console.log) failed during
array conversion. The [first revision](../../reports/checks/20261222T115843044695Z/console.log)
removed the peak but increased the inner bend. Fitting the inside of
the arm in chest space softened that corner. Five poses passed the mesh
and angle checks. The [vest and flannel](../../addons/addon_character_calibration/anatomy/workwear.gd)
now follow the selected rig. The sleeves are still close fitting and
the expression is fixed. Check the armholes with equipment before
considering gameplay use.

Run the shoulder girdle command below with `--anatomy-walk` added,
without `--original-girdle`. Add `--proof` for smaller stills. Both
loops have 30 distinct frames per view in 1,000 ms at 1.4 m/s.
The 57 bones return to the start pose. The 61 foot samples stayed
within 0.001 mm of the stance target. The unchanged passes showed the
old walk restoring the wide fit. The updated passes kept the narrow
bind and verified the switch at 0.27 s.

| Run | Grey build / outfit fit ms | Walk M cycles, 600 poses | Walk CPU ms, 48 frames | Walk GPU ms |
|---|---:|---:|---:|---:|
| [Control](../../reports/checks/20261222T115706465796Z/console.log) | 571 / 107 | 36.73 / 34.48 | 9.80 / 9.97 | 66.54 / 84.37 |
| [Repeat](../../reports/checks/20261222T115727882946Z/console.log) | 565 / 109 | 35.96 / 33.91 | 9.89 / 9.61 | 64.73 / 63.68 |
| [Revised proof](../../reports/checks/20261222T115940597718Z/console.log) | 579 / 118 | 33.80 / 33.29 | 10.30 / 10.06 | 64.28 / 166.09 |
| [Full review](../../reports/checks/20261222T120007869435Z/console.log) | 593 / 114 | 35.17 / 35.01 | 19.96 / 14.49 | 61.31 / 65.52 |

Per walk pass there were 1,008 draws, 160 retained static bytes and
zero net objects. Primitive count went from 7,504,992 to 7,495,968.
Outfit fit retained 468,251 bytes versus 447,582. Grey poses still used
144 draws and 7,766,976 primitives. Peak static use at the last walk
check was 179,462,966 bytes. The [full run](../../reports/checks/20261222T120007869435Z/run.json)
peaked at 1,737,199,616 private, 872,394,752 working set and 662,089,728
dedicated GPU bytes. Higher viewport CPU times and varying GPU timings
need a repeat under matched load with allocation tracing. Leave the
comparison uncommitted and out of gameplay.

### Shoulder girdle

**Local grey fitting study, visual review pending.** In
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
press **B** for the rebuilt torso, **R** for relaxed, **T** for T-pose
and Left or Right to rotate. Press **B** again to compare at fixed framing.
Both meshes use the same 57-bone hierarchy. Dressed views restore the
original bind transforms in the initial comparison. The subsequent
[fitted walk](#shoulders-in-motion) now retains the selected proportions.

The original front outline looked broad and rectangular. In the
[matched front comparison](../../.build/survivor-anatomy/20261222T115248291609Z/breadth.webp) the distance between
the upper arm joints at rest changes from 407.5 to 359.6 mm. Outside
width across the deltoids changes from 545.8 to 493.1 mm at a waist
width of 268.7 mm. The upper arm and forearm remain 300 and 260 mm long.
The [surface](../../addons/addon_character_calibration/anatomy/upper_body.gd)
gives the outer clavicle, shoulder blade and deltoid different contours
in the two poses. Check the dip above the shoulder tip and the narrow
underarm space when judging the silhouette.

| Unclothed torso from the neck to the waist | Earlier | Rebuilt |
|---|---|---|
| Relaxed at 0°, 36°, 144°, 180° | [Standing](../../.build/survivor-anatomy/20261222T114803533459Z/torso-rest.webp) | [Standing](../../.build/survivor-anatomy/20261222T115248291609Z/torso-rest.webp) |
| T-pose at the same angles | [Extended](../../.build/survivor-anatomy/20261222T114803533459Z/torso-t.webp) | [Extended](../../.build/survivor-anatomy/20261222T115248291609Z/torso-t.webp) |
| Full reach from both sides | [Arm span](../../.build/survivor-anatomy/20261222T114803533459Z/span.webp) | [Arm span](../../.build/survivor-anatomy/20261222T115248291609Z/span.webp) |
| Relaxed at 85° and 122° | [Profile](../../.build/survivor-anatomy/20261222T114803533459Z/profile.webp) | [Profile](../../.build/survivor-anatomy/20261222T115248291609Z/profile.webp) |

Reproduce in the main project using the private desktop. Add
`--original-girdle` for the control or `--proof` for smaller sheets.
Admission is subject to the [remaining allowance](../../docs/DEVELOPMENT_RETENTION.md).

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 165 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --anatomy-review --anatomy-upper --anatomy-girdle
```

The [initial control](../../reports/checks/20261222T114733345233Z/console.log) failed the Windows
certificate check. Both unchanged repeats passed. The [first fit](../../reports/checks/20261222T114957600715Z/console.log)
failed the shoulder taper, collar and rear ridge checks. Spreading the
inset across the ribs and deltoid and easing the ridges passed the
[preview](../../reports/checks/20261222T115038701971Z/console.log). The [first comparison](../../.build/survivor-anatomy/20261222T115126171222Z/breadth.webp)
showed a kink on the inside of the arm. The subsequent fit carries that
surface inboard sooner. All five poses passed the mesh and slope checks,
with zero collapsed triangles or sharp reversals. The crest and width
checks use posed vertex positions. The older fixed chest and arm probes
follow the shifted landmarks. The rear fold turns at most 23.84°.

| Run | Build ms | 600 poses, million cycles | 48 frames CPU ms | GPU ms |
|---|---:|---:|---:|---:|
| [Control](../../reports/checks/20261222T114803533459Z/console.log) | 554 | 24.27 / 23.49 | 9.02 / 9.18 | 141.62 / 68.32 |
| [Control repeat](../../reports/checks/20261222T114828933908Z/console.log) | 510 | 24.50 / 23.37 | 10.49 / 9.82 | 68.69 / 158.44 |
| [Rebuilt preview](../../reports/checks/20261222T115222191884Z/console.log) | 673 | 23.33 / 30.00 | 8.60 / 8.89 | 70.84 / 153.41 |
| [Rebuilt full](../../reports/checks/20261222T115248291609Z/console.log) | 562 | 22.87 / 22.77 | 9.40 / 8.66 | 71.89 / 154.26 |

Each measured pass used 144 draws and 7,766,976 primitives, with 160
retained static bytes and zero net objects. Both surfaces have 40,442
vertices and 80,880 triangles. Construction retained 966,564 bytes in
the original and 1,016,977 in the final build. Peak static use at the
pose check was 170,021,113 and 170,399,311 bytes in the two full runs.
The [final receipt](../../reports/checks/20261222T115248291609Z/run.json) records process peaks of
1,744,404,480 private, 850,706,432 working set and 662,077,440 dedicated
GPU bytes, including comparison captures and switching. Mesh construction
is slower and timings vary. Keep local and uncommitted pending visual
review, transient allocation measurements and a repeat cost comparison
before adopting the fit for the outfit or gameplay.

### Textured walk

**Local fitting studio, 2026-12-22. Visual review pending.** Open
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
with F6 and press **W** to walk or stop. **C** selects fitted workwear
and switches between the full figure and shoulders. Turn with Left and
Right. Use **R** for relaxed standing, **T** for the extended arms,
**5** for the grey study or **1** for the earlier outfit. The playable
yard character and the world player remain unchanged.

| Three synchronized views | Standing | Walking at 1.4 m/s |
|---|---|---|
| Body at 24°, 90°, 151° | [Still](../../.build/survivor-anatomy/20261222T113835019055Z/body-stand.webp) | [Loop](../../.build/survivor-anatomy/20261222T113835019055Z/body-walk.webp) |
| Upper body at 0°, −52°, −122° | [Still](../../.build/survivor-anatomy/20261222T113835019055Z/shoulders-stand.webp) | [Loop](../../.build/survivor-anatomy/20261222T113835019055Z/shoulders-walk.webp) |

The [fit](../../addons/addon_character_calibration/anatomy/workwear.gd)
uses the refined shoulder surface, lowered-arm correction, elbows,
forearms and articulated hands. The plaid follows the raised pattern
through skinning. The uncapped head, eyes, vest, trousers and boots
use the existing study outfit. The earlier arm meshes are hidden.
The [first preview](../../.build/survivor-anatomy/20261222T113534315647Z/body-0.webp)
used the wrong atlas dimensions on the forearms and clipped the leading
boot. The [next pass](../../.build/survivor-anatomy/20261222T113640548062Z/body-0.webp)
corrected the mapping and frame width. Inspect shoulder roundness,
the hand clearance at the pockets and knee extension before promotion.
The face holds its inspection expression.

This is a new flat-ground studio cycle using the lab stride length
and pace. The ground marks travel with the stance foot. At 61 sample
times across one second both boot soles stayed within 0.001 mm of the
ground during support and no foot sank more than 0.001 mm. All 57 bones
returned to the starting pose. Each WebP loop has 30 distinct frames
per angle over 1,000 ms. The [manifest](../../.build/survivor-anatomy/20261222T113835019055Z/review.json)
records the sources and output hashes. Append `--anatomy-walk` to the
[grey upper body command](#grey-upper-body), optionally with `--proof`
for four stride samples and standing per sheet. Check [storage](../../docs/DEVELOPMENT_RETENTION.md#anatomy-study-allowance)
before repeating.

The [first](../../reports/checks/20261222T113317217797Z/console.log) and
[second](../../reports/checks/20261222T113339390673Z/console.log) unchanged
controls measured the original static poses. For comparable moving
work the [final check](../../reports/checks/20261222T113835019055Z/console.log)
drove both outfits with the same 600 poses and 48 rendered frames
at 640 × 640 before the close-up lighting and WebP encoding.

| Outfit | Million cycles | Viewport CPU ms | GPU ms | Draws | Primitives |
|---|---:|---:|---:|---:|---:|
| Earlier | 35.36 / 33.62 | 10.92 / 10.63 | 128.87 / 123.94 | 1,248 | 3,922,656 |
| Fitted | 35.16 / 35.12 | 10.89 / 10.46 | 126.19 / 123.56 | 1,056 | 7,507,488 |

Each pose pass retained 160 static bytes and zero net objects. Fitting
took 121.5 ms in this run. Static memory peaked at 178,559,978 bytes
during the paired check. Process peaks were 1,251,811,328 private
commit, 854,679,552 working set and 393,560,064 dedicated GPU bytes.
The [preview](../../reports/checks/20261222T113759054279Z/console.log) had
variable GPU timings. Keep the study opt-in and uncommitted pending
transient allocation measurements, lower mesh cost and in-world testing.

### Rear light at 122 degrees

**Local fitting studio, 2026-12-22. Visual review pending.** In
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
select **7**, **R** and **L** and turn to 120° for the nearest interactive
angle. The capture uses 122° in the first column on the left arm.
The upper row shows T-pose and the lower row shows relaxed standing.

| Close-up | Before | Revised |
|---|---|---|
| Left, 122°, 139°, 174° | [Back](../../.build/survivor-anatomy/20261222T112158467482Z/inner-back.webp) | [Back](../../.build/survivor-anatomy/20261222T112935859727Z/inner-back.webp) |
| Right, 32°, −4°, −35° | [Front](../../.build/survivor-anatomy/20261222T112158467482Z/inner-front.webp) | [Front](../../.build/survivor-anatomy/20261222T112935859727Z/inner-front.webp) |

The [light isolation test](../../reports/checks/20261222T112421979042Z/console.log)
reproduced the bright line in the relaxed view. Switching off the rear
light reduced preview contrast from 34.5 to 1.7. Enabling its shadow
alone at a 4,000 m camera range made no difference. In a
[second control](../../reports/checks/20261222T112511150606Z/console.log)
shortening the range alone also left the line. Combining a short range
with a rear shadow eliminated the light leaking through the torso.
The grey studio uses 8 m to include the high deltoid view. Returning
to the dressed figure restores its light and camera settings.

The [first preview](../../reports/checks/20261222T112618771542Z/console.log)
with two shadow sources added an extra draw per frame and speckles.
The [single rear shadow](../../reports/checks/20261222T112703537175Z/console.log)
kept the same capture draw count. A [wider light](../../reports/checks/20261222T112749257719Z/console.log)
restored the leak. The [first full-size sheet](../../.build/survivor-anatomy/20261222T112825937512Z/inner-back.webp)
showed scattered bright samples along the arm at 1° angular diameter.
The final filtered directional shadow uses 0°. In the uncompressed
122° view, the mean peak contrast against both flanks 5 mm away
dropped from 38.18 to 1.77 green levels. The inner arm retains a
broad shadow. No mesh, skeleton or material edits were required.
See the [original](../../.build/survivor-anatomy/20261222T112158467482Z/review.json)
and [final](../../.build/survivor-anatomy/20261222T112935859727Z/review.json)
manifests. Both full-size sheets use 2,418 × 1,422 pixels with stronger
WebP compression on the final pair.

Append `--anatomy-axilla --anatomy-ridge --anatomy-rim` to the
[grey upper body command](#grey-upper-body), optionally with `--proof`.
Check [available space](../../docs/DEVELOPMENT_RETENTION.md#anatomy-study-allowance)
before repeating. The [final run](../../reports/checks/20261222T112935859727Z/console.log)
replayed each light setup twice at 802 × 708 in the same viewport,
with eight warm-up frames and 24 measured frames per pass.

| Rear shadow | Viewport CPU ms | GPU ms | Draws | Primitives |
|---|---:|---:|---:|---:|
| Off, original key shadow | 4.50 / 4.51 | 33.87 / 18.87 | 96 | 3,884,112 |
| On, key shadow off | 4.47 / 4.46 | 14.97 / 15.01 | 96 | 3,884,112 |

Each pass retained zero static bytes and added zero net objects.
Static memory peaked at 176,975,536 bytes. Peak private commit,
working set and dedicated GPU use were 1,521,451,008, 892,473,344 and
393,572,352 bytes respectively. All five pose checks passed. The
interactive grey studio previously had no shadow source and now uses
one. The paired measurements cover the capture setup only. Check
interactive cost, transient allocations and GPU variability separately.
Keep this study uncommitted and out of normal play.

### Relaxed rear armpit

**Local fitting studio, 2026-12-22. Visual review pending.** In
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
select **7**, **R** and **L** and turn toward the back. Compare the top
row in T-pose with the bottom row at rest. The cameras, lights and
contact shading match the [inner fold study](#inner-armpit-fold).

| Close-up | Before | Revised |
|---|---|---|
| Left, 122°, 139°, 174° | [Back](../../.build/survivor-anatomy/20261222T105038936062Z/inner-back.webp) | [Back](../../.build/survivor-anatomy/20261222T112158467482Z/inner-back.webp) |
| Right, 32°, −4°, −35° | [Front](../../.build/survivor-anatomy/20261222T105038936062Z/inner-front.webp) | [Front](../../.build/survivor-anatomy/20261222T112158467482Z/inner-front.webp) |

The relaxed upper arm had an extra lip where the triceps met the
back fold. The lowered pose now eases the triceps away from the ribs
and tapers the correction smoothly to zero before the last affected
ring. The raised surface is unchanged. The largest turn between
neighbouring faces in the sampled band dropped from 34.3° to 21.2°
on the left and from 34.5° to 21.2° on the right. All five poses
passed the mesh checks.

At 139° the mean peak contrast of the highlight against the brighter
of its two neighbours 5 mm away dropped from 44.9 to 17.8 green levels
in the full-size WebP images. At 122° a rim still catches light.
The [first adjustment](../../reports/checks/20261222T111925115624Z/console.log)
left a 29° turn. A [wider crease](../../reports/checks/20261222T112007443257Z/console.log)
reduced that angle but increased glare. The [next trial](../../reports/checks/20261222T112046615240Z/console.log)
flattened the rear separation to 3 mm. The final shape preserves
4 mm at 1,380 mm height. Review the fold in motion before fitting sleeves.

Append `--anatomy-axilla --anatomy-ridge` to the [grey upper body command](#grey-upper-body).
Add `--proof` for small previews. Check [storage](../../docs/DEVELOPMENT_RETENTION.md#anatomy-study-allowance)
before repeating. The [original](../../.build/survivor-anatomy/20261222T105038936062Z/review.json)
and [revised](../../.build/survivor-anatomy/20261222T112158467482Z/review.json)
manifests record the input, source and image hashes.

| Private desktop run | Build ms | 600 poses, million cycles | 48 frames, viewport CPU ms | 48 frames, GPU ms |
|---|---:|---:|---:|---:|
| [Control sheets](../../reports/checks/20261222T105038936062Z/console.log) | 530.58 | 24.25 / 24.35 | 8.60 / 8.85 | 87.08 / 88.97 |
| [Control preview 1](../../reports/checks/20261222T111805978586Z/console.log) | 518.60 | 26.81 / 25.05 | 8.36 / 8.95 | 40.93 / 83.88 |
| [Control preview 2](../../reports/checks/20261222T111842973589Z/console.log) | 530.11 | 24.34 / 25.41 | 16.31 / 18.22 | 31.45 / 68.07 |
| [Final preview](../../reports/checks/20261222T112122193900Z/console.log) | 526.28 | 24.25 / 24.12 | 8.40 / 8.56 | 25.43 / 57.31 |
| [Final sheets](../../reports/checks/20261222T112158467482Z/console.log) | 501.96 | 33.72 / 23.49 | 8.69 / 8.39 | 25.34 / 65.18 |

Each 640 × 640 pass alternated poses and used 144 draws and 7,766,976
primitives, retained 160 static bytes and added zero net objects.
The 40,442 vertices and 80,880 triangles are unchanged. For the full
sheets, construction used 965,200 and 966,616 static bytes, with peaks
of 166,283,172 and 166,596,632 bytes. Peak private commit / working
set / dedicated GPU bytes went from 1,235,849,216 / 835,964,928 /
393,572,352 to 1,237,250,048 / 837,574,656 / 393,572,352. The high
first pose pass, variable GPU time and unmeasured transient allocations
need further investigation. Keep this grey studio mesh uncommitted
and outside normal play.

### Inner armpit fold

**Local fitting studio, 2026-12-22. Visual review pending.** In
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
press **7** for the underarm, **T** for the top row, **R** for the bottom
row and **L** to change sides. Turn with the left and right arrows.
The neutral grey study has its own contact shading. Switching to the
dressed figure restores its environment. Neither change reaches gameplay.

| Close-up | Before | Revised |
|---|---|---|
| Right, 32°, −4°, −35° | [Front](../../.build/survivor-anatomy/20261222T104610098997Z/inner-front.webp) | [Front](../../.build/survivor-anatomy/20261222T105038936062Z/inner-front.webp) |
| Left, 122°, 139°, 174° | [Back](../../.build/survivor-anatomy/20261222T104610098997Z/inner-back.webp) | [Back](../../.build/survivor-anatomy/20261222T105038936062Z/inner-back.webp) |

The lowered arm now meets a shallower hollow with a softer corner at
the back fold. The rear depth sample at 1,360 mm height and 160 mm
from the midline rose from 29 to 39 mm. The [first pass](../../reports/checks/20261222T104707015298Z/console.log)
also flattened the front fold in T-pose too far. Restoring the raised
shape kept the 10.8 mm height difference. Both sides passed contour
checks and all five poses passed the mesh checks.

[Reshaping alone](../../reports/checks/20261222T104739518698Z/console.log) left a dark patch.
At 139° relaxed, 8,569 of 86,436 pixels in the central 10 cm square
were below 72 in the 8-bit green channel before compression. The revised
mesh still had 8,490 with the same wide ambient occlusion. Reducing
the radius from 107 to 38 mm, intensity from 3 to 1.6 and light influence
from 0.8 to 0.25 brought that count to zero. At 32° the revised mesh
had 4,054 such pixels with the wide setting and zero with the shorter
radius. Mean levels with the new setting matched the rounded values
with occlusion off at both angles. The recess still casts a visible
shadow. Inspect the remaining narrow ridge in motion before fitting sleeves.

Append `--anatomy-axilla` to the [grey upper body command](#grey-upper-body).
Add `--proof` for previews. Check [storage](../../docs/DEVELOPMENT_RETENTION.md#anatomy-study-allowance)
before repeating. The [original](../../.build/survivor-anatomy/20261222T104610098997Z/review.json)
and [revised](../../.build/survivor-anatomy/20261222T105038936062Z/review.json)
manifests record the sources, input and image hashes.

| Private desktop run | Build ms | 600 poses, million cycles | 48 frames, viewport CPU ms | 48 frames, GPU ms |
|---|---:|---:|---:|---:|
| [Control sheets](../../reports/checks/20261222T104610098997Z/console.log) | 530.63 | 24.35 / 24.29 | 9.86 / 9.20 | 90.58 / 100.40 |
| [Final sheets](../../reports/checks/20261222T105038936062Z/console.log) | 530.58 | 24.25 / 24.35 | 8.60 / 8.85 | 87.08 / 88.97 |

Each 640 × 640 pass alternated the same poses and used 144 draws and
7,766,976 primitives, retained 160 static bytes and added zero net
objects. Build memory went from 959,840 to 965,200 bytes. Static peaks
were 166,185,796 and 166,283,172 bytes. Peak private commit / working
set / dedicated GPU bytes were 1,239,072,768 / 842,178,560 / 393,572,352
before and 1,235,849,216 / 835,964,928 / 393,572,352 after. Timing
preceded the capture lighting and shadow diagnostics. Keep the study
uncommitted and out of play pending transient allocation traces and
repeated timings with both shading settings active in separate passes.

### Deltoid and triceps

**Local fitting studio, 2026-12-22. Visual review pending.** Compare
the same shoulder and arm in neutral grey. Upper rows show T-pose and
lower rows show relaxed standing. The second sheet uses a closer crop
and a higher light. Each pair uses identical framing and lighting.

| View | Before | Revised |
|---|---|---|
| Right shoulder at 90°, 127° and 165° | [Original](../../.build/survivor-anatomy/20261222T104209629936Z/rear-shoulder.webp) | [Revised](../../.build/survivor-anatomy/20261222T104333750229Z/rear-shoulder.webp) |
| Left arm at 103°, 139° and 174° | [Original](../../.build/survivor-anatomy/20261222T104209629936Z/triceps.webp) | [Revised](../../.build/survivor-anatomy/20261222T104333750229Z/triceps.webp) |

The back of the deltoid now tapers diagonally over the outer triceps.
The long head starts closer to the armpit and the outer head peaks
farther down the arm. Press **D** in the [studio](../../addons/addon_character_calibration/anatomy/studio.tscn)
and rotate past 90° to inspect the join. The dark area in the relaxed
139° view led to the [inner fold comparison](#inner-armpit-fold).
The [original](../../.build/survivor-anatomy/20261222T104209629936Z/review.json)
and [revised](../../.build/survivor-anatomy/20261222T104333750229Z/review.json) manifests
record the rig, mesh, camera script and image hashes.

At 55° behind the outer arm, the measured rise from the saddle at
100–120 mm to the lateral triceps at 160 mm increased from 1.8 to
3.7 mm in T-pose and from 4.1 to 6.5 mm on the relaxed right arm.
Both arms passed the rise and slope guards at five positions. The
previous outer profile, rear fold and mesh integrity checks also passed.
These limits track this sculpt. They do not establish anatomical norms.

Append `--anatomy-deltoid --anatomy-triceps` to the [grey upper body command](#grey-upper-body).
Add `--proof` for small previews. Check [available space](../../docs/DEVELOPMENT_RETENTION.md#anatomy-study-allowance)
before repeating. Existing reports now leave less than one 96 KiB reservation.

| Private desktop run | Build ms | 600 poses, million cycles | 48 frames, viewport CPU ms | 48 frames, GPU ms |
|---|---:|---:|---:|---:|
| [Control preview](../../reports/checks/20261222T104132920858Z/console.log) | 507 | 24.07 / 22.71 | 8.95 / 8.85 | 109.37 / 83.94 |
| [Control sheets](../../reports/checks/20261222T104209629936Z/console.log) | 508 | 24.25 / 23.67 | 9.06 / 10.32 | 84.70 / 105.70 |
| [First sculpt](../../reports/checks/20261222T104255119891Z/console.log) | 683 | 24.90 / 24.97 | 11.31 / 8.69 | 151.56 / 70.86 |
| [Final sheets](../../reports/checks/20261222T104333750229Z/console.log) | 501 | 23.45 / 24.20 | 10.45 / 9.29 | 70.29 / 111.18 |

All passes used 144 draws and 7,766,976 primitives, retained 160 bytes
and added zero net objects. For the matched full sheets, construction
used 954,212 and 959,840 static bytes. Static peaks reached 165,829,943
and 165,880,571 bytes. Peak private commit / working set / dedicated GPU
bytes were 1,514,467,328 / 851,193,856 / 661,975,040 before and
1,518,231,552 / 849,883,136 / 661,975,040 after. Keep the revision
uncommitted and out of play pending allocation tracing, repeatable
GPU measurements and checks during arm swings and deeper flexion.

### Shoulder to upper arm

**Local fitting studio, 2026-12-22. Visual review pending.** Open
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
with F6 and press **D**. **T** and **R** match the top and bottom rows
of the [shoulder views](../../.build/survivor-anatomy/20261222T103726381348Z/shoulder.webp).
Compare the [previous profile](../../.build/survivor-anatomy/20261222T103357461899Z/shoulder.webp)
at the same angles. The [outer arm close-ups](../../.build/survivor-anatomy/20261222T103726381348Z/outer-arm.webp)
use a more oblique light. Turning toward the arm with the arrows raises
the camera in T-pose to keep the forearm clear of the deltoid.

The shoulder now has a broader middle and separate front and rear
borders tapering to a narrower attachment on the upper arm. The
[first pass](../../.build/survivor-anatomy/20261222T103504107665Z/shoulder.webp)
left a deep diagonal groove. [Widening the transition](../../.build/survivor-anatomy/20261222T103610981802Z/shoulder.webp)
and tuning the two borders softened it. In relaxed standing the right
outer profile at 60 / 100 / 160 mm along the upper arm changed from
58.0 / 49.2 / 43.5 mm to 61.4 / 53.3 / 41.6 mm from the bone axis.
These are model regression samples. Both sides passed the taper and
slope checks in five poses. The rear fold check still passes, and no
collapsed faces or sharp reversals were found in the tested region.

The [manifest](../../.build/survivor-anatomy/20261222T103726381348Z/review.json) records
the sources and both sheets. Append `--anatomy-deltoid` to the
[grey upper body command](#grey-upper-body), optionally with `--proof`,
subject to [available study space](../../docs/DEVELOPMENT_RETENTION.md#anatomy-study-allowance).

| Private desktop run | Build ms | 600 poses, million cycles | 48 frames, viewport CPU ms | 48 frames, GPU ms |
|---|---:|---:|---:|---:|
| [Control](../../reports/checks/20261222T103357461899Z/console.log) | 489 | 25.60 / 25.71 | 8.51 / 8.34 | 25.66 / 66.50 |
| [Final preview](../../reports/checks/20261222T103658834305Z/console.log) | 513 | 34.37 / 26.43 | 9.07 / 8.72 | 25.30 / 50.52 |
| [Full sheets](../../reports/checks/20261222T103726381348Z/console.log) | 507 | 35.50 / 24.55 | 8.55 / 8.39 | 25.32 / 52.98 |

Two passes per run used the same 144 draws and 7,766,976 primitives
each, retained 160 bytes and added zero net objects. Build memory
rose from 945,290 to 954,288 static bytes. Static peaks reached
165,524,307 and 165,606,207 bytes in the original and revised previews.
Peak private commit / working set / dedicated GPU bytes went from
1,218,437,120 / 823,496,704 / 393,543,680 to
1,228,951,552 / 821,944,320 / 393,543,680. Full sheets raised these
to 1,522,249,728 / 859,684,864 / 661,975,040. Keep this study
uncommitted and out of gameplay. Investigate higher first-pass cycles
and construction cost with repeated matched trials and allocation
tracing. Check the transition during arm swings and under a fitted
sleeve before using the study on the playable character.

### Posterior axillary fold

**Local fitting studio, 2026-12-22. Visual review pending.** Compare
the [original rear fold](../../.build/survivor-anatomy/20261222T102605402071Z/rear-fold.webp)
and [original arm](../../.build/survivor-anatomy/20261222T102605402071Z/arm-planes.webp)
previews with the [revised fold](../../.build/survivor-anatomy/20261222T102815088162Z/rear-fold.webp)
and [revised arm](../../.build/survivor-anatomy/20261222T102815088162Z/arm-planes.webp).
Top rows show the T-pose and bottom rows show relaxed standing. The
[manifest](../../.build/survivor-anatomy/20261222T102815088162Z/review.json) records image
and source hashes. Use **7** or **8**, then **L**, in the
[studio](../../addons/addon_character_calibration/anatomy/studio.tscn)
and turn with the arrows. No gameplay or clothing change.

The back fold now slopes from the flank towards the shoulder. The inner
triceps draws closer to it as the arm lowers. Small changes in depth
follow the deltoid insertion, upper arm and forearm muscles. For the
relaxed left side at 1.38 m, the rear depth in three adjacent 10 mm
columns changed from 61 / 59 / 58 mm to 68 / 51 / 58 mm. This gives
the previous broad pocket a distinct crease. Keep the 124° and 148°
views for review of the remaining bright edge under the arm.

The [first adjustment](../../reports/checks/20261222T102706747471Z/console.log) produced
four abrupt transitions in the relaxed pose. Easing compression and
widening the crease resolved them. The revised preview and final check
passed the bilateral arm profiles and all five pose samples. The final
check also tests the depth difference on either side of the crease.
Use the [grey upper body command](#grey-upper-body) with
`--anatomy-rear` and optionally `--proof`, subject to
[available space](../../docs/DEVELOPMENT_RETENTION.md#anatomy-study-allowance).

| Private desktop run | Build ms | 600 poses, million cycles | 48 frames, viewport CPU ms | 48 frames, GPU ms |
|---|---:|---:|---:|---:|
| [Control](../../reports/checks/20261222T102605402071Z/console.log) | 491 | 24.44 / 24.85 | 9.01 / 9.35 | 25.25 / 50.78 |
| [Revised preview](../../reports/checks/20261222T102738346138Z/console.log) | 659 | 25.79 / 23.17 | 8.87 / 8.94 | 75.03 / 59.88 |
| [Final](../../reports/checks/20261222T102815088162Z/console.log) | 499 | 23.60 / 24.60 | 8.71 / 9.42 | 25.26 / 47.24 |

Two passes per mesh used 144 draws and 7,766,976 primitives per pass.
Each retained 160 bytes and zero net objects. Build memory increased
from 930,818 to 945,290 static bytes. Static peak went from 165,213,664
to 165,241,848 bytes. Peak private commit / working set / dedicated GPU
bytes were 1,217,314,816 / 813,617,152 / 393,535,488 for the control
and 1,218,793,472 / 822,693,888 / 393,568,256 for the final run.
Keep this uncommitted in the studio pending a matched allocation trace,
repeatable construction and GPU timings, and checks for self-intersection
during larger arm movements and clothing fit.

### Upper arm and abdomen

**Local fitting studio, 2026-12-22. Visual review pending.** In
[studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
use **7** for the [axillary folds](../../.build/survivor-anatomy/20261222T102246210138Z/underarms.webp),
**8** for [biceps and triceps](../../.build/survivor-anatomy/20261222T102246210138Z/upper-arms.webp),
**9** for the [elbow](../../.build/survivor-anatomy/20261222T102246210138Z/elbows.webp)
and **0** for the [abdomen](../../.build/survivor-anatomy/20261222T102246210138Z/abdomen.webp).
**T** and **R** match the upper and lower rows. Each sheet shows three
angles. The [manifest](../../.build/survivor-anatomy/20261222T102246210138Z/review.json)
identifies the grey mesh, rig, camera script and all four WebPs.

The raised and lowered cages now shape the two folds around an axillary
hollow. The biceps and triceps taper at different points, with an angled
elbow crease, offset epicondyles and a rounded tip above the ulna.
The abdominal wall has staggered grooves and softer obliques. The mesh
retains 40,442 vertices and 80,880 triangles. On both sides in T-pose,
the sampled hollow rises 11.5 mm above the front fold and the biceps
projects 27.2 mm farther forward than the tendon. These measurements
serve as regression checks for this particular model.
No triangle collapsed in the five sampled poses and no adjacent normals
diverged over 60° in the arm and torso test region, now extending to
0.99 m to cover the navel. The rear fold is still quite round with arms
down. Review the armpit in motion and test deeper elbow flexion and
clearance against clothing before adopting this shape in the yard.

Append `--anatomy-contours` to the [grey upper body command](#grey-upper-body).
Add `--proof` for the smaller sheets. Check [space](../../docs/DEVELOPMENT_RETENTION.md#anatomy-study-allowance)
before repeating. All measurements used isolated desktops. Timings
precede sheet lighting and capture, with the same two poses at 640 × 640.

| Run | Build ms | 600 poses, million cycles | 48 frames, viewport CPU ms | 48 frames, GPU ms |
|---|---:|---:|---:|---:|
| [Original preview A](../../reports/checks/20261222T101719861832Z/console.log) | 446 | 24.01 / 23.96 | 9.08 / 8.90 | 68.08 / 54.88 |
| [Original preview B](../../reports/checks/20261222T101746560987Z/console.log) | 460 | 24.49 / 25.56 | 13.30 / 14.32 | 55.75 / 56.53 |
| [Revised preview](../../reports/checks/20261222T102216468691Z/console.log) | 493 | 24.62 / 26.59 | 8.88 / 8.29 | 25.25 / 115.34 |
| [Full sheets](../../reports/checks/20261222T102246210138Z/console.log) | 471 | 25.89 / 23.73 | 12.07 / 15.44 | 25.56 / 65.76 |

Each pass used 144 draws and 7,766,976 primitives, retained 160 bytes
and added zero net objects. Build memory increased from 895,555 to
930,818 static bytes. Static peaks rose from 164,470,893 to 164,995,032
bytes in the previews. Process peaks (private commit / working set /
dedicated GPU bytes) were 1,229,758,464 / 822,992,896 / 393,543,680 for B,
1,246,216,192 / 854,650,880 / 393,543,680 for the revised preview and
1,758,507,008 / 855,195,648 / 662,011,904 for the larger final capture.
The Windows root store read failed during A. B and the two final checks
passed. The intermediate [parse failure](../../reports/checks/20261222T101916558164Z/console.log)
was fixed before the [first](../../reports/checks/20261222T101949071898Z/console.log)
and [second](../../reports/checks/20261222T102109995173Z/console.log) lighting reviews.
Keep this studio-only revision uncommitted. Construction cost increased,
GPU timings vary and transient allocation counts remain unknown. Repeat
with allocation tracing and matched gameplay tests before promotion.

### Grey upper body

**Local studio study, 2026-12-22. Visual approval and performance review pending.**
Run [studio.tscn](../../addons/addon_character_calibration/anatomy/studio.tscn)
with F6. Select **5** for the [torso](../../.build/survivor-anatomy/20261222T101248025342Z/torso.webp),
**6** for the [shoulders](../../.build/survivor-anatomy/20261222T101248025342Z/shoulders.webp)
or **7** for the [underarm view](../../.build/survivor-anatomy/20261222T101248025342Z/axilla.webp).
Compare **T** for [extended arms](../../.build/survivor-anatomy/20261222T101248025342Z/extended.webp)
and **R** for [relaxed standing](../../.build/survivor-anatomy/20261222T101248025342Z/lowered.webp).
Use **L** to switch sides and the arrows to turn and blend. **1** restores
the previous dressed figure. Neither the yard nor the playable survivor
uses the grey torso. The head and lower body are intentionally omitted.

The [new control mesh](../../addons/addon_character_calibration/anatomy/upper_body.gd)
shares edges from the rib cage across the clavicle and both axillary
folds to the deltoid. The arm is continuous through the elbow to a
welded wrist. Only the hands and a short wrist margin come from the old
geometry. The existing skeleton drives the mesh with a pose correction
fitted to the raised and lowered arms. Inspect the remaining shallow
underarm hollow and the elbow in motion before fitting clothing.

The [manifest](../../.build/survivor-anatomy/20261222T101248025342Z/review.json) records
the two scripts, input and image hashes. The study has one neutral
surface with 40,442 vertices and 80,880 triangles. The edge check
found paired opposite winding and the expected Euler characteristic.
At 0, 25, 50, 75 and 100 percent there were no collapsed triangles
or adjacent faces turning over 60 degrees in the sampled torso and arm
region. These tests do not rule out self-intersections or assess gait.

From the project directory, subject to [available study space](../../docs/DEVELOPMENT_RETENTION.md#anatomy-study-allowance),
append `--control-only` for two passes of the clothed reference,
or `--proof` for compact inspection sheets.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 140 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --anatomy-review --anatomy-upper
```

| Private desktop run | 600 poses, million cycles | 48 frames, viewport CPU ms | 48 frames, GPU ms | Draws / primitives |
|---|---:|---:|---:|---:|
| [Clothed control](../../reports/checks/20261222T095426762609Z/console.log) | 26.61 / 25.07 | 12.15 / 11.18 | 23.93 / 50.33 | 1,200 / 3,922,560 |
| [Grey study](../../reports/checks/20261222T101248025342Z/console.log) | 23.32 / 25.83 | 18.31 / 11.97 | 25.33 / 49.07 | 144 / 7,766,976 |

Both alternate the same two poses at 640 × 640. Each pass retained
160 bytes with zero net new objects. The upper mesh took 426 ms and
895,555 static bytes to construct once. Engine static peaks were
163,199,080 and 164,311,161 bytes. Process peak private commit, working
set and dedicated GPU bytes were 1,236,324,352 / 842,547,200 / 411,336,704
and 1,574,023,168 / 925,818,880 / 662,044,672 respectively. Only the
second run captured full sheets. The outputs and process conditions
differ and transient allocations are untraced. Keep the study uncommitted
and outside normal play. Recheck construction, triangle cost, frame
variance, allocations and integrated play with matched outputs before use.

Keep the failed portrait framing check `20261222T095815356145Z` and
test type error `20261222T100011979073Z`. The [preview](../../reports/checks/20261222T100422577635Z/console.log)
passed. The final private desktop run returned code 0 with five sheets
and zero calibration failures. The launcher flagged the Windows root
certificate store read error at startup. Rerun under the usual protected
environment with store access before recording a clean overall pass.

### Underarms and finger bases

**Local fitting study, 2026-12-22. Visual review pending.** Compare
the [sleeves before](../../.build/survivor-anatomy/20261222T094401389022Z/underarms.webp)
and [after](../../.build/survivor-anatomy/20261222T094951046100Z/underarms.webp)
and the [hands before](../../.build/survivor-anatomy/20261222T094401389022Z/knuckles.webp)
and [after](../../.build/survivor-anatomy/20261222T094951046100Z/knuckles.webp).
The top row is T-pose and the lower row is relaxed. The later crops
are wider to include the shoulder and fingertips. The
[manifest](../../.build/survivor-anatomy/20261222T094951046100Z/review.json)
records hashes of the [rig](../../addons/addon_character_calibration/anatomy/human.gd),
unchanged study library and both full-size renders.

The earlier sleeve caught high on the vest. The revised inner panel
has more cloth behind the arm and stays attached to the clavicle
longer. Seven sampled vertices on each inner sleeve drop an average
of 10.1 mm left and 5.3 mm right when the arms come down. The slight
lean of the torso is included in these character-space measurements.
The old webbing moved rigidly with the hand. The knuckle pivots now
sit 11–13 mm behind the visible roots. Shared skin follows the palm
and both neighboring fingers. Across 29 samples per hand the webbing
bends 2.23 mm towards the palm at rest. The fingertip span narrows
from 67 to 48 mm. The mesh retains 57 bones, 20,627 vertices and
11 surfaces, with 8,659 vertices blending across joints.

Reproduce from the project directory subject to [available study space](../../docs/DEVELOPMENT_RETENTION.md#anatomy-study-allowance).
Add `--proof` for smaller sheets. Both modes time the same alternating
poses and 640 × 640 viewport before capture.

```powershell
py -3 -B tools/run_godot_check.py character_calibration --isolated-render --timeout 140 --require "CALIBRATION failures=0" -- --yard-review --survivor --t-pose --study-survivor --anatomy-review --anatomy-joints
```

| Private desktop run | 600 pose changes, million thread cycles | 48 frames, viewport CPU ms | 48 frames, viewport GPU ms |
|---|---:|---:|---:|
| [Previous rig](../../reports/checks/20261222T094401389022Z/console.log) | 24.44 / 27.48 | 12.76 / 16.34 | 24.01 / 24.13 |
| [Revised rig](../../reports/checks/20261222T094951046100Z/console.log) | 23.81 / 23.63 | 10.22 / 10.17 | 23.92 / 79.37 |

Both runs passed. Each pass counted 1,200 draws, 3,922,560 primitives,
160 retained bytes and no net new objects. Thread time was too coarse
at 15,625 µs before and zero after. Construction samples were 100.1
and 104.4 ms with 1,202,386 and 1,209,450 static bytes respectively.
Static peaks were 162,586,695 and 163,170,784 bytes. Process peaks for
private commit, working set and dedicated GPU memory were
1,268,412,416 / 843,694,080 / 411,336,704 bytes before and
1,552,482,304 / 866,934,784 / 679,755,776 bytes after. Those peaks
include different capture sizes. Transient allocations remain untraced.

The [first adjustment](../../.build/survivor-anatomy/20261222T094600198374Z/underarms.webp)
left a V-shaped dip, followed by a [smaller notch](../../.build/survivor-anatomy/20261222T094726303453Z/underarms.webp).
The [last proof](../../reports/checks/20261222T094908701626Z/console.log)
verified both bends before reframing the thumbs. Preserve these controls
through review. Check the small crease between index and middle fingers
and the rear armhole in motion, including a full grip. Repeat paired GPU
and allocation checks with identical output sizes before promotion.
Keep this uncommitted in the studio and study yard. The playable
survivor and H01 remain unchanged.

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
player-built ladders. Flight, firearms and multiplayer prediction
still require Original. Tools and supplies are available in the
[local world action trial](#world-hand-actions). Review prompts before
any wider rollout. User review of feel and the particular staircase
remains open. See [the player guide](../../docs/PLAYER_VIEWS.md).
