# Fingers intersect during magazine pickup

**KORVEN and VORAN firing and magazine changes approved for authoring.**
Updated 2026-12-31. The latest standalone reloads pass sampled clearance.
KORVEN and VORAN are enabled by default with Survivor in first person.
KORVEN trigger contact and full-body motion remain open. An
earlier KORVEN grip cleared the weapon while the support thumb passed
through the index finger during pickup. Those rejected views remain below.

## First-person stride and shot feedback

### Forest Air

One `audio.korven` bank supplies the shooter and nearby players. All three
Redwood and Quarry variations include the same quiet Forest Air treatment.
The shooter keeps calibrated gain and nearby sources keep position and
−2 dB trim. The distant report, opt-out, pistol and Carbine are unchanged.
There is no extra player, live echo effect or separate sound setting.
The retired bank, source and unused comparison take are recoverable in
`f07a96a6` under the [register entry](../../docs/DEPRECATIONS.md)
`korven-split-audio`.

The [mono master](../../authoring/ranged_weapons/NOTICE.md#redwood-and-quarry)
keeps the first 30 ms of the decoded shot identical in each variation.
One shot followed by six at 10 rounds per second differs from the mono
preview by 0.04 dB RMS at the reference sliders. The loudest overlap among
192 legal seven-round orders was −0.85 dBFS at [44.1 kHz](../../reports/ranged_weapons/forest_air_7a48d2ccfad247b0a48e32faada9a486/pcm/peaks44100.json)
and −0.86 dBFS at [48 kHz](../../reports/ranged_weapons/forest_air_7a48d2ccfad247b0a48e32faada9a486/pcm/peaks48000.json).
Full sliders add 0.455 dB. These peaks exclude other sounds.

The [protected publication](../../reports/checks/20270101T190654614239Z/run.json)
and [headless check](../../reports/checks/20270101T190723726084Z/run.json)
used the committed Woodcraft inputs. All ten affected checks passed. The read-only [rifle](../../reports/checks/20270101T180408592359Z/run.json)
and [pistol](../../reports/checks/20270101T180527937855Z/run.json)
checks each passed 94 assertions. Both reported whole-game RAM warnings
at 4.36 GiB. The [first ownership test](../../reports/checks/20270101T181047671155Z/console.log)
compared a live array with metadata reopened from disk. The
[corrected test](../../reports/checks/20270101T191053454772Z/console.log) compares
the two live routes and all three stream identities. Listening on two
machines and on the player's audio hardware remains open.

The [two unchanged 300-shot runs](../../reports/ranged_weapons/forest_air_c5658e15d767416f8f9712507e4b8d98/base0/console.log)
on the split implementation used 416.8 and [434.8 million cycles](../../reports/ranged_weapons/forest_air_c5658e15d767416f8f9712507e4b8d98/base1/console.log).
In [matched runs](../../reports/ranged_weapons/forest_air_5f609f27fd2345abb2337463aa2c1ea4/alternatingDry0/console.log),
the shared bank saved [28,592 ready bytes](../../reports/ranged_weapons/forest_air_5f609f27fd2345abb2337463aa2c1ea4/alternatingWet1/console.log)
and 336 peak bytes on both workloads. Per 300 shots, local growth stayed
at 225,468 bytes and four objects. Alternating 30-shot magazines changed
growth from 238,624 to 237,796 bytes and kept five objects. There were
no drops or immediate repeats. An earlier run overlapped a trader check
and was excluded. Whole-magazine timing varied widely, including
[local outliers](../../reports/ranged_weapons/forest_air_d95fd617ca544bdb877a7c2bd1293cce/console.log).

The [short paired replay](../../reports/ranged_weapons/forest_air_7b2bd3a809bc4d63a1b34fa752dba047/console.log)
alternated order every 12 shots, seeded each pair with 993 plus the
pair number and decoded the entire stream. Each comparison played
100 pairs per route twice after two unchanged comparisons. Both sides
decoded 33,536,515 frames per run. Thread cycles changed by −1.84% for
the shooter and +0.87% for nearby playback. Unchanged pairs differed by
0.97–3.08%. The coarse CPU timer changed by +1.28% and −7.58% within
unchanged variation. No drops or added rendering work. The sound change
is offline and the per-shot code is unchanged.

### Redwood and Quarry, 1 January 2027

Historical comparison for `f07a96a6`. Forest Air supersedes the split bank.

The maintainer selected Redwood's crack and body with Quarry's deeper
impact. The [single shot](../../authoring/ranged_weapons/NOTICE.md#redwood-and-quarry)
keeps the previous calibrated gain. Only the local player uses the
`audio.korven.local` bank. Nearby multiplayer shots retain the original
`audio.korven` bank, with a separate variation history. The distant cue,
fallback, VORAN, Carbine, buses, controls, animation and timing are unchanged.

The [first compressed mix](../../reports/ranged_weapons/redwood_c40048e0a7fb4134bd13eb65441419e7/pcm/peaks44100.json)
left too little room at maximum volume. Softening the tail and reducing
the peak put the loudest of 192 valid seven-shot orders at ten shots
per second at -1.50 dBFS at [44.1 kHz](../../reports/ranged_weapons/redwood_76faf2e6b8c74fe5a398d7261560cb78/pcm/peaks44100.json)
and -1.48 dBFS at [48 kHz](../../reports/ranged_weapons/redwood_76faf2e6b8c74fe5a398d7261560cb78/pcm/peaks48000.json)
before the sliders. Full sliders add 0.455 dB. This checks rifle-only peaks.
At 37% Weapons and 80% Effects, the [14-shot Godot range recording](../../reports/ranged_weapons/redwood_10181e517e734eec9bca29eff2abcaad/console.log)
measured -14.63 dBFS RMS per channel. Rendering the same variant order
from the master measured -14.57. The first 50 ms below 140 Hz measured
-9.8 dBFS in the decoded reference shot, compared with -12.7 for Redwood
and -9.5 for Quarry. No gain adjustment was applied to the recordings.

Replay `stillwood --headless -- --korven-cost --lab-exclusive-runtime`
with the protected runner. On `9e4e43e6`, the [two](../../reports/ranged_weapons/snap_a7aa8ffcf698470f9e92d0a5f1f83b35/0/console.log)
[baselines](../../reports/ranged_weapons/snap_a7aa8ffcf698470f9e92d0a5f1f83b35/1/console.log)
used 283.18 and 282.71 million thread cycles. The [paired bank replays](../../reports/ranged_weapons/redwood_76faf2e6b8c74fe5a398d7261560cb78/0/console.log)
used the same volume settings in both builds. Old runs 0, 3 and 4
took 280.0, 273.5 and 365.9 million cycles, [new runs](../../reports/ranged_weapons/redwood_76faf2e6b8c74fe5a398d7261560cb78/1/console.log)
1, 2 and 5 took 296.3, 273.5 and 349.8 million. The 15.625 ms resolution
CPU timer averaged 114.58 and 135.42 ms per 300 shots respectively.
Every run decoded 8,355,075 frames with no drops or immediate repeats.
Growth stayed at 225,444 bytes and four objects. Keeping both banks
increased ready memory by 32,076 bytes and three objects. Peak test
memory went from 110,122,801 to 110,124,565 bytes. No rendering work
changed. The maintainer accepted these costs for separate reports.

The [specialist bake](../../reports/ranged_weapons/redwood_053eb9d1a8e14e09bccadf95c11ad871/console.log)
retains the trial's three encoded waveforms. The saved resources differed
only in four generated subresource IDs. A concurrent change to Bracken House
prevented a clean publication from the workspace. The [isolated publication](../../reports/checks/20270101T163459100540Z/run.json)
and [headless check](../../reports/checks/20270101T163532760589Z/run.json)
verified the 14 assets and their 14 products against the committed building.
An [early audio check](../../reports/checks/20270101T161908928860Z/console.log)
failed to parse because the bank assertion was duplicated in a pickaxe test.
The [corrected check](../../reports/checks/20270101T162156932206Z/console.log)
keeps the assertion in the rifle test and passed all 2,734 checks.

All ten affected protected probes passed in the isolated index, including
[weapon motion](../../reports/checks/20270101T164903842003Z/run.json)
and [Stillwood](../../reports/checks/20270101T165047854050Z/run.json).
The read-only Last World checks passed 94 assertions each for the
[rifle](../../reports/checks/20270101T170512791776Z/run.json) and
[pistol](../../reports/checks/20270101T170630148425Z/run.json).
The runner reported whole-game RAM warnings at 4.33 and 4.35 GiB.
In a [saved-world replay](../../reports/ranged_weapons/redwood_9d0d949adeff43c09c99b4b23045d829/console.log),
14 accepted shots produced 14 local reports at 37% Weapons and 80% Effects.
All three voices played without immediate repeats. The 44.1 kHz master
capture had 208,896 stereo frames, zero discarded frames, a peak of 0.842
and -14.83 dBFS RMS. This includes the world mix and the quiet intervals.
These checks use Godot's internal mix with the Dummy driver. Listening on
the player's hardware and two-machine listening remain manual checks.

The maintainer rejected an audible repeated shot. The separate listening
studies with diffuse reflections are outside the game. Forest Air later passed the burst and cost checks above.

### Local Timber Heavy level, 1 January 2027

The maintainer requested the original preview's impact for their own
KORVEN without changing other sounds. The [previous range take](../../reports/ranged_weapons/korven_arm_313982bcfa5c4e6885b7d77495491153/console.log)
measured -30.83 dBFS RMS. The preview measured -18.3 dBFS. The bank was
correct. At 37% Weapons and 80% Effects, the -2 dB voice reached the
master at -12.57 dB relative to the source. Local KORVEN now uses
+10.5 dB at those positions, for -0.074 dB after both buses. The
[new range take](../../reports/ranged_weapons/korven_level_a0b611036d5d44aa91eb0920006f04c6/console.log)
measured -18.33 dBFS RMS with a -1.07 dBFS peak across 14 rounds.
Both used the same Godot mixer and shot sequence without normalization.
The range take is listening evidence only. Another Godot process was active.

The [loaded-world recording](../../reports/ranged_weapons/korven_level_e6d497298fba431eba2da20fca5e9338/console.log)
used the combat host and the saved slider positions. All 14 accepted
shots used Timber Heavy at +10.5 dB. The 44.1 kHz master captured
212,992 stereo frames with no losses, -18.68 dBFS RMS and a peak
of -1.55 dBFS. The [saved-world check](../../reports/checks/20270101T135312658361Z/run.json)
checks the first shot and its route as well as the save digest.
Physical playback and remote listening still need hands-on review.

Above the reference level the local shot retains 5% of further dB
increases. The adjustment includes active tails. Lower levels retain
the normal slider response. At ten shots per second all 192 seven-round
orders without adjacent repeats peaked at or below -1.34 dBFS at
[44.1 kHz](../../reports/ranged_weapons/korven_level_14f7e275afac43dcbcc04b264cc9748f/peaks44100.json)
and -1.24 dBFS at
[48 kHz](../../reports/ranged_weapons/korven_level_14f7e275afac43dcbcc04b264cc9748f/peaks48000.json)
before gain. Full sliders add 0.455 dB. This checks rifle-only overlap
at a fixed cadence. Other simultaneous sounds can still add to the mix.
The [control checks](../../reports/ranged_weapons/korven_level_e5ea56ef0f1c4869a5f8230919a93a51/controls/console.log)
cover both mutes, live levels, spatial shots, opt-out, VORAN and Carbine.
No shared bus setting, routing, bank, camera or firing timing changed.

Replay `stillwood --headless -- --korven-cost --lab-exclusive-runtime`
through the protected runner. The [first](../../reports/checks/20270101T133409560762Z/run.json)
and [second](../../reports/checks/20270101T133450933589Z/run.json) baseline
runs on `259ca090` used 411 and 312 million thread cycles. With both
sliders explicitly set to defaults on an isolated runtime, the
[old](../../reports/ranged_weapons/korven_level_e5ea56ef0f1c4869a5f8230919a93a51/0/console.log)
and [new](../../reports/ranged_weapons/korven_level_e5ea56ef0f1c4869a5f8230919a93a51/1/console.log)
runs used 294 and 283 million cycles. Reversing the order gave
[307](../../reports/ranged_weapons/korven_level_e5ea56ef0f1c4869a5f8230919a93a51/2/console.log)
and [345](../../reports/ranged_weapons/korven_level_e5ea56ef0f1c4869a5f8230919a93a51/3/console.log)
million. Both pairs took 125 and 109.375 ms respectively, with 15.625 ms
timer resolution. Each decoded 8,355,075 frames from 300 starts with no
drops or repeats. Growth stayed at 225,444 bytes and four objects.
Peak memory went from 110,096,987 to 110,104,885 bytes. The maintainer
accepted the 7.7 KiB increase. No GPU work changed.

### KORVEN wrist and mix, 1 January 2027

The maintainer reported that the forearm moved with the rifle and the
Last World sound differed from the preview. The [first](../../reports/checks/20270101T131715617386Z/run.json)
and [second](../../reports/checks/20270101T131819832407Z/run.json)
replays of `8053c977` passed the previous checks. The fixed camera and
stock travel were correct. The fire take pulled the hip forearms into the
aimed hold and left little wrist flex when already looking down the sights.

With the [old pair](../../reports/ranged_weapons/korven_arm_75de4932bdb54a8389bcdea151f043a5/old/console.log)
the support wrist moved back 29.27 mm at 33 ms and the end of the forearm
moved back 43.38 mm. The [updated pair](../../reports/ranged_weapons/korven_arm_75de4932bdb54a8389bcdea151f043a5/trial/console.log)
kept the wrist travel and reduced forearm travel to 8.64 mm. Both forearms
bend about their wrist joints relative to the current hold. The firing arm
bends less. The palms, trigger keys and rifle trajectory stay on their original
anchors. The [initial test](../../reports/ranged_weapons/korven_arm_0b865131b1724d37a231fb980432fbdd/trial/console.log)
compared different lateral impulses between rates. Remounting before each
sequence removed that difference without changing the 0.1 mm tolerance.
The corrected test failed 39 assertions on the old pair and passed at
30, 60 and 120 Hz on the updated pair.

The unbent Survivor construction passed `py -3 -B authoring/lab_survivor/check_hands.py`.
The [support hand](../../reports/ranged_weapons/korven_arm_c8e5893e448947e1bc89829a159b919b/Support.jpg)
and [firing hand](../../reports/ranged_weapons/korven_arm_c8e5893e448947e1bc89829a159b919b/Primary.jpg)
show both faces, both edges and fingertips in wrist space at frames 0, 1, 3,
7, 15 and 45. Compare with [support on the rifle](../../reports/ranged_weapons/korven_arm_c8e5893e448947e1bc89829a159b919b/SupportHeld.jpg)
and [trigger side](../../reports/ranged_weapons/korven_arm_c8e5893e448947e1bc89829a159b919b/PrimaryHeld.jpg).
The existing index gap remains. This change uses the published skin and
animation. It adds no asset or alternate grip.

The [six-shot saved-world capture](../../reports/ranged_weapons/korven_arm_fbf949d1dbb649e8955dac05b4ef8b16/console.log)
observed `gun/korven` on Weapons at −2 dB per voice. Weapons was 37%,
sending to Effects at 80%, for −12.57 dB total before other sounds.
The [fourteen-shot replay](../../reports/ranged_weapons/korven_arm_90dfe8ad04cd4ca094a0f78cfe22c999/console.log)
used the same three Timber Heavy voices. The earlier preview normalized
the decoded samples separately. Its mean level was −18.3 dBFS.
[Godot's range recording](../../reports/ranged_weapons/korven_arm_313982bcfa5c4e6885b7d77495491153/console.log)
used the game mixer and measured −30.8 dBFS. The world master measured
−31.1 dBFS. The diagnostic used an isolated audio driver and read the
volume preferences without saving them. Hardware latency, manual feel
and remote listening remain separate checks.

The original 6,000-update runs took 46.85 and 43.52 ms, GPU 0.99 and
1.61 ms/frame. Compare [initial flex](../../reports/ranged_weapons/korven_arm_ce17febbe52d4301a48bb19100bff3ed/cost.json),
[a slower second trial](../../reports/ranged_weapons/korven_arm_ba6066e1cdc447759a7a9b3b235ad6aa/cost.json)
and [six final pairs](../../reports/ranged_weapons/korven_arm_ac71331c06274822b11a4fc42deaa449/cost.json).
Each final pair ran 18,000 updates with 300 shots per rig and another
300 rendered frames per rig, reversing viewport order. Each rendered
1,698 draws and 10,208,796 primitives. Live object growth stayed zero,
with 480 bytes peak heap growth on the first pass and 192 thereafter.
The combined peak was 218,276,251 bytes. Mean update time went from
183.685 to 184.648 ms, or 0.053 microseconds more per update. Mean CPU
cycles went from 1.669 to 1.676 billion. Mean GPU time went from 1.031
to 1.052 ms/frame with individual deltas from −0.141 to +0.140 ms.
Submission fell from 0.102 to 0.101 ms/frame. The shared frame p95
ranged from 16.85 to 17.07 ms and p99 from 16.92 to 17.69 ms. Worst
was 23.92 ms with a slowest rolling 60-frame average of 16.70 ms and
138–153 late frames per 300. These timings do not qualify world stability.
The maintainer accepted the small increases for wrist flex. Standalone
test peaks were about 16 KiB higher initially and 18.5 KiB higher on
the matched-pattern repeat with identical tests. The full staged process
peaked at 217,058,937 bytes, about 41 KiB above the original replay
including the added assertions. Its timing loop still grew by 4,456 bytes.

The [staged motion replay](../../reports/checks/20270101T133031040677Z/run.json)
includes the wrist test and a stationary world target. The
[saved-world run](../../reports/checks/20270101T132851908469Z/run.json)
passed 94 checks, including the first accepted shot on the live mixer,
with a 4.31 GiB RAM warning. Compare [hip hold](../../reports/checks/20270101T132851908469Z/idle.jpg)
and [firing down the sights](../../reports/checks/20270101T132851908469Z/fire.jpg).
Use the [protected motion and world checks](../../addons/addon_clyoan_weapons/README.md#reproduction).
In Last World use Survivor and the Clyoan rifle, compare single shots
and bursts in both stances and release before reloading. Check the
wrist return with a fixed background and listen at the same levels.

### KORVEN fixed camera, 1 January 2027

The maintainer rejected the moving background and the way the hand rose
with the barrel in `27cca710`. They wanted the hand to come toward the
player with a little lift. The earlier [shoulder and sound](#korven-shoulder-and-sound-1-january-2027)
version pitched the whole assembly around the butt and tied the rendered
camera to the same curve. Checking the Camera3D node missed the override.

The [original replay](../../reports/checks/20270101T123039289123Z/run.json)
and [repeat](../../reports/checks/20270101T123141965491Z/run.json) passed
the old envelope. They took 45.0 and 40.0 ms per 6,000 KORVEN updates and
1.98 and 2.63 ms of GPU time per frame. The [new checks on that same rifle](../../reports/checks/20270101T123954468839Z/console.log)
failed 11 assertions. An unlit world target moved 12.54 pixels at 1080p.
The old test required 23–45 pixels of hip rise in a 450-pixel view.
The new requirement is 6–12 pixels with 33–40 mm of rearward travel.
At 30, 60 and 120 Hz the support wrist must travel at least four times as
far back as up by 33 ms and be higher but less far back at 67 ms.
Keep VORAN's limits and the existing bolt, denial, recovery and burst checks.

The fast stroke now loads the stock before the slower shoulder compression
and muzzle rise peak. The fitted wrist anchors, bolt and trigger keys stay
in place on the rifle. There is no render-camera callback. In the
[hip burst](../../reports/ranged_weapons/korven_stock_ac5a3a38054e44e783ede81fabfaa087/console.log)
the support wrist moved 37.2 mm back and 11.5 mm up at their respective
peaks. Compare [28.3 and 24.1 mm before](../../reports/ranged_weapons/korven_stock_6d4f45c668474be2a892abaf05b75bbf/console.log).
The wrist samples use eye space before lens scaling. The screen
check measures an independent target in both axes while firing from
the hip and through the sights.

[First six pairs](../../reports/ranged_weapons/korven_stock_a0c24548244b48d0bcee54bc07e621eb/cost.json)
and [reversed six](../../reports/ranged_weapons/korven_stock_bfa9cc030b994eb99afbcdebe4f009f2/cost.json)
used the same fixed input as the [previous profile](#korven-shoulder-and-sound-1-january-2027).
Each rig ran 18,000 updates with 300 shots per pair and rendered another
300 frames at 1920 × 1080. Each drew 1,698 batches and 10,208,796 primitives.
KORVEN update time fell in all 12 pairs, averaging 159.01 to 152.10 ms.
Mean thread cycles fell from 1.418 to 1.389 billion. Both had zero object
growth, 480 bytes peak heap growth on the first pass and 192 thereafter.
The two-view process peaked at 217,086,551 bytes in both runs.

GPU time averaged 1.400 vs 1.354 ms per frame. Pairs ranged from 0.407 ms
faster to 0.172 ms slower. Submission averaged 0.087 vs 0.088 ms. Which
view drew first dominated submission time, reversing the sign on every swap.
The balanced runs show no consistent GPU penalty. They cannot resolve small
differences or qualify whole-game frame stability. The shared frame p95
ranged from 16.76 to 17.08 ms, p99 from 16.86 to 20.02 ms, the worst was
25.22 ms and the slowest rolling 60-frame average was 16.71 ms. Between
137 and 149 of 300 intervals exceeded 16.667 ms.

The [staged replay](../../reports/checks/20270101T124255373994Z/run.json)
measured 36.82 mm of rearward travel, 9.28 px of rise and zero target drift.
Compare the [resting grip](../../reports/checks/20270101T124255373994Z/8_143.jpg)
to the [second firing frame](../../reports/checks/20270101T124255373994Z/8_145.jpg).
The ten-round sighted burst peaked at 2.33 degrees in the presentation
transform with no position jump. The sight error was below 0.05 mm by
350 ms. The revised test on the old and new implementations reported
215,857,610 and 215,835,796 bytes peak, with identical 4,456-byte heap
growth during the timing loop. Separate runs ranged from 40.0 to 61.7 ms
on the old view, with 51.1 ms on the new view. Use the paired run for cost.

The [saved-world replay](../../reports/checks/20270101T124204646612Z/run.json)
passed 88 checks with a 4.47 GiB RAM warning. Compare the [aimed view](../../reports/checks/20270101T124204646612Z/aim.jpg)
and [firing view](../../reports/checks/20270101T124204646612Z/fire.jpg)
from the same saved location. The game used an in-memory inventory and
skipped saving. [Stillwood](../../reports/checks/20270101T124348460701Z/run.json)
passed 2,658 checks, including the Timber Heavy variations and live fallback.

Reproduce the [motion and saved-world checks](../../addons/addon_clyoan_weapons/README.md#reproduction).
In first person with Survivor and Clyoan weapons, aim at a fixed landmark,
tap once and then hold for ten rounds at the hip and through the sights.
Check the hand's path and the stationary background. Subjective feel and
the existing two-machine listening review remain open.

### KORVEN shoulder and sound, 1 January 2027

The maintainer selected the third range comparison, Timber Heavy and a
restrained shoulder response. They also reported a stutter through bursts.
At `79668f85` the [ten-round replay](#korven-automatic-fire-1-january-2027)
held position continuously but restarted velocity at each shot. For the
stock at rest, `3.1 t exp(-38 t)` moves 27.4 mm in the first 60 Hz frame.
The automatic cue uses one recording. Its peak is 37 ms into the source
WAV. The [first clean playback control](../../reports/checks/20270101T115816075830Z/run.json)
repeated that recording on 299 of 299 transitions. An earlier unpaced
[diagnostic](../../reports/checks/20270101T115636624853Z/run.json)
exited before the mixer drained. The test now waits between magazines.

Keep the shot ray, FOV, original gear, item 8, ammunition, reload and
network authority unchanged. Compare hip and sighted motion at 30, 60 and
120 Hz, reject a second impulse on blocked actions and restore the eye on
unmount. Check nearby spatial and local fire, far reports, preference
changes, mute, VORAN and the carbine. The saved-world check covers aim,
automatic fire, reload and camera changes. Remote listening on two real
machines and the maintainer's subjective review remain separate.

The new translation and pitch each use a quadratic impulse with exponential
decay. A new shot inherits both the value and the slope of the earlier
motion. The bolt, hands, trigger and muzzle stay on the original shot clock.
The rendered view follows part of the rise, with less motion through the
sights. The foreground pair follows the view once, including when a separate
viewport draws the arms. The physics camera, input, ballistics and FOV do
not receive the view rotation.

The [first](../../reports/checks/20270101T120648063074Z/run.json) and
[second](../../reports/checks/20270101T120757653824Z/run.json) unmodified
replays took 48.2 and 49.6 ms per 6,000 KORVEN updates. The
[first trial](../../reports/checks/20270101T120949283381Z/run.json)
took 62.0 ms and loaded an unnecessary mesh dependency. The
[revised pass](../../reports/checks/20270101T121328704176Z/run.json)
uses the actual arm layer, samples the weapon once on the next animation
tick and writes one root transform. It took 42.5 ms. On the first aimed
frame setback went from 20.3 to 10.0 mm. Ten-round rise peaked at 3.53
degrees and the muzzle did not jump at confirmation. At 30, 60 and 120 Hz
the change in slope across a 0.2 ms sample on either side of confirmation
was 0.034 in the combined metres/radians test. The sight returned to
within 0.001 mm.

Separate runs had large GPU clock shifts, including the
[sequential](../../reports/ranged_weapons/korven_feedback_8478bca1d03143019e1325098e612b4a/cost.json)
and [reverse](../../reports/ranged_weapons/korven_feedback_9b19fe894ef945828bd93d8204c34871/cost.json)
tests. Use the [simultaneous comparison](../../reports/ranged_weapons/korven_feedback_efde3bd0eeec4eb498538967638cc0c6/cost.json)
for cost. It renders two 1920 by 1080 viewports in one process, alternating
update order and reversing the views in the middle pass. Each version
processed 18,000 updates with 300 shots per pass. The 300 rendered frames
per version had 1,698 draws and 10,208,796 primitives each. Live object
growth was zero and each pair had identical memory growth.

| Pass | Baseline / revised update CPU (ms) | GPU (ms/frame) | Render submission (ms/frame) |
| --- | --- | --- | --- |
| 1 | 133.36 / 137.64 | 1.953 / 1.627 | 0.127 / 0.048 |
| 2 | 245.85 / 254.61 | 1.210 / 1.267 | 0.083 / 0.164 |
| 3 | 246.80 / 253.77 | 1.186 / 1.202 | 0.161 / 0.080 |

The shared frame intervals are in the same receipt. Across these three
two-view passes p95 was 19.33–19.86 ms, p99 was 21.33–22.56 ms, worst
was 28.5 ms and the slowest rolling 60-frame average was 16.99 ms.
144, 146 and 157 of 300 intervals exceeded 16.667 ms. The two-view
harness does not qualify whole-game frame stability.

The mixer keeps three prebuilt QOA variations in a separate 25,479-byte
published bank. Compare [baseline one](../../reports/checks/20270101T115816075830Z/run.json)
and [two](../../reports/checks/20270101T120026793904Z/run.json) with
[Timber one](../../reports/checks/20270101T121203175120Z/run.json) and
[two](../../reports/checks/20270101T121349854467Z/run.json). Each starts and
decodes 300 full voices. Decoded frames fell from 9,387,900 to 8,355,075
because the alternate tails fade earlier. Thread cycles went from
364–376 million to 300–331 million. There were no drops and adjacent
repeats fell from 299 to zero. Heap growth after draining fell from
259,236 to 225,444 bytes with four objects in either case.

The maintainer accepted the measured increases on 2027-01-01. The paired
motion update added 0.24–0.49 microseconds per tick. The largest paired
GPU increase was 0.057 ms per frame. The standalone motion and audio checks
peaked about 57 KiB and 171 KiB higher respectively, including test code.
The [saved-world KORVEN run](../../reports/checks/20270101T121846815718Z/run.json)
passed 88 checks with a 4.46 GiB RAM warning. Compare
[aim](../../reports/checks/20270101T121846815718Z/aim.jpg) with
[the second firing frame](../../reports/checks/20270101T121846815718Z/fire.jpg).
The [VORAN control](../../reports/checks/20270101T121939877802Z/run.json)
passed 93 checks with a 4.48 GiB RAM warning. Both used a read-only local
world with an in-memory inventory. The staged [motion replay](../../reports/checks/20270101T122134312179Z/run.json)
and [mixer check](../../reports/checks/20270101T122307472526Z/run.json)
passed with the new defaults.

Reproduce from TerraForest using the [weapon checks](../../addons/addon_clyoan_weapons/README.md#reproduction)
and the published asset verification. For the mixer use
`py -3 -B tools/run_godot_check.py stillwood --headless --require RIFLE_COST -- --korven-cost --lab-exclusive-runtime`.
The historical comparison used `79668f85` as the original view script.

### KORVEN automatic fire, 1 January 2027

The first version at `66c0a9d8` made the pistol feel right but
the rifle looked awkward. Its four-shot clip already moved the whole
rifle. Starting a second kick on top of it changed the muzzle position
twice at the same instant and sampled the full burst's return even
after a tap. The [view](../../addons/addon_clyoan_weapons/weapon_view.gd)
now takes the bolt, trigger and hand keys from the clip and applies a
single translation and rotation around the K20 stock. Backward movement
peaks before muzzle rise. Each round picks up the remaining displacement
from the preceding shot. The shot ray and camera stay fixed.

The [replay](../../tests/clyoan_motion.gd) checks a tap and ten aimed shots,
including the repeated fourth cycle. At each trigger event it compares
the muzzle immediately before and after acceptance, without advancing
time. These are fitted-view measurements after lens scaling.

| Measurement | [Previous](../../reports/checks/20270101T111533334610Z/run.json) | [Revised](../../reports/checks/20270101T111829516973Z/run.json) |
| --- | ---: | ---: |
| Largest instant jump | 17.75 mm | 0 mm |
| Peak aimed pitch, single shot | 4.43° | 2.54° |
| Peak aimed pitch, ten rounds | 6.81° | 3.22° |
| Sight offset from 367 ms after release | 6.55 mm | <0.001 mm |
| Hip setback, four rounds | 26.8 mm | 29.9 mm |
| Hip muzzle rise at 450 px height | 29.6 px | 25.9 px |

An [earlier tune](../../reports/checks/20270101T111447789280Z/run.json)
eliminated the jump but fell short of the existing hip rise check at
22.75 px. VORAN kept its previous stroke. Neither weapon changed stride.

[Paired](../../reports/checks/20270101T111923177288Z/run.json) and
[repeat](../../reports/checks/20270101T112000783311Z/run.json) comparisons
against `66c0a9d8` alternated update order for 18,000 ticks with 300
confirmed rounds. CPU totals went from 131.45 to 127.89 ms and 134.13
to 129.69 ms. GPU times went from 4.051 to 4.108 ms and 3.894 to
3.921 ms per frame. The same 300 rendered frames used 1,698 draws,
10,208,796 primitives and no extra live objects. Memory growth during
the fixed replay stayed at 4,456 bytes.

Across the whole motion change, the [pre-motion](../../reports/checks/20270101T112423681380Z/run.json)
and [revised](../../reports/checks/20270101T112459365787Z/run.json)
runs of the same harness measured static peaks of 215,605,381 and
215,627,897 bytes. The 22,516-byte difference stays within the approved
22 KiB. Compared to the pre-motion rifle at `9024bda1`,
[paired](../../reports/checks/20270101T112535462943Z/run.json) and
[repeat](../../reports/checks/20270101T112608643587Z/run.json) CPU totals
fell from 177.61 to 128.53 ms and 186.57 to 135.56 ms. GPU differences
were −0.028 and +0.017 ms per frame, within the accepted motion cost.
Use these interleaved pairs to compare rendering. Absolute timings
between sessions vary with GPU clock speed.

[KORVEN in the saved world](../../reports/checks/20270101T112149392635Z/run.json)
and [VORAN](../../reports/checks/20270101T112037494302Z/run.json) passed
89 and 94 checks respectively, including reload, camera switching and
save integrity. Whole-world RAM warnings were 4.30 and 4.44 GiB.
The [aimed rifle shot](../../reports/checks/20270101T112149392635Z/fire.jpg)
shows the post inside the rear sight as the stock moves back. The
[aim frame](../../reports/checks/20270101T112149392635Z/aim.jpg) shows
the same view before firing.

### Initial carry and recoil comparison at `66c0a9d8`

The reported stiff carry reproduced on both weapons. While Survivor
walked, the fitted hands had zero lateral travel. Only breathing moved
the pair. The existing bolt and slide clips moved the muzzle, but the
supporting arms barely moved back. The [fitted view](../../addons/addon_clyoan_weapons/weapon_view.gd)
now reads the body's footfall and crouch blend. It moves the entire
pair, so the fingers and the flash stay on their original sockets. Each
accepted shot pushes the hands back, then eases them into position.
Aim fades out stride and reduces that extra impulse by 55%.

The [protected replay](../../tests/clyoan_motion.gd) steps through a walk,
a run, a stop, hip fire, moving aim and recovery. Each column below is
measured in the same 300 frames at 60 Hz. Rise is the projected muzzle's
peak displacement at a 450-pixel image height. Rifle fire includes four
rounds at 10 Hz. The pistol fires once at the hip.

| Fitted pair | Lateral walk span | Lateral run span | Hip setback | Muzzle rise |
| --- | ---: | ---: | ---: | ---: |
| KORVEN before | 0 mm | 0 mm | 14.3 mm | 19.2 px |
| KORVEN with stride | 16.7 mm | 38.3 mm | 26.8 mm | 29.6 px |
| VORAN before | 0 mm | 0 mm | 17.8 mm | 11.8 px |
| VORAN with stride | 19.8 mm | 45.4 mm | 27.9 mm | 20.9 px |

Both sight lines recovered within 0.01 mm of centre after the authored
take. The rifle still has its 44-frame recovery. The first test sampled
the last five frames too early. The replay logs both the moving recovery
and the subsequent hold. It also checks denied fire
during draw and reload, a remount and the same shot at 30, 60 and 120 Hz.
The measured memory growth during replay stayed at 4,456 and 4,440 bytes with
zero extra live objects. The maintainer accepted up to 22 KiB of extra
peak memory for the motion code on 1 January 2027.

The first carry implementation improved rifle cost but spent an extra
1.0–1.1 µs per pistol update. An intermediate version still added
0.7 µs. The final implementation holds the manual player at the hip
while the root moves and skips the extra transform once the sights settle.
The comparison alternated update order with the original view from
`9024bda1` on each tick, sharing the same body sample and flash seed.
After four warm cycles each view ran 60 cycles of 300 updates, including
300 rifle rounds and 120 pistol rounds. The rendering comparison alternated
which view was drawn first at each step of the same 300-frame replay.

The [original replay](../../reports/checks/20270101T103402688249Z/run.json)
and [repeat](../../reports/checks/20270101T103425164098Z/run.json)
ran before the [final protected check](../../reports/checks/20270101T104952723456Z/run.json).
It produced the same 1,698 and 2,184 draws, 10,208,796 and 5,307,768
primitives. Static peak rose from 213,970,759 to 213,991,547 bytes,
including the check's receipt arguments. Timings are local to the
RTX 4050 Laptop GPU. Standalone GPU times moved with clock speed.
Use the paired runs below for the comparison.

| Local receipt | Pair | CPU total before → after | GPU ms/frame before → after |
| --- | --- | ---: | ---: |
| [First](../../reports/checks/20270101T103914957468Z/run.json) | KORVEN | 223.57 → 166.89 ms | 1.786 → 1.836 |
| Same | VORAN | 112.91 → 102.32 ms | 1.867 → 1.888 |
| [Reversed draw order](../../reports/checks/20270101T104404545167Z/run.json) | KORVEN | 231.21 → 170.97 ms | 1.600 → 1.673 |
| Same | VORAN | 122.76 → 111.50 ms | 1.571 → 1.602 |
| [Repeat](../../reports/checks/20270101T105301620200Z/run.json) | KORVEN | 199.82 → 146.72 ms | 2.700 → 2.709 |
| Same | VORAN | 113.26 → 103.08 ms | 1.906 → 1.956 |

The maintainer accepted the paired GPU cost for this motion on
1 January 2027. Across the completed comparisons the mean increases
were 0.044 ms for KORVEN and 0.034 ms for VORAN per frame. The final
pistol sample reached 0.051 ms above its baseline. Attempts interrupted
by concurrent edits to the Survivor display and trader tests are excluded. This change
covers the local fitted view only. It leaves the existing open grip
and full-body issues above for a separate review.

[Saved-world VORAN](../../reports/checks/20270101T105047789140Z/run.json)
and [KORVEN](../../reports/checks/20270101T105158166931Z/run.json) passed
93 and 88 checks with unchanged save digests. The pistol and rifle runs reported
whole-world RAM warnings at 4.47 and 4.35 GiB respectively. These are separate from the isolated pair's memory measurement.

| VORAN during a confirmed shot | KORVEN during a confirmed shot |
| --- | --- |
| [Aimed pistol and muzzle pulse](../../reports/checks/20270101T105047789140Z/fire.jpg) | [Rifle burst with iron sights](../../reports/checks/20270101T105158166931Z/fire.jpg) |

Reproduce with the [protected launcher commands](../../addons/addon_clyoan_weapons/README.md#reproduction).
For an older view use the same test with `--measure` after the argument
separator. That mode records the baseline only. It cannot satisfy the
motion contract. Archived receipts can be inspected with the
[retention procedures](../../docs/DEVELOPMENT_RETENTION.md).

## Equipment switching

The saved-world replay uses the ordinary belt, camera and meshes. Each
selection runs for 24 frames with timing from four frames before the input.
The local Survivor uses one fitted view per carried Clyoan weapon.
[The attachment cache](../../addons/player_runtime/presentation_cache.gd)
parks inactive instances with processing disabled. The character owns the
instances. Dropping the last copy releases the view. Duplicate stacks share
one instance. Tools and supplies still use the existing HeldItem node,
catalog meshes and pickup art. The belt updates changed highlights and names
on a selection. Inventory changes still run a full refresh.

The multiplayer presenter uses the same cache for its three weapon bodies
and two separate magazines. It retains a single clock and the actor's hands.
A new avatar builds a mechanism on first use and reuses it thereafter.
The game still controls draw time, attack gates, ammunition and reloads.

For a new mesh-only item, register its art with the existing catalog or
pickup model provider. Register a fitted scene in the weapon selector when
it needs its own moving parts. Keep the instance on its actor and use
`mount` and `unmount` to reset transient state and bind the camera. Avoid
adding loaders to the input handler. An item acquired after loading can
still take time to appear while its scene is prepared.

Run from TerraForest with a read-only Hidden_Haven fixture containing
both firearms, pickaxe, hatchet and assembly tool on the belt.

```powershell
py -3 -B authoring/ranged_weapons/check_game.py switch --isolated-render --korven
py -3 -B authoring/ranged_weapons/check_game.py switch-depth --isolated-render --korven
py -3 -B authoring/ranged_weapons/check_game.py switch-catalog --isolated-render
py -3 -B authoring/ranged_weapons/check_game.py actions --isolated-render
py -3 -B authoring/ranged_weapons/check_game.py actions --isolated-render --korven
py -3 -B authoring/survivor_controls/check.py player-cues
py -3 -B authoring/survivor_controls/check.py player-firearms --isolated-render
```

### Switch frame stalls

The [first detailed trace](../../reports/voran_game/20261231T080440009337Z/switch.csv.gz)
found 18.06 ms of an 18.76 ms equip in the status message call. In the
[first depth trace](../../reports/korven_game/20261231T081121917271Z/switch.csv.gz)
the same call took 14.53 of 15.45 ms, with a label update under 0.021 ms.
The mount had finished before this delay.
[Shadow](../../reports/voran_game/20261231T080709255985Z/switch.csv.gz)
and [depth](../../reports/korven_game/20261231T081320651354Z/switch.csv.gz)
repeats confirm the recurring cost also exists without the large spikes.

The world still timestamps, bounds and redacts its messages on the caller.
One sleeping worker per world prints those lines in order. It drains on
exit. A full 64-entry queue waits for room. If the worker cannot start,
output stays synchronous. Other action channels retain their immediate
logging, so interleaving between channels can change. No new log file or
per-frame callback is involved.

With just that change, the total time inside the message path for 43
selections fell to [2.50 ms in depth](../../reports/korven_game/20261231T081444363790Z/switch.csv.gz)
and [2.63 ms with detailed shadows](../../reports/voran_game/20261231T081542712850Z/switch.csv.gz).
A [repeat with another process present](../../reports/voran_game/20261231T081652076576Z/run.json)
was excluded. An [isolated reselect test](../../reports/korven_game/20261231T081838644076Z/phases.csv.gz)
found extra work even with unchanged geometry. Normal belt changes had
synchronized the construction controls twice. The final path refreshes them
once on mode transitions and skips them between ordinary items. Reward
delivery uses the native revision getter, saving one 32-slot snapshot per
selection. The optional custom belt registered no icon draws in this fixture.

Use the saved-world commands above. The switch replays now write gzip CSV
and check that the 44 in-game hints including the initial hatchet appear
in the log once each in order. The extra probes run separately.

```powershell
py -3 -B authoring/ranged_weapons/check_game.py switch-phases --isolated-render
py -3 -B authoring/ranged_weapons/check_game.py runtime_action_log
```

With a fixed read-only save, each run covers 43 selections and 1,032 frames.
Timing is in milliseconds. Message time is part of the selection total.

| Replay | Message time | Total selection | Median selection | Worst selection | Median switch frame | Worst switch frame |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control [Shadows 1](../../reports/voran_game/20261231T080440009337Z/switch.csv.gz) | 122.35 | 170.27 | 2.87 | 18.76 | 21.42 | 38.38 |
| Control [Shadows 2](../../reports/voran_game/20261231T080709255985Z/switch.csv.gz) | 56.51 | 102.77 | 2.29 | 3.75 | 20.17 | 27.57 |
| Control [Depth 1](../../reports/korven_game/20261231T081121917271Z/switch.csv.gz) | 80.34 | 122.54 | 2.56 | 15.45 | 20.74 | 33.18 |
| Control [Depth 2](../../reports/korven_game/20261231T081320651354Z/switch.csv.gz) | 65.57 | 106.31 | 2.42 | 4.13 | 20.82 | 27.79 |
| Final [Depth 1](../../reports/voran_game/20261231T082130302777Z/switch.csv.gz) | 3.06 | 38.32 | 0.87 | 1.42 | 19.18 | 28.62 |
| Final [Shadows 1](../../reports/voran_game/20261231T082231097672Z/switch.csv.gz) | 2.82 | 37.38 | 0.91 | 1.21 | 19.07 | 26.97 |
| Final [Depth 2](../../reports/korven_game/20261231T082345096184Z/switch.csv.gz) | 3.20 | 41.15 | 0.94 | 1.38 | 19.09 | 25.42 |
| Final [Shadows 2](../../reports/voran_game/20261231T082525809104Z/switch.csv.gz) | 2.93 | 39.73 | 0.89 | 1.43 | 18.90 | 28.87 |

These full-frame percentiles include frames with no input. The 60-frame
column gives the largest rolling mean. Late counts use 1/60 s and 1/30 s.

| Replay | p95 | p99 | Worst | 60-frame | Over 1/60 | Over 1/30 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Control Shadows 1 | 21.73 | 26.73 | 38.38 | 17.61 | 504 | 3 |
| Control Shadows 2 | 21.0 | 24.21 | 30.1 | 17.15 | 495 | 0 |
| Control Depth 1 | 21.14 | 24.15 | 33.18 | 17.82 | 493 | 0 |
| Control Depth 2 | 20.82 | 23.34 | 35.1 | 17.14 | 509 | 1 |
| Final Depth 1 | 20.67 | 24.55 | 29.14 | 18.28 | 512 | 0 |
| Final Shadows 1 | 20.55 | 22.99 | 28.14 | 16.98 | 501 | 0 |
| Final Depth 2 | 20.73 | 24.68 | 31.97 | 17.9 | 482 | 0 |
| Final Shadows 2 | 20.35 | 23.71 | 29.26 | 17.22 | 496 | 0 |

Every trace used two fitted instances, no draw or specialization pipeline
compilations and the same sequence of 44 log messages. Foreground geometry
matched the table below. Median foreground GPU time was 1.55 ms in the two
controls and 1.41–1.42 ms in the two final shadow runs. Median world GPU
time across modes was 6.42–7.25 ms before and 6.29–6.67 ms after.
Peak live objects ranged from 40,670–40,860 before and 40,604–40,772
after. Peak static memory was 1,027–1,039 MiB before and 1,028–1,042 MiB
after. Peak sampled process working sets were 2,755–2,881 MiB before and
2,783–2,915 MiB after. These include startup. There is no claim of a
GPU or memory saving.

The [catalog and ownership replay](../../reports/korven_game/20261231T082636641613Z/console.log)
passed 98 checks across nine catalog items, the bucket and pistol stack
release and reacquisition. The [queue burst test](../../reports/voran_game/20261231T082812849259Z/console.log)
passed 12 assertions. All 131 messages arrived once, in order and redacted,
across synchronous fallback, two 65-message bursts, shutdown and restart.

The slowest final switch frame was 28.87 ms. The total frame still
includes simulation, deferred scene work and drawing. The log change
addresses the measured selection stall. General frame pacing remains
open, including frames with no input. If it recurs, compare the pre-draw,
presentation and world columns at the same steps before changing rendering.

### Saved-world evidence

The detailed-shadow controls use gameplay from `0c0c71dd`, with the same timing probe
and read-only save. Before timing, advance 24 fixed steps to complete the
initial arm raise. During the replay, advance the character once per frame.
The ordered belt sequence includes two first equips, 23 further firearm
changes, six repeat selections and 12 tool selections.

[Control 1](../../reports/korven_game/20261231T073101250913Z/switch.csv) and
[control 2](../../reports/korven_game/20261231T073159621786Z/switch.csv) built
25 fitted views each. Before the final depth change, [cached 1](../../reports/korven_game/20261231T073255539595Z/switch.csv)
and [cached 2](../../reports/korven_game/20261231T073640488246Z/switch.csv) built two each.
All five items kept their final foreground primitive and draw counts.
Fitted views are tracked by instance ID. Timing uses the real HUD equip
call with a fixed 1/60 s pose step. The replay disables the zombie population
and manual input. It measures switching in a stationary world.

| Item | Primitives | Draws |
| --- | ---: | ---: |
| Pickaxe | 12,768 | 5 |
| Hatchet | 12,772 | 5 |
| Assembly tool | 12,440 | 5 |
| KORVEN | 34,028 | 5 |
| VORAN | 17,692 | 7 |

| Time in ms | Control 1 | Control 2 | Cached 1 | Cached 2 |
| --- | ---: | ---: | ---: | ---: |
| Total belt selection CPU | 587.01 | 618.26 | 107.91 | 100.53 |
| Median first firearm selection | 162.74 | 178.01 | 2.49 | 2.28 |
| Median repeated firearm change | 6.57 | 6.61 | 2.53 | 2.34 |
| Median tool selection | 6.26 | 5.77 | 2.60 | 2.12 |
| Slowest selection | 167.62 | 185.18 | 3.29 | 3.50 |
| Median full switch frame | 25.28 | 24.91 | 21.31 | 20.61 |
| Slowest full switch frame | 186.93 | 205.30 | 28.82 | 25.16 |
| Median foreground GPU | 1.48 | 1.49 | 1.50 | 1.49 |
| Median world GPU | 6.84 | 6.86 | 6.78 | 6.78 |

Static peak fell from 1,031 MiB to 1,024 MiB. Peak video memory in
the detailed shadow pass was 1,656.6 MiB before and 1,656.5–1,656.8 MiB after.
Peak live object count fell from 41,458 to 40,676. The cache shifts work
into loading and keeps carried resources resident between equips.
Time to opening the test view was 28.8–30.0 s in the controls and 34.3–34.5 s
in the two cached runs above. The whole process includes terrain restore
and does not isolate asset loading. Total process CPU time was 81.5–84.0 s
in the controls and 89.6–92.1 s in those early runs. Peak sampled working
sets were 2,739–2,748 MiB and 2,737–2,745 MiB respectively.

In a separate test the [normal depth pass](../../reports/korven_game/20261231T073356484666Z/switch.csv)
still had a 48.9 ms pistol frame and a 58.9 ms assembly frame when only the
foreground viewport was ready under the loading screen. The root viewport
had 3D disabled at that point. The final implementation awaits the usual
world rendering resume, then draws each fitted pair and uses one temporary
mesh slot to prepare the original carried tool materials.

A [second trace](../../reports/voran_game/20261231T074409388686Z/switch.csv)
still spent 31.9 ms before drawing on first VORAN use. A hidden tool
changed meshes under the fitted pair and triggered material work. Keep
that binding dirty and refresh the overrides on return to a visible tool.
An [intermediate trace](../../reports/voran_game/20261231T074537300530Z/run.json)
had a concurrent process at exit and is excluded from the timings.

[Fire and interrupted reload](../../reports/korven_game/20261231T073541780562Z/console.log),
[pistol cue order](../../reports/voran_game/20261231T073420467809Z/console.log),
[character switching](../../reports/survivor_player/20261231T073339615555Z/console.log),
[replication](../../reports/survivor_player/20261231T073451750054Z/console.log),
[view selection](../../reports/survivor_player/20261231T073805576486Z/console.log),
[universal items](../../reports/korven_game/20261231T073309979197Z/console.log),
[physical drops](../../reports/korven_game/20261231T073500007679Z/console.log)
and [G input](../../reports/korven_game/20261231T073820975097Z/console.log)
passed on the shared selection path.

### Initial cache checks

The [default depth replay](../../reports/korven_game/20261231T074850727988Z/switch.csv)
and [repeat](../../reports/voran_game/20261231T074949198266Z/switch.csv) each
passed 251 checks, including depth restoration for every tool return.
The first pistol frame took 23.04 and 20.90 ms. No new draw or specialization
pipelines were recorded. Here the world draws the hands directly, so the
separate foreground counts are zero.

| Default depth | Run 1 | Run 2 |
| --- | ---: | ---: |
| Total belt selection CPU, ms | 121.52 | 96.39 |
| Median selection, ms | 2.64 | 2.16 |
| Median full switch frame, ms | 21.71 | 20.50 |
| Slowest full switch frame, ms | 29.68 | 25.54 |
| Median world GPU, ms | 6.58 | 6.47 |
| Peak static memory, MiB | 1,024.63 | 1,024.38 |
| Peak video memory, MiB | 1,500.2 | 1,492.4 |
| Peak live objects | 40,601 | 40,579 |

The slowest selection was the third visit to the assembly tool, 9.61 ms
in the first run and 3.57 ms in the repeat. Both runs stayed below
33.33 ms across 1,032 frames each. Median settled frames were 16.61 and
16.68 ms. World opening took 30.75 and 33.02 seconds.

The [detailed shadow check](../../reports/voran_game/20261231T075548832075Z/switch.csv)
and [repeat](../../reports/korven_game/20261231T075744819643Z/switch.csv)
each passed 239 assertions. Both preserved the five draw and primitive
counts above, made two fitted instances and compiled zero new draw or
specialization pipelines. Controls recorded ten specializations. The first
check had one 41.97 ms assembly-tool frame, with 23.41 ms inside the equip
call. The repeat took at most 2.96 ms to select tools. It had 17 intervals
over 33.33 ms around steps 6–10, 13 without a selection. Across steps
6–12, median world render CPU was 10.65 ms versus 4.08 ms at the same
positions in the first check. Those frames remain in the comparison.

A [third replay](../../reports/voran_game/20261231T075931250183Z/switch.csv)
repeated the same sequence. World render CPU at steps 6–12 returned to
4.05 ms. No interval exceeded 33.33 ms. The two earlier outliers did
not recur. The cause of the broader slowdown is unresolved.

| Final detailed shadows | Run 1 | Run 2 | Run 3 |
| --- | ---: | ---: | ---: |
| Total belt selection CPU, ms | 137.87 | 120.68 | 102.16 |
| Median first firearm selection, ms | 3.21 | 2.38 | 2.88 |
| Median repeated firearm change, ms | 2.49 | 2.64 | 2.12 |
| Median tool selection, ms | 2.29 | 2.24 | 2.38 |
| Median selection, ms | 2.44 | 2.41 | 2.30 |
| Slowest selection, ms | 23.41 | 7.08 | 3.31 |
| Median full switch frame, ms | 20.33 | 21.39 | 20.46 |
| Slowest full switch frame, ms | 41.97 | 40.11 | 24.40 |
| Median foreground GPU, ms | 1.48 | 1.54 | 1.50 |
| Median world GPU, ms | 6.72 | 7.21 | 6.82 |
| Peak live objects | 40,676 | 40,676 | 40,733 |
| Peak static memory, MiB | 1,024.08 | 1,023.85 | 1,028.42 |
| Peak video memory, MiB | 1,657.5 | 1,656.5 | 1,659.1 |
| Peak process working set, MiB | 2,746 | 2,750 | 2,750 |
| Whole process CPU, s | 86.72 | 93.91 | 90.56 |
| Time to open, s | 29.98 | 30.90 | 31.59 |

Each row covers 1,032 frames. The 60-frame column is the highest mean
over any 60 consecutive frames, in ms. Late counts use 1/60 s and 1/30 s.

| Run | p95 ms | p99 ms | Worst ms | 60-frame ms | Over 1/60 | Over 1/30 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Shadow control 1 | 21.79 | 27.83 | 186.93 | 21.51 | 518 | 3 |
| Shadow control 2 | 20.12 | 25.94 | 205.30 | 22.08 | 515 | 2 |
| Depth 1 | 21.35 | 24.46 | 29.68 | 17.68 | 495 | 0 |
| Depth 2 | 19.80 | 21.12 | 26.28 | 16.89 | 511 | 0 |
| Shadow 1 | 20.13 | 21.75 | 41.97 | 17.08 | 523 | 1 |
| Shadow 2 | 28.33 | 37.35 | 46.12 | 30.31 | 574 | 17 |
| Shadow 3 | 20.45 | 22.85 | 25.27 | 16.88 | 511 | 0 |

The repeatable gain is CPU time spent selecting equipment and the
elimination of first-use scene construction for carried fitted weapons.
Whole-process CPU includes loading, preparing equipment and shutdown.
Allow for that startup cost. GPU readings vary between replays. A steady
60 FPS during every switch remains open. To investigate a recurrence,
compare the equip, pose, pre-draw and presentation columns at the same
steps and on adjacent frames without input. Repeat both camera modes
when changing presenters or their materials. Check live pickups separately
because their preparation can extend beyond the equip input.

The [catalog replay](../../reports/voran_game/20261231T075243117455Z/console.log)
passed 98 checks on two passes over the nine catalog items plus the bucket.
It used the same attachment for eight models and the same two fitted pairs.
It confirmed reuse across separate pistol stacks, release after the last
copy, reacquisition and continued ownership of the rifle. Inventory edits
were confined to the temporary session. The source save hash was unchanged.

### Multiplayer

In multiplayer the same 15 changes originally created
[15 bodies](../../reports/survivor_player/20261231T020135603982Z/console.log)
[twice](../../reports/survivor_player/20261231T071527704222Z/console.log).
The two [replays](../../reports/survivor_player/20261231T071756262326Z/console.log)
[with reuse](../../reports/survivor_player/20261231T071813525896Z/console.log)
created three. The slowest actor update took 0.48–0.50 ms versus 2.29–2.96 ms.
Total CPU time over 1,725 ticks fell from 78.8–99.4 ms to 74.1–75.0 ms.
The retained attachments added 0.15 MiB to the static high-water mark.
Three rendered actors took 1.23–1.57 ms GPU per frame in
[two](../../reports/survivor_player/20261231T071821011881Z/run.json)
[checks](../../reports/survivor_player/20261231T071835286193Z/run.json),
compared with [1.41](../../reports/survivor_player/20261231T020039479206Z/run.json)
and [2.08 ms](../../reports/survivor_player/20261231T020113702257Z/run.json).
Draw and primitive totals varied by a single two-triangle draw across
134 frames. The actor loop added no objects in either version.

### Earlier checks

A [stopped cue run](../../reports/survivor_player/20261231T020143640510Z/run.json)
had no completion marker. The [first pistol replay](../../reports/voran_game/20261231T072604871051Z/console.log)
assumed a listener expired on holster. The updated assertion requires the
exact eight events across the interrupted and successful reloads.
The [partial-lift test](../../reports/korven_game/20261231T072710194182Z/console.log)
froze the raised-hand weight at 0.275. Those tool counts cannot establish
visible geometry. The [early assembly spike](../../reports/korven_game/20261231T071953462414Z/switch.csv)
preceded reuse of the object picker.

A [detailed shadow pass](../../reports/korven_game/20261231T075405964416Z/run.json)
passed gameplay assertions but two input files changed during the run.
That sample is excluded.

## VORAN resting angle

The [unchanged pistol](../../reports/voran_game/20261231T004221953914Z/console.log)
in `b1ae5e11` pointed 3.24 m high and 0.21 m left at the rifle's 12 m
reference distance. [The camera adjustment](../../addons/addon_clyoan_weapons/weapon_view.gd)
places the pistol and both hands together. It blends back to the original
camera transform for the sights and the raised reload. The first
[assembly adjustment](../../reports/voran_game/20261231T004422711301Z/console.log)
introduced scale drift. Moving the unanimated parent preserves both the
hand tracks and the full aimed transform. Shot direction, world FOV and
spread are unchanged.

| Before, Hidden Haven | After, same view | Aimed |
| --- | --- | --- |
| [Studio angle](../../reports/voran_game/20261231T004937223446Z/before.jpg) | [Resting angle](../../reports/voran_game/20261231T004937223446Z/after.jpg) | [Aligned sights](../../reports/voran_game/20261231T005054802099Z/aim.jpg) |

The [first comparison](../../reports/voran_game/20261231T004634753831Z/console.log)
released the control before its last timing read. The [repeat](../../reports/voran_game/20261231T004756639112Z/console.log)
showed variable CPU time. The manual player now reuses a held frame
until aim, recoil, reload or slide lock changes it. The [final comparison](../../reports/voran_game/20261231T004937223446Z/console.log)
passed 6,586 checks. It ran two controls before alternating versions.
Both skeletons and their local bone poses matched for all 360 ticks.
Each pass fired three shots and reloaded once. The last seven passes
each drew 959 calls and 2,120,808 primitives across 120 foreground frames.
Over these warm passes median animation CPU went from 12.22 to 10.93 ms.
Median render CPU was 55.82 and 48.67 ms. GPU totals were 206.98 and
213.78 ms within the control range of 197.25–224.39 ms.
Scene object deltas ranged from −2 to +1 and extra static memory from
32 to 82 kB in these passes. The [process](../../reports/voran_game/20261231T004937223446Z/run.json)
peaked at 2.89 GB. Streaming contributes to the memory counters.

The [VORAN world replay](../../reports/voran_game/20261231T005054802099Z/run.json)
passed 70 checks. The largest sampled miss after draw, recoil recovery
and reload was 3.33 mm, including breathing. The [KORVEN replay](../../reports/korven_game/20261231T005139275135Z/run.json)
passed 66 checks using the same bore test. Both runs preserved the save.
From TerraForest, run `py -3 -B authoring/ranged_weapons/check_game.py world --isolated-render`
for VORAN and add `--korven` for the rifle. The screenshots are in-game
renders. Final visual approval remains with the player.

## KORVEN resting angle

The [before replay](../../reports/korven_game/20261230T234048551919Z/run.json)
of `9bc9a88f` showed the front sight high above the crosshair. The carry
offset moved the whole K20 assembly without compensating for the studio
camera pitch. The [updated replay](../../reports/korven_game/20261230T234201622516Z/run.json)
passed 66 checks in the same read-only Hidden Haven save.

| Resting pose | Iron sights |
| --- | --- |
| [Same view before and after the correction](../../reports/korven_game/20261230T234351428987Z/KORVEN-idle.jpg) | [Held aim before and after](../../reports/korven_game/20261230T234453722020Z/KORVEN-aim.jpg) |

The [camera rig](../../addons/addon_clyoan_weapons/weapon_view.gd) places
the rifle and both hands together. The barrel points toward the camera's
centre ray at 12 m. This is a visual reference distance. Projectile direction
and spread are unchanged. Fully aimed iron sights still use frame 120.
The [world check](../../authoring/ranged_weapons/play_rifle.gd) projects
the actual muzzle axis after draw, recovery and reload. The largest
deviation at 12 m was 3.6 mm including breathing. Run
`py -3 -B authoring/ranged_weapons/check_game.py world --korven --isolated-render`
from TerraForest to repeat the checks. The two sheets pair unretouched
game captures at the same scale.

[Control gates](../../reports/korven_game/20261230T233932349670Z/run.json)
and [updated gates](../../reports/korven_game/20261230T234300811761Z/run.json)
passed 28 checks each. A [same-session comparison](../../reports/korven_game/20261230T234441389629Z/console.log)
loaded the previous and current camera scripts against the same scene.
It ran two controls before alternating versions with the same six shots,
reload and seeded muzzle effects. Both wrist transforms and the local
bone poses matched on all 360 ticks. The full aimed transform matched.
Median animation CPU was 12.53 ms before and 12.51 ms after. For 120
frames, median foreground GPU was 87.41 and 82.15 ms, and rendering CPU
was 96.35 and 86.59 ms. The new framing drew one more 108-triangle part
over the pass, 704 draws and 4,088,270 primitives in total. Both final
passes ended with zero net new scene objects. Peak additional static
memory in those passes was 156,112 and 114,848 bytes respectively.
The process peaked at 2,808,885,248 bytes of working set.

## KORVEN in a saved world

With Survivor in first person, equip the Ranger assault rifle (item 8)
and carry Ranger cartridges (223). The [Clyoan addon](../../addons/addon_clyoan_weapons/README.md)
uses the iron-sight K20 grip, its moving bolt and trigger, two fitted
hands and the four-second magazine take. The shared addon switch respects
a saved opt-out. Original keeps Ranger. Changing weapon, leaving first
person or disabling the addon interrupts any unfinished reload.

The [unchanged control](../../reports/korven_game/20261230T232118214367Z/run.json)
reproduced the blocked Survivor rifle. Two Ranger passes fired six shots
each with a reload, 1,566 draws and 1,850,064 primitives in 120 frames.
The [initial bake](../../reports/korven_game/20261230T232234816880Z/run.json)
grouped 92 meshes into five rigid parts. The [first cost check](../../reports/korven_game/20261230T232406774845Z/run.json)
passed 27 checks. The [initial replay](../../reports/korven_game/20261230T232511672984Z/run.json)
passed 60 but the [hip grip](../../reports/korven_game/20261230T232511672984Z/idle.jpg)
covered the crosshair. The replay advanced the recoil clock without
advancing the muzzle pulse, leaving a [stale flash in its reload capture](../../reports/korven_game/20261230T232511672984Z/reload.jpg).
The fixed replay advances both clocks and checks that the flash expires.
The revised carry moves down and right and blends back into the authored
iron sights and magazine change. The [revised bake](../../reports/korven_game/20261230T232637977709Z/run.json)
skips fold calculations outside the palm mask. Its [replay](../../reports/korven_game/20261230T232739640032Z/run.json)
passed 61 checks.

The [matched foreground comparison](../../reports/korven_game/20261230T232647033553Z/run.json)
ran two Ranger controls, KORVEN, Ranger and KORVEN in Hidden Haven. Each
pass used 360 fixed ticks, one hip shot, five aimed shots, one reload
and 120 measured foreground frames with detailed shadows enabled.

| Per pass | Ranger | KORVEN |
| --- | ---: | ---: |
| Animation CPU, ms | 86.28–121.35 | 11.85–13.71 |
| Rendering CPU, ms | 49.44–114.25 | 92.62–136.63 |
| GPU per frame, ms | 1.341–1.375 | 1.478–1.547 |
| Draw calls | 1,566 | 829–830 |
| Primitives | 1,850,064 | 4,088,414–4,088,416 |
| Scene object delta | +3 to +100 | +50 to +64 |
| Additional peak static memory, bytes | 401,742–7,166,828 | 847,907–2,391,820 |

The sampled process working set peaked at 2,907,000,832 bytes. Scene
memory and object counts include asynchronous world work. Median GPU
time increased about 0.16 ms per foreground frame. Rendering CPU time
rose and median animation CPU time fell about 87%. On 2026-12-31 the
maintainer explicitly approved these costs for the first-person KORVEN
default. Repeat the matched test after changing the grip or materials.

The [default replay](../../reports/korven_game/20261230T232903155772Z/run.json)
passed 63 checks. With one continuous press it fired the remaining 29
rounds, loaded 30 from reserve and resumed fire. A separate real-time
hold fired six rounds. The next reload spent seven cartridges to bring
the magazine from 23 to 30. The original save digest stayed unchanged.

| Equipped | Held aim | Confirmed shot | Reload |
| --- | --- | --- | --- |
| [Hip clearance](../../reports/korven_game/20261230T232903155772Z/idle.jpg) | [Centred iron sights](../../reports/korven_game/20261230T232903155772Z/aim.jpg) | [Bolt cycle](../../reports/korven_game/20261230T232903155772Z/fire.jpg) | [Magazine approach](../../reports/korven_game/20261230T232903155772Z/reload.jpg) |

The [compatibility replay](../../reports/korven_game/20261230T233002069277Z/run.json)
passed 60 checks using the 27 player scripts listed in its receipt from
`622ffc8f`. It began on Original, selected the published Survivor and
exercised the same controls. Both versions ran in the working world on
a private desktop. No standalone export was built.

The [default cost replay](../../reports/korven_game/20261230T233002891191Z/run.json)
passed all 28 checks. Median foreground GPU time was 1.301 ms for Ranger
and 1.450 ms for KORVEN. Median animation CPU time fell from 121.23 to
11.93 ms per 360 ticks. Median rendering CPU time rose from 76.54 to
88.72 ms per 120 frames. Each KORVEN pass drew 830 calls and 4,088,416
primitives. The process peaked at 2,776,317,952 bytes of working set.

The [VORAN regression replay](../../reports/voran_game/20261230T233244785514Z/run.json)
passed 67 checks with the shared camera script and selector. Its three
live shots and refill to 15 used only PX9 ammunition.

The approved K20 primary pose still leaves the index 20.9 mm short at
discharge. Refit the primary grip and repeat the [hand clearance checks](#korven-motion)
before claiming trigger contact. Full-body motion, remote poses and the
Holo model need independent review. This delivery covers first-person
Survivor in a local saved world.

## VORAN in a saved world

The [Clyoan addon](../../addons/addon_clyoan_weapons/README.md) supplies
first-person hands and the VORAN pistol for the existing item 9. The
authoring approval below covers the fitted pair and magazine take.
The world uses the same data with the active camera and environment.

Two unmodified replays in Hidden Haven reproduced the input gate for
Survivor. [First](../../reports/voran_game/20261230T222608738287Z/run.json)
and [second](../../reports/voran_game/20261230T222710820101Z/run.json)
then switched to Original and checked three shots and one reload.
[The initial in-game run](../../reports/voran_game/20261230T223021044616Z/run.json)
completed those actions. Its whole viewport included first-use rendering
and world work. The dedicated hand pass below separates those costs.
The [first controls check](../../reports/voran_game/20261230T223145362787Z/console.log)
passed its gameplay checks but failed all four screenshot size bounds.

[First foreground comparison](../../reports/voran_game/20261230T223436921716Z/console.log)
and [rigid part batching](../../reports/voran_game/20261230T224135040016Z/console.log)
use a saved world, 360 fixed ticks, 120 measured frames, three shots and one
reload per pass. The second version groups the pistol's 31 rigid meshes
into six moving parts while retaining two skinned hands. The active
foreground pass uses the detailed-shadow setting. Scene-wide memory
includes asynchronous loading, so its deltas cannot isolate allocations
in the presentation script.

| Per run | Original PX9 | Batched VORAN |
| --- | ---: | ---: |
| Animation CPU, 360 ticks | 138.71–144.76 ms | 12.33–12.40 ms |
| Foreground GPU per frame | 1.226–1.285 ms | 1.430–1.450 ms |
| Foreground rendering CPU, 120 frames | 89.42–103.95 ms | 80.89–91.28 ms |
| Draw calls, 120 frames | 2,630–2,634 | 959 |
| Primitives, 120 frames | 2,561,688–2,561,696 | 2,120,808 |
| Scene object delta | +289–984 | +51–291 |
| Additional peak static memory in scene | 24.9–33.7 MiB | 0.83–19.3 MiB |

The whole comparison process peaked at 2,792,828,928 bytes of working
set. Before batching VORAN used 3,823 draws and 1.49–1.55 ms GPU per
frame. The remaining GPU increase against PX9 exceeds the repeated
control variation. Keep the saved switch available for comparison.
KORVEN, third-person body poses, remote animation and final visual
acceptance remain separate work.

The [original belt](../../reports/voran_game/20261230T224351660444Z/idle.jpg)
still said PX9 and the [first flash](../../reports/voran_game/20261230T224351660444Z/fire.jpg)
overexposed the rear hand. The [revised replay](../../reports/voran_game/20261230T224629864488Z/run.json)
passed 53 checks in a read-only Hidden Haven session. The scoped camera
and HUD changes preserve the PX9 inventory ID and cartridge type.

| Equipped | Held aim | Confirmed shot | Reload |
| --- | --- | --- | --- |
| [Fitted pair and belt](../../reports/voran_game/20261230T224629864488Z/idle.jpg) | [Centred sights](../../reports/voran_game/20261230T224629864488Z/aim.jpg) | [Softened hand highlight](../../reports/voran_game/20261230T224629864488Z/fire.jpg) | [Magazine approach](../../reports/voran_game/20261230T224629864488Z/reload.jpg) |

The [real-time follow-up](../../reports/voran_game/20261230T224915426022Z/run.json)
passed 57 checks. With the normal combat and animation clocks running,
a held trigger produced three accepted shots. Four rounds from reserve
topped the magazine back up to 15. The read-only save digest was unchanged.
All captures are game-rendered frames from the protected replay.

The [follow-up cost check](../../reports/voran_game/20261230T224656082029Z/run.json)
passed its 27 workload checks on the private desktop. PX9 took
135.61–136.49 ms of animation CPU and 1.200–1.216 ms GPU per frame.
VORAN took 11.96–12.05 ms and 1.419–1.432 ms respectively. On 2026-12-31
the maintainer explicitly accepted this approximately 0.22 ms per frame
GPU increase for full-detail first-person VORAN and approved enabling
it by default with Survivor. Keep explicit opt-outs and the Original
player's PX9. Repeat `gates --isolated-render` after material changes.
This exception does not extend to other weapons or camera modes.

The [default replay](../../reports/voran_game/20261230T225617093306Z/run.json)
passed 66 checks in Hidden Haven. VORAN appeared without a toggle change.
Explicit off and on settings survived a settings reload. Both the shared
Survivor and the earlier arm roots used the same fitted pair. Held fire,
aim, reload, cancellation and switching back to Original passed. The save
digest stayed unchanged. The [repeat cost comparison](../../reports/voran_game/20261230T225723598917Z/run.json)
passed 29 checks. Median foreground GPU time was 1.320 ms per frame for
PX9 and 1.547 ms for VORAN. VORAN used 12.85–12.95 ms of animation CPU
per 360 ticks, 959 draws and 2,120,808 primitives per 120 frames.

A temporary resource pack exercised the published player from `c69b6bb9`
in the working world. The [first pack](../../reports/voran_game/20261230T230231993373Z/console.log)
mixed earlier infected scripts with the newer zombie runtime and failed
to load. Keeping those scripts together and replacing only the player
scripts allowed the [published player](../../reports/voran_game/20261230T230537856314Z/run.json)
to pass 63 checks. Its [equip notice](../../reports/voran_game/20261230T230537856314Z/idle.jpg)
still said PX9 after switching from Original. The camera became current
one tick after equip. Mounting VORAN now updates a pending PX9 hint
without overwriting unrelated notices.

With a check for the equip notice, the [published player](../../reports/voran_game/20261230T230812929885Z/run.json)
passed 64 checks and the [shared Survivor](../../reports/voran_game/20261230T230817295766Z/run.json)
passed 67. Both replays fired three shots in real time, reloaded to 15
rounds and left Hidden Haven unchanged. The [published player view](../../reports/voran_game/20261230T230812929885Z/idle.jpg)
and [shared Survivor view](../../reports/voran_game/20261230T230817295766Z/idle.jpg)
show the same VORAN hint, belt slot and ammunition counter. The published
player check covered the player scripts listed in its receipt in the
same working world. A standalone export was outside this check.

[Universal drops](../../reports/voran_game/20261230T223550185051Z/console.log)
passed 1,287 checks and [physical drops](../../reports/voran_game/20261230T223731471543Z/console.log)
passed 198. [Headless G input](../../reports/voran_game/20261230T224515703803Z/console.log)
failed with mouse mode 0. [Isolated G input](../../reports/voran_game/20261230T224616940586Z/console.log)
passed all 33 checks. Run `drop_key_standard --isolated-render` for that
regression. The [first bake](../../reports/voran_game/20261230T222703044059Z/console.log)
failed to parse. The [current publisher](../../reports/voran_game/20261230T223704341167Z/run.json)
verified both clips, both magazines and a self-contained eight-mesh scene.
The authoring package and the actual gameplay test remain separate from
a release export and an attended Last World launch.

## Images

### Reload trials

**Approved for commit and push, 2026-12-31.** The two [authoring scenes](../../authoring/ranged_weapons/README.md#reload-trials)
sit beside the approved firing sequences. VORAN uses the `b196571e`
snapshot. The authoring catalog keeps the firing takes. The VORAN addon
now includes a silent copy of the reload keys with gameplay audio.
Both four-second loops show the old magazine dropping, the support hand
bringing a second magazine up from below the camera, the seating tap and
the return to the original grip. They use the existing handling sounds.

| Trial | First-person review | Paired hand inspection | Scene check |
| --- | --- | --- | --- |
| [KORVEN iron](../../authoring/ranged_weapons/KORVEN_Reload.tscn) | [Movie](../../reports/weapon_reload/20261230T220227430940Z/korven.mp4) · [16 frames](../../reports/weapon_reload/20261230T220302635433Z/sequence.jpg) | [Support](../../reports/weapon_reload/20261230T220502900266Z/support.jpg) · [Primary](../../reports/weapon_reload/20261230T220502900266Z/primary.jpg) | [Playback](../../reports/weapon_reload/20261230T220307398975Z/run.json) |
| [VORAN](../../authoring/ranged_weapons/VORAN_Reload.tscn) | [Movie](../../reports/weapon_reload/20261230T220333676570Z/voran.mp4) · [16 frames](../../reports/weapon_reload/20261230T220250043264Z/sequence.jpg) | [Support](../../reports/weapon_reload/20261230T220511262428Z/support.jpg) · [Primary](../../reports/weapon_reload/20261230T220511262428Z/primary.jpg) | [Playback](../../reports/weapon_reload/20261230T220254578504Z/run.json) |

**Contact.** [The verifier](../../authoring/ranged_weapons/verify_reload.py)
reconstructs the skinned vertices from the [rifle](../../reports/weapon_reload/20261230T220302635433Z/run.json)
and [pistol](../../reports/weapon_reload/20261230T220250043264Z/run.json)
palettes. At 241 samples per weapon including both endpoints there
were no hand crossings or cuts through the weapon or visible magazine.
Both hands cleared their own non-adjacent triangles at 16 key poses.
During frames 86–137 the closest support vertex to the inserted magazine
stayed within 0.30 mm on the rifle and 0.43 mm on the pistol.
The test checks magazine alignment at rest and seating. It does not
establish a physical grasp, continuous clearance or a working feed mechanism.

**Before gameplay integration.** On KORVEN, inspect the left wrist as it turns
under the replacement. On VORAN, the base rests on the open palm and
the fingers look loose during pickup. Review both with the full arms
before adding pouch pickup, charging or an empty-weapon state. The earlier
[rifle](../../reports/weapon_reload/20261230T215524221843Z/sequence.jpg)
had a primary forearm intersection with the stock. Reducing the wrist
rotation cleared it. The [first pistol palm](../../reports/weapon_reload/20261230T215528221032Z/sequence.jpg)
was wider. The [initial launcher error](../../reports/weapon_reload/20261230T215516648556Z/console.log)
is retained with the other attempts.

**Isolated review cost.** Forward+ at 1920 × 1080 with 24 warm-up
frames and 240 timed seeks. Values show two runs. Viewport timings
are medians in ms, followed by p95 in parentheses. The firing clips
and reloads have different coverage and visible parts.

| Action | Seek total ms | CPU ms | GPU ms | Process CPU s | Peak MiB |
| --- | --- | --- | --- | --- | --- |
| KORVEN firing [1](../../reports/weapon_reload/20261230T215531728155Z/run.json) [2](../../reports/weapon_reload/20261230T215537250548Z/run.json) | 16.54 / 18.00 | .232 (.267) / .241 (.321) | .921 (1.431) / 1.062 (1.608) | 2.44 / 2.17 | 769 / 743 |
| KORVEN reload [1](../../reports/weapon_reload/20261230T220203641736Z/run.json) [2](../../reports/weapon_reload/20261230T220211158226Z/run.json) | 15.76 / 17.87 | .284 (.490) / .299 (.566) | 1.413 (2.219) / 1.359 (2.130) | 2.89 / 3.00 | 745 / 746 |
| VORAN firing [1](../../reports/weapon_reload/20261230T215550472388Z/run.json) [2](../../reports/weapon_reload/20261230T215555650486Z/run.json) | 16.34 / 12.53 | .208 (.285) / .182 (.207) | .867 (.918) / .867 (1.758) | 2.44 / 1.84 | 758 / 736 |
| VORAN reload [1](../../reports/weapon_reload/20261230T220314630472Z/run.json) [2](../../reports/weapon_reload/20261230T220328031270Z/run.json) | 11.02 / 11.59 | .202 (.366) / .209 (.349) | 1.325 (2.105) / 1.236 (1.730) | 2.73 / 2.67 | 759 / 761 |

KORVEN draws changed from 19,090 to 20,513 and primitives from
7,966,534 to 8,067,524. VORAN draws changed from 7,627 to 7,352 and
primitives from 4,247,202 to 4,237,224. Live object counts stayed flat.
Net engine memory growth changed from 720,396 to 45,376 bytes on
KORVEN and from 672,292 to 5,104 on VORAN. Allocation churn remains
unmeasured. Median GPU time was higher in both reload views. The
comparison covers different actions. Keep the approved scenes in
authoring until matched gameplay measurements and full-body clearance
checks support integration.

### VORAN motion

**Authoring snapshot requested, 2026-12-30.** The [editable Godot scene](../../authoring/ranged_weapons/VORAN_Motion.scn)
uses the [static fit](#voran-skin-detail) from `fd8eb427`. The two
18-bone rigs preserve the surfaces, chart seams, skin shader, thumbs and
initial wrist transforms. The right index begins straight, bends inside the
guard, squeezes and resets three times, then returns alongside the frame.
The support grip stays fixed while both forearms adjust for aim and recoil.
[Reproduction commands](../../authoring/ranged_weapons/README.md#voran-motion)
cover the isolated authoring scene and the stripped weapon assembly.

| Review | What to check |
| --- | --- |
| [First person](../../reports/voran_motion/20261230T214340021104Z/voran.mp4) · [eight frames](../../reports/voran_motion/20261230T213849980073Z/sequence.jpg) | Sights align, then three separate discharges on frames 124, 155 and 190. Check the slide, brass, smoke and return. |
| [Right side](../../reports/voran_motion/20261230T214608123941Z/trigger.mp4) · [index positions](../../reports/voran_motion/20261230T213849980073Z/trigger.jpg) | The right camera follows the pistol with the flash hidden. Compare reach and squeeze with the straight index at rest. |
| [Support](../../reports/voran_motion/20261230T213849980073Z/support.jpg) · [Primary](../../reports/voran_motion/20261230T213849980073Z/primary.jpg) | Five angles per hand show 05B, Supply227, idle, squeeze, mounted aim, recoil and return. The bright thumb edge under side lighting remains visible. |

**Geometry.** The [first bend](../../reports/voran_motion/20261230T213521999275Z/run.json)
compressed one triangle to 14.1% of its area. The revised
[weights](../../authoring/ranged_weapons/voran_rig.gd) follow the uneven
spacing of index rings 11–19. The [saved take](../../reports/voran_motion/20261230T213835071775Z/run.json)
reopened without external resources. The [sweep](../../reports/voran_motion/20261230T213847706185Z/run.json)
and [geometry check](../../authoring/ranged_weapons/verify_voran_motion.py)
use the actual weights and joint transforms at 301 samples including the
loop boundary. Left triangle areas span 91.8–107.7% of rest and right
areas span 55.5–127.6%. The right index centreline changes by at most
0.287 mm. No sampled face reversals, self intersections, hand crossings
or intersections with the pistol, slide, bridge or trigger. The closest
index vertex to the trigger is 0.168–0.521 mm away across frames 110–206.
The index also cleared the trigger, guard and body at 516 intermediate
positions reconstructed by rotating the three finger joints at quarter
frames from 72 to 244. These are discrete checks. Exact skin contact
and continuous clearance remain unproven.

**Playback.** [The loop](../../reports/voran_motion/20261230T214403460535Z/run.json)
uses the scene's own camera, audio and autoplay settings on the private
desktop. The two review movies each contain 300 frames at 60 Hz with
48 kHz stereo. The [assembly check](../../reports/voran_motion/20261230T214029617942Z/run.json)
passed both KORVEN variants and VORAN. The prepared animation keeps ten
tracks, starts on request and stops at rest. This review does not modify the local survivor GLB, empty hands,
tools or gameplay. The paired source check needs the catalogued local
GLB. The saved animation scene plays without it.

**Cost.** Isolated Forward+ at 1920 × 1080 with 24 warm-up frames and
300 measured frames. CPU and GPU columns give per-frame viewport median
and p95 in ms. The motion pass seeks the clip with audio tracks muted
for sampling. Process CPU and peak working set include startup.

| Run | Seek total ms | CPU ms | GPU ms | Process CPU s | Peak MiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Static 1](../../reports/voran_motion/20261230T212818192264Z/run.json) | 0.239 | 0.332 / 0.417 | 0.822 / 1.599 | 2.719 | 719.1 |
| [Static 2](../../reports/voran_motion/20261230T212825236192Z/run.json) | 0.227 | 0.330 / 0.438 | 0.819 / 1.286 | 2.813 | 720.0 |
| [Motion 1](../../reports/voran_motion/20261230T213858612705Z/run.json) | 26.970 | 0.307 / 0.410 | 0.872 / 1.326 | 3.422 | 739.1 |
| [Motion 2](../../reports/voran_motion/20261230T213911634258Z/run.json) | 25.452 | 0.252 / 0.404 | 0.865 / 0.921 | 2.672 | 740.8 |

The static control submitted 9,300 draws and 5,307,600 primitives. Motion
submitted 9,487 draws and 5,308,722 primitives. Live object count held
steady. Static memory grew by 5,104 versus 672,292 bytes across the
sample. The engine buffer counter rose from 28,444,556 to 28,623,836
bytes. These are net counters. Allocation churn was not measured.
Median GPU time increased and whole-process CPU varied. Keep this in
authoring pending reload and full-body work and
matched gameplay cost checks.

**Earlier attempts.** Retained the [script failure](../../reports/voran_motion/20261230T213224600755Z/console.log),
[first export missing texture buffers](../../reports/voran_motion/20261230T213403190712Z/console.log),
[initial autoplay teardown warning](../../reports/voran_motion/20261230T213917928629Z/console.log),
[failed assembly launch](../../reports/voran_motion/20261230T213931957841Z/run.json)
and [movie with an incomplete verification receipt](../../reports/voran_motion/20261230T213957442851Z/run.json).
The revised bake embeds the five source texture maps and checks skin
map readback. The fresh movie run verifies both streams. The
[first side camera](../../reports/voran_motion/20261230T214308255426Z/trigger.mp4)
showed a horizontal streak behind the slide at discharge. Only the
side detail pass hides the flash. The original effect remains in the
first-person take.

### VORAN skin detail

**Authoring snapshot requested on 2026-12-30.** The maintainer requested
a commit and push of the current static pistol fit. This checkpoint
preserves the mesh, material, guides and review tools. Gameplay and the
shared survivor are unchanged. Earlier deferrals below record the review
history. The cost and visual findings remain open for gameplay.

**Static review, 2026-12-30.** See the [first-person comparison](../../reports/voran_skin_detail/20261230T211650746233Z/fit-compare.jpg),
[marked areas at higher magnification](../../reports/voran_skin_detail/20261230T211650746233Z/fit-detail.jpg),
[whole view](../../reports/voran_skin_detail/20261230T211650746233Z/fit-eye.jpg) and [guide overlay](../../reports/voran_skin_detail/20261230T211650746233Z/fit-overlay.jpg).
The [Godot scene](../../authoring/ranged_weapons/VORAN_Fitted.scn) uses the
same fitted hand meshes, pistol, wrist frames, camera and ten web guides
as the [previous study](#voran-web-contact). The
[shader](../../authoring/ranged_weapons/voran_skin.gdshader) curves the
creases below the nail around the right thumb joint. It reduces contrast
at the edge of the web and varies the grain along the thumb pad.
The [original shader](../../reports/voran_skin_detail/20261230T211039968123Z/voran_skin.gdshader) stays with the first timing.
Neither the private reference nor the marked screenshot supplies texture data.

To reproduce the colour comparison, use the [previous sheet](../../reports/voran_web_contact/20261230T210338429655Z/fit-compare.jpg)
and the first-person sheet above. Each 850 × 699 crop starts at (8, 42)
for the reference and (866, 42) for the fit. The reference crops are
identical. Use Pillow to fill the following approximate outlines in crop
pixels. Average absolute differences across all three 8-bit channels.

- Thumb (200,262) (216,220) (238,205) (296,242) (309,260) (289,278) (243,279)
- Web (234,293) (299,293) (374,274) (428,265) (477,275) (547,274) (551,349) (490,397) (317,379) (278,398) (237,364)

| Area | Pixels | Previous | Current |
| --- | ---: | ---: | ---: |
| Thumb including edges | 5,140 | 21.90 | 10.23 |
| Web including edges | 33,267 | 20.68 | 10.52 |
| Thumb skin | 4,348 | 21.34 | 8.14 |
| Web skin | 29,535 | 19.12 | 8.01 |

The skin rows use a fixed mask. Keep pixels with red above 95 in both
the previous fit and reference and above 110 after a Gaussian blur of
radius 2 in both. The new fit has no effect on sample selection. These
are colour measurements in one view. The shape of the exposed lip and
the smaller gap by the thumb still differ from the reference.

The [side comparison](../../reports/voran_skin_detail/20261230T211754696506Z/right-compare.jpg),
[profile](../../reports/voran_skin_detail/20261230T211641398073Z/right-profile.jpg) and
[rear quarter](../../reports/voran_skin_detail/20261230T211641398073Z/right-quarter.jpg) retain the extended index
and the level outline. The [first side sheet](../../reports/voran_skin_detail/20261230T211641398073Z/right-compare.jpg)
used the default caption and a different crop. The second uses the
index crop and labels the material change. The [left](../../reports/voran_skin_detail/20261230T211707857588Z/voran-left.jpg)
and [right](../../reports/voran_skin_detail/20261230T211707857588Z/voran-right.jpg) sheets compare all five angles.
Side lighting shows a brighter area at the right thumb edge. Check that
highlight under changing light before binding. The
[bake](../../reports/voran_skin_detail/20261230T211658209151Z/fit-reopened.jpg) and [independent reload](../../reports/voran_skin_detail/20261230T211737498764Z/fit-reopened.jpg)
match. Static fit, clearance and the [ten controls](../../authoring/ranged_weapons/README.md#voran-fitted-hands)
passed.

The [first folds](../../reports/voran_skin_detail/20261230T211242805078Z/fit-compare.jpg) left a shiny web. The
[softer skin](../../reports/voran_skin_detail/20261230T211346251050Z/fit-compare.jpg) had a dark band beside the slide.
[New grain](../../reports/voran_skin_detail/20261230T211445058600Z/fit-compare.jpg) improved the web but made the joint brighter
on one side. The [fourth trial](../../reports/voran_skin_detail/20261230T211547095148Z/fit-compare.jpg) left the thumb base dark.
The [last preview](../../reports/voran_skin_detail/20261230T211624171967Z/fit-compare.jpg) matches the saved comparison.

Isolated `cost --skin-detail --isolated-render` runs at 1920 × 1080 used
24 warm-up and 90 timed frames. Times are milliseconds. All four runs
drew 31 objects in 31 draws, with 17,692 primitives, 28,713,548 GPU buffer
bytes and an 860-byte static memory delta. Installation retained 590,009
bytes, up from 458,966. Static peaks rose from 676,884,104 to 679,718,473.

| Run | CPU median / p95 | GPU median / p95 | Install | Peak working set (bytes) |
| --- | ---: | ---: | ---: | ---: |
| [Prior A](../../reports/voran_skin_detail/20261230T211039968123Z/run.json) | 0.205 / 0.277 | 0.869 / 0.879 | 155.3 | 1,191,870,464 |
| [Prior B](../../reports/voran_skin_detail/20261230T211049614440Z/run.json) | 0.199 / 0.23 | 0.87 / 0.889 | 128.7 | 1,194,418,176 |
| [Fit A](../../reports/voran_skin_detail/20261230T211721177295Z/run.json) | 0.199 / 0.244 | 0.894 / 0.915 | 127.8 | 1,198,206,976 |
| [Fit B](../../reports/voran_skin_detail/20261230T211729064382Z/run.json) | 0.201 / 0.257 | 0.851 / 0.855 | 139.2 | 1,200,099,328 |

GPU timings moved in both directions. Retained memory and peak working
set increased. Keep this snapshot out of play. Check shader
allocation and compare interleaved runs on this mesh before activation.
Visual approval, trigger contact, reload and live equipment remain open.

### VORAN web contact

**Static review, 2026-12-30.** The [first-person comparison](../../reports/voran_web_contact/20261230T210338429655Z/fit-compare.jpg),
[close-up](../../reports/voran_web_contact/20261230T210338429655Z/fit-detail.jpg) and
[whole frame](../../reports/voran_web_contact/20261230T210338429655Z/fit-eye.jpg) use the same camera as before.
The [guide sheet](../../reports/voran_web_contact/20261230T210338429655Z/fit-overlay.jpg) shows the target outline,
then the fit with that outline, then the fitted contact and texture curves.
The [Godot scene](../../reports/voran_web_contact/20261230T210346868105Z/VORAN_Fitted.scn) contains
both fitted hands, the pistol and all 77 curves.

The [right hand](../../authoring/ranged_weapons/voran_right_fit.obj) moves
36 vertices from the [rear frame study](../../reports/voran_web_contact/20261230T205214062326Z/voran_right_fit.obj).
At the fourth point on the contact curve, clearance fell from 3.04 to
0.73 mm. The support hand, extended index and pistol stayed in place.
The [side comparison](../../reports/voran_web_contact/20261230T210318769320Z/right-compare.jpg),
[right side](../../reports/voran_web_contact/20261230T210318769320Z/right-profile.jpg) and
[rear quarter](../../reports/voran_web_contact/20261230T210318769320Z/right-quarter.jpg) show the same profile.
The highlight on the thumb edge is stronger. The
[fit check](../../authoring/ranged_weapons/README.md#voran-fitted-hands)
compares the upper contour every 0.125 mm to within 0.001 mm.
The side mask at the frame matched in all 340 × 270 cells. There were
no detected intersections with the prop, the other hand or itself.

Of the pixels showing the pistol where the reference shows skin, the
hand now covers 109 more at 1672 × 941, including 74 at the rear.
Rear mask errors fell from 622 to 553. Combined hand mask overlap rose
from 98.420% to 98.511%. The square lip still shows. For example, the
camera ray at (1176.5, 634.5) meets the pistol at (7.68, 20.53, 35.71)
mm. Clipping the previous hand edges to the camera side of that depth
and comparing their heights to the ray gives a minimum difference of
1.78 mm. Skin covering that point would break the side profile.

The unfolded texture patch now extends under the thumb. The
[ten fitted curves](../../authoring/ranged_weapons/voran_web_guide.obj)
follow the updated surface, with eight following constant texture
coordinates. The shader samples fine grain in three dimensions. On 290
matching visible triangles with at least four pixels each, the median
ratio of largest to smallest texture scale fell from 1.088 to 1.042,
the 95th percentile from 1.400 to 1.193 and the maximum from 13.055 to
1.418. Three flipped triangles became zero. The sample excludes tiny
slivers and hidden faces. Some grain remains stronger than in the reference.

The [first trial](../../reports/voran_web_contact/20261230T205946094986Z/fit-compare.jpg) looked mottled.
The [second preview](../../reports/voran_web_contact/20261230T210104820632Z/fit-compare.jpg) is unverified.
The checker changed during capture, so the final comparison ran again
with stable sources. The [left](../../reports/voran_web_contact/20261230T210357145267Z/voran-left.jpg)
and [right](../../reports/voran_web_contact/20261230T210357145267Z/voran-right.jpg) sheets show all five angles
against the unbent hand. The [bake](../../reports/voran_web_contact/20261230T210346868105Z/fit-reopened.jpg)
and [separate load](../../reports/voran_web_contact/20261230T210424220996Z/fit-reopened.jpg) produced identical
images. The scene passed mesh, wrist, material, guide and lens checks.

Isolated `cost --web-contact --isolated-render` runs at 1920 × 1080 used
24 warm-up and 90 timed frames. Times are milliseconds. All four runs
drew 31 objects in 31 draws with 17,692 primitives, 28,713,548 GPU buffer
bytes and an 860-byte static memory delta. Installation retained 458,966
bytes, up from 433,768. Static peaks rose from 675,826,515 to 676,883,508.

| Run | CPU median / p95 | GPU median / p95 | Install | Peak working set (bytes) |
| --- | ---: | ---: | ---: | ---: |
| [Prior A](../../reports/voran_web_contact/20261230T205214062326Z/run.json) | 0.207 / 0.338 | 0.835 / 5.629 | 157.4 | 1,192,103,936 |
| [Prior B](../../reports/voran_web_contact/20261230T205224277908Z/run.json) | 0.195 / 0.208 | 2.582 / 2.614 | 165.1 | 1,191,227,392 |
| [Fit A](../../reports/voran_web_contact/20261230T210406626643Z/run.json) | 0.212 / 0.32 | 0.871 / 0.88 | 173.1 | 1,193,734,144 |
| [Fit B](../../reports/voran_web_contact/20261230T210415507497Z/run.json) | 0.197 / 0.236 | 0.87 / 0.881 | 130.9 | 1,194,430,464 |

The two prior GPU medians differ by more than a factor of three.
Memory increased and GPU cost remains inconclusive. Keep the study
local, uncommitted and out of play. Repeat with interleaved controls
and clock telemetry before activation. Visual approval, trigger motion,
reload and live equipment checks remain open.

### VORAN rear frame

**Local static study for visual review, 2026-12-30.** See the
[first-person comparison](../../reports/voran_rear_frame/20261230T201939027581Z/fit-compare.jpg),
[thumb close-up](../../reports/voran_rear_frame/20261230T201939027581Z/fit-detail.jpg),
[whole frame](../../reports/voran_rear_frame/20261230T201939027581Z/fit-eye.jpg) and
[3D guides](../../reports/voran_rear_frame/20261230T201939027581Z/fit-overlay.jpg).
The two left panels of the guide sheet use the same reference contours.
On the right the gold lines mark the fitted edges. Eight mint curves
follow the texture coordinates on the web. All ten
[new guides](../../reports/voran_web_contact/20261230T205214062326Z/voran_web_guide.obj)
use the right wrist frame and accompany the original 67 in the
[Godot scene](../../reports/voran_rear_frame/20261230T201947535510Z/VORAN_Fitted.scn).

The [right hand](../../reports/voran_web_contact/20261230T205214062326Z/voran_right_fit.obj)
adjusts the width across the extended index and the web against the
frame. The [side comparison](../../reports/voran_rear_frame/20261230T201927011874Z/right-compare.jpg),
[profile](../../reports/voran_rear_frame/20261230T201927011874Z/right-profile.jpg) and
[rear quarter](../../reports/voran_rear_frame/20261230T201927011874Z/right-quarter.jpg) use the previous
camera and lighting. The [checks](../../authoring/ranged_weapons/README.md#voran-fitted-hands)
compare against the [previous mesh](../../reports/voran_rear_frame/20261230T200729832178Z/voran_right_fit.obj).
The upper profile sampled every 0.125 mm matches within 0.001 mm.
The highlight on the upper index changed. The tip retains 0.449 mm
of vertex clearance. No hand, prop or self crossings were detected.

At 1672 × 941, mismatched pixels beside the slide fell from 642 to
429 and those at the rear from 664 to 622. The grip covers 43 more
pistol pixels where the reference shows skin. Combined hand mask
overlap rose from 98.198% to 98.420%. The upper edge still starts
lower beside the slide and the rear lip remains more visible.
The reference curves remain in place to show that difference.

The web uses an unfolded chart on the fitted triangles. Local rotations
and a least-squares fit preserve distances across shared edges. A fixed
79-face sample compares the longest and shortest texture scale per
triangle. The 95th percentile ratio fell from 1.814 to 1.198, with a
maximum of 1.417 and no flipped texture triangles in the sample.
The [left](../../reports/voran_rear_frame/20261230T202002850117Z/voran-left.jpg)
and [right](../../reports/voran_rear_frame/20261230T202002850117Z/voran-right.jpg) views include the unbent
hand from five angles. The [bake](../../reports/voran_rear_frame/20261230T201947535510Z/fit-reopened.jpg)
and [separate reload](../../reports/voran_rear_frame/20261230T202032866483Z/fit-reopened.jpg)
verified matching hand arrays, transforms, curves and lens.

The [initial curve](../../reports/voran_rear_frame/20261230T201202777413Z/fit-compare.jpg) left a step beside the slide.
The [first profile](../../reports/voran_rear_frame/20261230T201211940498Z/right-compare.jpg) kept the level
index. The [new chart](../../reports/voran_rear_frame/20261230T201437828950Z/fit-compare.jpg) and
[second profile](../../reports/voran_rear_frame/20261230T201452457901Z/right-compare.jpg) exposed a brighter
band at the wrist. The [blend trial](../../reports/voran_rear_frame/20261230T201607496591Z/fit-compare.jpg) and
[final preview](../../reports/voran_rear_frame/20261230T201719987426Z/fit-compare.jpg) refined the wrist shading and curve.

Isolated `cost --rear-frame --isolated-render` runs at 1920 × 1080
used 24 warm-up and 90 timed frames. Times are milliseconds. All runs
drew 31 objects in 31 draws with 17,692 primitives and 860 bytes static
memory delta. GPU buffers grew from 28,688,852 to 28,713,548 bytes for
the extra right-hand coordinates. Installation retained 433,768 bytes
instead of 435,972. Static peaks rose from 673,864,349 to 675,826,499.

| Run | CPU median / p95 | GPU median / p95 | Install | Peak working set (bytes) |
| --- | ---: | ---: | ---: | ---: |
| [Prior A](../../reports/voran_rear_frame/20261230T200729832178Z/run.json) | 0.201 / 0.238 | 0.824 / 0.846 | 152.4 | 1,186,127,872 |
| [Prior B](../../reports/voran_rear_frame/20261230T200739616467Z/run.json) | 0.218 / 0.36 | 0.825 / 0.871 | 126.1 | 1,187,110,912 |
| [Fit A](../../reports/voran_rear_frame/20261230T202013602656Z/run.json) | 0.331 / 0.43 | 2.595 / 8.033 | 188.3 | 1,192,038,400 |
| [Fit B](../../reports/voran_rear_frame/20261230T202023410412Z/run.json) | 0.213 / 0.347 | 2.476 / 7.572 | 152.9 | 1,189,367,808 |
| [Repeat A](../../reports/voran_rear_frame/20261230T202105927770Z/run.json) | 0.231 / 0.411 | 2.688 / 7.785 | 165.7 | 1,191,178,240 |
| [Repeat B](../../reports/voran_rear_frame/20261230T202116755701Z/run.json) | 0.314 / 0.457 | 2.388 / 2.745 | 185.9 | 1,191,219,200 |

GPU time increased on both initial runs and both repeats. Keep this
uncommitted and out of gameplay. Before activation, compare the two
shaders on the same geometry with interleaved runs and clock telemetry.
Recheck the web chart as the index moves to the trigger. Visual
approval, animation, reload and live equipment checks remain open.

### VORAN thumb skin

**Local static study for visual review, 2026-12-30.** Compare the
[previous grip](../../reports/voran_level/20261230T194213017712Z/fit-compare.jpg)
with the [revised grip](../../reports/voran_thumb_skin/20261230T195802315187Z/fit-compare.jpg)
and [thumb detail](../../reports/voran_thumb_skin/20261230T195802315187Z/fit-detail.jpg).
The supplied reference is on the left. The original palm coordinates
spread a small patch of skin across the base of the opposed thumb.
The shader now samples the back of the hand in fitted coordinates and
blends back into the original mapping at the wrist and outer edge.
The web has more even detail. A highlight remains below the thumb.
The silhouette beside the slide is still squarer and exposes more
of the rear frame than the reference.

- The [side comparison](../../reports/voran_thumb_skin/20261230T195749734357Z/right-compare.jpg),
  [profile](../../reports/voran_thumb_skin/20261230T195749734357Z/right-profile.jpg) and
  [rear right view](../../reports/voran_thumb_skin/20261230T195749734357Z/right-quarter.jpg)
  show the same outline. The upper knuckle catches more light.
  The [new right hand](../../reports/voran_rear_frame/20261230T200729832178Z/voran_right_fit.obj)
  retains all 2,926 positions and 5,848 triangles of the
  [level grip](../../reports/voran_thumb_skin/20261230T195154368504Z/voran_right_fit.obj).
  It changes 361 normals and 352 occlusion values.
- The [fit check](../../authoring/ranged_weapons/README.md#voran-fitted-hands)
  compares the normals at each end of an edge. Beside the slide the
  95th percentile angle fell from 42.10° to 26.78° across 160 edges,
  with the maximum down from 53.48° to 36.71°. Under the thumb the
  corresponding angles fell from 28.42° to 24.85° and from 35.14° to
  27.69° across 74 edges. Occlusion differences also decreased.
  No crossings were found. The index pad clearance remains 0.45 mm.
  The hand mask still overlaps the reference by 98.198%.
- Check the [full frame](../../reports/voran_thumb_skin/20261230T195802315187Z/fit-eye.jpg),
  [overlay](../../reports/voran_thumb_skin/20261230T195802315187Z/fit-overlay.jpg) and the five views
  each of the [right](../../reports/voran_thumb_skin/20261230T195823064947Z/voran-right.jpg)
  and [left](../../reports/voran_thumb_skin/20261230T195823064947Z/voran-left.jpg) hands.
  The [saved scene](../../reports/voran_thumb_skin/20261230T195813358147Z/VORAN_Fitted.scn)
  passed the [bake](../../reports/voran_thumb_skin/20261230T195813358147Z/fit-reopened.jpg) and
  [independent reload](../../reports/voran_thumb_skin/20261230T195848808494Z/fit-reopened.jpg)
  with identical rendered images. Recheck the mapping during any grip
  change before using it for animation.
- The [first projection](../../reports/voran_thumb_skin/20261230T195321928436Z/fit-compare.jpg) left a wrist crease.
  The [second](../../reports/voran_thumb_skin/20261230T195436227535Z/fit-compare.jpg) smoothed the web but left a diagonal
  [side streak](../../reports/voran_thumb_skin/20261230T195445850682Z/right-compare.jpg).
  The [outer blend](../../reports/voran_thumb_skin/20261230T195533533355Z/fit-compare.jpg) improved the
  [side](../../reports/voran_thumb_skin/20261230T195542850110Z/right-compare.jpg). The
  [wider blend](../../reports/voran_thumb_skin/20261230T195625998836Z/fit-compare.jpg) and
  [highlight test](../../reports/voran_thumb_skin/20261230T195708568624Z/fit-compare.jpg) informed the final balance.

The isolated `cost --thumb-skin --isolated-render` runs used the same
1920 × 1080 camera, 24 warm-up frames and 90 timed frames. Times are
milliseconds. Each run drew 31 objects in 31 draws, 17,692 primitives,
28,688,852 GPU buffer bytes and an 860-byte static memory delta.

| Run | CPU median / p95 | GPU median / p95 | Install | Peak working set (bytes) |
| --- | ---: | ---: | ---: | ---: |
| [Prior A](../../reports/voran_thumb_skin/20261230T195154368504Z/run.json) | 0.229 / 0.373 | 0.816 / 0.837 | 160.7 | 1,182,007,296 |
| [Prior B](../../reports/voran_thumb_skin/20261230T195205065736Z/run.json) | 0.202 / 0.258 | 2.244 / 2.253 | 112.3 | 1,179,824,128 |
| [Skin A](../../reports/voran_thumb_skin/20261230T195831897729Z/run.json) | 0.203 / 0.394 | 1.889 / 1.926 | 121.1 | 1,186,709,504 |
| [Skin B](../../reports/voran_thumb_skin/20261230T195840253737Z/run.json) | 0.193 / 0.254 | 2.341 / 2.349 | 119.9 | 1,186,422,784 |

The shader takes one additional skin sample on the right hand.
Installation retained 435,972 bytes, up from 392,527. Peak static
memory rose from 670,688,705 to 673,864,349 bytes. GPU times varied
between identical runs and the higher revised result exceeded both
controls. Keep this study local and outside gameplay pending visual
review and a verified cost comparison.

### VORAN level grip

**Local static study for visual review, 2026-12-30.** The marked area
behind the slide still stood above the extended index in the previous
pass. The [side comparison](../../reports/voran_level/20261230T194201305742Z/right-compare.jpg)
shows the new top contour with the camera, prop and extended finger
fixed. Inspect the [full profile](../../reports/voran_level/20261230T194201305742Z/right-profile.jpg)
and [rear right view](../../reports/voran_level/20261230T194201305742Z/right-quarter.jpg).

The [check](../../authoring/ranged_weapons/README.md#voran-fitted-hands)
samples the full width of the right hand every 0.125 mm from 37 to 87 mm
on the pistol Z axis. The top now ranges from 17.47 to 18.73 mm against
17.82 mm above the index base. The previous peak was 24.96 mm. This
changes 194 welded positions from the [arched input](../../reports/voran_level/20261230T193705239073Z/voran_right_fit.obj)
to the [level hand](../../reports/voran_thumb_skin/20261230T195154368504Z/voran_right_fit.obj).
The thumb base wraps forward under the slide. Finger positions, thumbnail
pad, left hand and both wrist transforms are preserved. No self, pistol
or hand crossings were found. The index pad keeps 0.45 mm of measured
vertex clearance. The unbent hand checks passed on both sides.

- Inspect the [reference](../../reports/voran_level/20261230T194213017712Z/fit-compare.jpg),
  [thumb detail](../../reports/voran_level/20261230T194213017712Z/fit-detail.jpg),
  [full frame](../../reports/voran_level/20261230T194213017712Z/fit-eye.jpg) and
  [overlay](../../reports/voran_level/20261230T194213017712Z/fit-overlay.jpg).
  A first attempt missed the overlap guide by 5.07 pixels at p95.
  The revised seam measures 2.46 pixels. At 1672 × 941 the mask overlap
  with the reference changed from 98.253% to 98.198%. The right outer
  edge measures 1.41 pixels at p95. The grip exposes more of the frame
  under the slide than the reference. The web still shows an angular
  transition and stretched skin near the thumb.
- The [right](../../reports/voran_level/20261230T194243371982Z/voran-right.jpg)
  and [left](../../reports/voran_level/20261230T194243371982Z/voran-left.jpg) boards
  show five angles each. The [portable scene](../../reports/voran_level/20261230T194221649617Z/VORAN_Fitted.scn)
  passed the [bake](../../reports/voran_level/20261230T194221649617Z/fit-reopened.jpg)
  and [independent reload](../../reports/voran_level/20261230T194311720256Z/fit-reopened.jpg)
  with the same hand arrays, transforms, material frames, camera and curves.
  The [weapon hand study](../../authoring/ranged_weapons/README.md#weapon-hands)
  keeps those assets separate from tool and empty-hand clips.

The [first assembly check](../../reports/voran_dorsum/20261230T194739905447Z/console.log)
failed to parse an inferred type in the check script. After specifying
the type, the [headless check](../../reports/voran_dorsum/20261230T194856085614Z/console.log)
prepared and reinstantiated both KORVEN variants and the static VORAN.
It compared each hand mesh and wrist with the source scene, checked
the rig bindings and sampled aim and recovery without automatic playback.
No gameplay provider has been registered. Live equip, fallback and
restoring empty hands and tools still require player integration tests.

Both profile studies below use the same isolated Godot setup, 1920 × 1080,
24 warm-up and 90 timed frames. Times are milliseconds.
Use `cost --level --isolated-render` for this study.
Each run drew 31 objects in 31 draws
with 17,692 primitives and 28,688,852 GPU buffer bytes. Each retained
392,527 bytes on installation. Static peaks were 670,663,801 and
670,687,961 bytes before and after. Timed memory grew 860 bytes per run.
Individual allocation counts are unavailable.

| Study | CPU median / p95 | GPU median / p95 | Install | Peak working set in bytes |
| --- | --- | --- | --- | --- |
| [Prior A](../../reports/voran_level/20261230T193705239073Z/run.json) | 0.203 / 0.311 | 1.98 / 1.998 | 159.4 | 1,180,094,464 |
| [Prior B](../../reports/voran_level/20261230T193714985006Z/run.json) | 0.199 / 0.284 | 2.117 / 5.032 | 118.8 | 1,179,480,064 |
| [Level A](../../reports/voran_level/20261230T194252279554Z/run.json) | 0.214 / 0.391 | 0.82 / 0.862 | 125.8 | 1,180,123,136 |
| [Level B](../../reports/voran_level/20261230T194302380408Z/run.json) | 0.197 / 0.21 | 0.814 / 0.83 | 123.9 | 1,180,061,696 |

GPU timings varied on the control. CPU p95 went both ways.
Keep this static study local and uncommitted pending visual review,
trigger and reload motion, and a repeatable cost comparison.

### VORAN back of hand

**Intermediate study, superseded by the [level grip](#voran-level-grip).**
The [material comparison](../../reports/voran_dorsum/20261230T193253283827Z/right-compare.jpg)
kept the [lowered index](../../reports/voran_dorsum/20261230T193109097605Z/voran_right_fit.obj) fixed. Blending a
flat colour over the original texture and adding extra fill produced
the pale patch above the index. Removing those shader adjustments
restored the skin detail. The [subsequent shape change](../../reports/voran_dorsum/20261230T193327790747Z/right-compare.jpg)
lowered the maximum from 29.92 to 24.96 mm. The user identified the
remaining arch in this view. The [profile](../../reports/voran_dorsum/20261230T193327790747Z/right-profile.jpg),
[rear angle](../../reports/voran_dorsum/20261230T193327790747Z/right-quarter.jpg),
[reference](../../reports/voran_dorsum/20261230T193337380784Z/fit-compare.jpg)
and [reopened scene](../../reports/voran_dorsum/20261230T193428647828Z/fit-reopened.jpg)
are preserved alongside the [intermediate scene](../../reports/voran_dorsum/20261230T193351918838Z/VORAN_Fitted.scn).

| Study | CPU median / p95 | GPU median / p95 | Install | Peak working set in bytes |
| --- | --- | --- | --- | --- |
| [Prior A](../../reports/voran_dorsum/20261230T193109097605Z/run.json) | 0.249 / 0.351 | 1.022 / 1.038 | 151.1 | 1,179,713,536 |
| [Prior B](../../reports/voran_dorsum/20261230T193120288156Z/run.json) | 0.323 / 0.383 | 0.822 / 0.851 | 165.1 | 1,178,386,432 |
| [Revised A](../../reports/voran_dorsum/20261230T193411469301Z/run.json) | 0.202 / 0.295 | 0.816 / 0.832 | 121.5 | 1,180,442,624 |
| [Revised B](../../reports/voran_dorsum/20261230T193420049751Z/run.json) | 0.201 / 0.241 | 2.185 / 2.218 | 125.0 | 1,179,852,800 |

The `cost --dorsum --isolated-render` runs had the same object, draw,
primitive, buffer and timed memory counts as the level grip. Retained
installation bytes changed from 441,546 to 392,527 and static peak bytes
from 670,173,341 to 670,663,233. GPU results were mixed.

### VORAN lowered index

**Local static study for visual review, 2026-12-30.** The previous pose
had a high fingertip, a ridge at the base and a smaller rise before the
nail. The [first trial](../../reports/voran_index_shape/20261230T185931470807Z/right-compare.jpg)
left the back of the hand high. The [second trial](../../reports/voran_index_shape/20261230T190426230030Z/right-compare.jpg)
smoothed the contour but kept the bulk above the index. The user marked
the entire raised area for removal. The [final comparison](../../reports/voran_index_shape/20261230T191626587631Z/right-compare.jpg)
uses the same camera, scale and light as the original straight pose.

- Inspect the [right profile](../../reports/voran_index_shape/20261230T191626587631Z/right-profile.jpg)
  and [rear right](../../reports/voran_index_shape/20261230T191626587631Z/right-quarter.jpg). The supplied
  reference only shows the player view. The side shape is an interpretation.
- Compare the [reference](../../reports/voran_index_shape/20261230T191645306723Z/fit-compare.jpg),
  [thumb detail](../../reports/voran_index_shape/20261230T191645306723Z/fit-detail.jpg), [full frame](../../reports/voran_index_shape/20261230T191645306723Z/fit-eye.jpg)
  and [overlay](../../reports/voran_index_shape/20261230T191645306723Z/fit-overlay.jpg). At 1672 × 941, removing the raised
  area changes 409 pixels by the slide on the right and none on the left.
  Reference overlap drops from 99.078% to 98.722%. The right outer
  edge from row 610 down stays within 3.18 pixels of the guide.
- The [primary](../../reports/voran_index_shape/20261230T191703868070Z/voran-right.jpg) and
  [support](../../reports/voran_index_shape/20261230T191703868070Z/voran-left.jpg) boards show both sides,
  both edges and fingertips with the pistol hidden. The right side now
  exposes the frame above the index. The edge next to the slide is still
  angular from the player camera. The web region has 536 mismatched
  pixels against the reference, up from 158. The support hand is unchanged.
- The [portable scene](../../reports/voran_index_shape/20261230T191653875222Z/VORAN_Fitted.scn)
  uses the new index centreline and joint sections. The [first load](../../reports/voran_index_shape/20261230T191653875222Z/fit-reopened.jpg)
  and [separate reload](../../reports/voran_index_shape/20261230T191731901469Z/fit-reopened.jpg)
  match. The [loader](../../reports/voran_index_shape/20261230T191731901469Z/console.log) checked both
  hand arrays, wrist transforms, materials, lens and 67 curves.

The [geometry check](../../authoring/ranged_weapons/README.md#voran-fitted-hands)
compares the [straight control](../../reports/voran_index_shape/20261230T185710096917Z/voran_right_fit.obj) with the
[lowered hand](../../reports/voran_dorsum/20261230T193109097605Z/voran_right_fit.obj). Only the
index and adjoining back of the hand changed position. In pistol space,
the base, middle joint, last joint and tip dropped 2.06, 2.75, 3.48 and
4.21 mm. The links measure 27.755, 23.867 and
24.799 mm with 0.78° and 0.59° of bend. The terminal pad and nail
moved as a unit. The nearest measured pad vertex clears the frame by
0.45 mm. The [mounted checks](../../reports/voran_index_shape/20261230T191645306723Z/console.log) found no
crossings. Both unbent hands passed the source checks for mirroring,
winding, normals, atlas, weights and ten digit profiles.

| Right contour | Straight | Lowered |
| --- | --- | --- |
| Upper edge over the base | 29.061 mm | 17.888 mm |
| Rise at the index base | 1.407 mm | 0.000 mm |
| Rise before the nail | 0.525 mm | 0.169 mm |
| Largest turn at the knuckle | 11.43° | 9.71° |
| Largest turn at the wrist | 8.62° | 8.62° |

The base height is the maximum over the section from +15 to −12 mm
along the pistol Z axis. Rise measures how far the upper edge climbs from its preceding low
point within each region, sampling every 0.125 mm toward the tip.
The [isolated check](../../authoring/ranged_weapons/review_voran.py)
uses `cost --index-shape --isolated-render` at 1920 × 1080 with
24 warm-up and 90 measured frames. Timings are in milliseconds.

| Study | CPU median / p95 | GPU median / p95 | Install | Peak working set in bytes |
| --- | --- | --- | --- | --- |
| [Straight A](../../reports/voran_index_shape/20261230T185710096917Z/run.json) | 0.21 / 0.325 | 0.824 / 0.842 | 130.2 | 1,178,710,016 |
| [Straight B](../../reports/voran_index_shape/20261230T185720707000Z/run.json) | 0.203 / 0.285 | 0.821 / 0.843 | 114.6 | 1,178,124,288 |
| [Lowered A](../../reports/voran_index_shape/20261230T191713371894Z/run.json) | 0.195 / 0.27 | 0.819 / 0.839 | 123.7 | 1,179,435,008 |
| [Lowered B](../../reports/voran_index_shape/20261230T191722665682Z/run.json) | 0.197 / 0.24 | 0.835 / 0.876 | 119.4 | 1,179,914,240 |

All four runs used 31 visible objects, 31 draws, 17,692 primitives,
28,688,852 GPU buffer bytes, 441,546 retained installation bytes,
670,172,793 peak static bytes and a timed delta of 860 bytes. The counter
does not measure individual allocation calls. CPU medians fell slightly,
but GPU timings went both ways and peak working set increased. Keep this
static study local and uncommitted. Check the right outline under motion,
trigger travel, reload clearance and repeatable render cost before player use.

### VORAN straight index

**Superseded, 2026-12-30.** The finger sat too high and had a visible
bump. See the [lowered index](#voran-lowered-index). The right index
extends along the outside of the frame. The first proposed path in the
numerical model crossed the body. Moving the fingertip outward cleared
the frame without changing the finger lengths. The [side trial](../../reports/voran_index/20261230T184526301896Z/right-compare.jpg)
and [final comparison](../../reports/voran_index/20261230T184636493542Z/right-compare.jpg) show the bent and straight poses.

- Inspect the [right profile](../../reports/voran_index/20261230T184636493542Z/right-profile.jpg)
  and [rear-right view](../../reports/voran_index/20261230T184636493542Z/right-quarter.jpg). The supplied
  reference only shows the player view.
- The [reference comparison](../../reports/voran_index/20261230T184646457404Z/fit-compare.jpg),
  [thumb detail](../../reports/voran_index/20261230T184646457404Z/fit-detail.jpg), [full frame](../../reports/voran_index/20261230T184646457404Z/fit-eye.jpg)
  and [guide overlay](../../reports/voran_index/20261230T184646457404Z/fit-overlay.jpg) are byte-identical to
  the [smooth profile](#voran-smooth-right-profile) captures. The player
  camera cannot see the part of the index that moved.
- Check the [right](../../reports/voran_index/20261230T184708664796Z/voran-right.jpg) and
  [left](../../reports/voran_index/20261230T184708664796Z/voran-left.jpg) boards for the back, palm,
  thumb edge, little edge and fingertips. With the pistol hidden, the
  angular patch near the thumb remains visible. The support hand is unchanged.
- The [portable scene](../../reports/voran_index/20261230T184658997509Z/VORAN_Fitted.scn)
  derives the right index centreline and two joint contours from the
  extended mesh. The 64 other curves and original F267 construction OBJs
  remain unchanged. The [first reopen](../../reports/voran_index/20261230T184658997509Z/fit-reopened.jpg)
  and [independent reopen](../../reports/voran_index/20261230T184735050390Z/fit-reopened.jpg) match.
  The [loader](../../reports/voran_index/20261230T184735050390Z/console.log) verified the embedded
  hand arrays, transforms, materials, lens and 67 curves.

The [right OBJ](../../reports/voran_index_shape/20261230T185710096917Z/voran_right_fit.obj) moves
958 welded positions on the index only. It retains the three root sections,
wrist frames, thumb pads, other fingers, UVs and vertex order. The
[geometry check](../../authoring/ranged_weapons/README.md#voran-fitted-hands)
compares the [bent mesh](../../reports/voran_index/20261230T184002668180Z/voran_right_fit.obj) and straight mesh at the same
four joint stations. The three lengths remain 27.755, 23.867 and 24.799 mm.
Pairwise distances across the distal section, including the nail, are
preserved to 0.00001 mm. No inverted faces or self-intersections were found.

| Measurement | Bent index | Straight index |
| --- | --- | --- |
| Middle joint bend | 47.93° | 0.61° |
| Last joint bend | 29.31° | 0.65° |
| Base to fingertip | 67.54 mm | 76.42 mm |
| Largest side turn over knuckle | 11.43° | 11.43° |
| Largest side turn through wrist | 8.62° | 8.62° |

The nearest measured pad vertex was 0.187 mm from the frame. The
[mounted check](../../reports/voran_index/20261230T184646457404Z/console.log) found zero crossings between
hands or with the pistol. Both unbent hands passed the source checks for
mirroring, winding, normals, atlas, weights and all ten digits.

The [isolated cost check](../../authoring/ranged_weapons/review_voran.py)
uses `cost --index --isolated-render` at 1920 × 1080 with 24 warm-up
and 90 measured frames per run. C and D alternate the meshes with
the same final review code. Timings are in milliseconds.

| Study | CPU median / p95 | GPU median / p95 | Install | Peak working set in bytes |
| --- | --- | --- | --- | --- |
| [Bent A](../../reports/voran_index/20261230T184002668180Z/run.json) | 0.215 / 0.337 | 0.822 / 0.84 | 132.5 | 1,178,357,760 |
| [Bent B](../../reports/voran_index/20261230T184012725958Z/run.json) | 0.223 / 0.32 | 0.821 / 0.842 | 121.3 | 1,179,643,904 |
| [Straight A](../../reports/voran_index/20261230T184717581816Z/run.json) | 0.204 / 0.286 | 0.819 / 0.834 | 120.6 | 1,178,865,664 |
| [Straight B](../../reports/voran_index/20261230T184726132447Z/run.json) | 0.203 / 0.271 | 0.82 / 0.838 | 134.8 | 1,179,168,768 |
| [Bent C](../../reports/voran_index/20261230T184818599949Z/run.json) | 0.201 / 0.258 | 0.819 / 0.832 | 123.3 | 1,179,054,080 |
| [Straight C](../../reports/voran_index/20261230T184827167221Z/run.json) | 0.209 / 0.285 | 0.822 / 0.838 | 127.7 | 1,180,098,560 |
| [Bent D](../../reports/voran_index/20261230T184836096480Z/run.json) | 0.207 / 0.35 | 0.82 / 0.839 | 129.5 | 1,181,036,544 |
| [Straight D](../../reports/voran_index/20261230T184845159127Z/run.json) | 0.209 / 0.311 | 0.823 / 0.878 | 118.7 | 1,180,397,568 |

All eight runs used 31 visible objects, 31 draws, 17,692 primitives,
28,688,852 GPU buffer bytes, 441,546 retained installation bytes and a
timed memory delta of 860 bytes. The counter does not capture individual
allocator calls. Peak static memory was 670,161,823 bytes for bent A
and B before updating the guide code and 670,172,101 for both meshes
with the final code. The initial CPU and GPU medians fell slightly, then
rose slightly in the alternating pairs. Keep this study local and
uncommitted. Check the stretched base of the index under motion, including
the transition to the trigger and back, before binding. Trigger contact,
reload clearance and repeatable costs against F267 remain open.

### VORAN smooth right profile

**Local static study for visual review, 2026-12-30.** The two peaks
above the right index now form one knuckle. The back of the hand slopes
into the wrist. The [first trial](../../reports/voran_side_fit/20261230T175129805815Z/right-compare.jpg)
left a corner on the front slope. The [second trial](../../reports/voran_side_fit/20261230T175555313042Z/right-compare.jpg)
rounded that transition on the upper surface of the index. The earlier
profile provides the control for this angle. The supplied reference shows
the first-person view only.

- Compare [before and after](../../reports/voran_side_fit/20261230T175909478844Z/right-compare.jpg)
  at 90° from the right, with the same crop and lighting. Inspect the
  [full profile](../../reports/voran_side_fit/20261230T175909478844Z/right-profile.jpg)
  and [rear-right perspective](../../reports/voran_side_fit/20261230T175909478844Z/right-quarter.jpg).
- Compare the [first-person grip](../../reports/voran_side_fit/20261230T175936179676Z/fit-compare.jpg),
  [thumb detail](../../reports/voran_side_fit/20261230T175936179676Z/fit-detail.jpg) and
  [full frame](../../reports/voran_side_fit/20261230T175936179676Z/fit-eye.jpg) with the
  original pistol reference. The [guide overlay](../../reports/voran_side_fit/20261230T175936179676Z/fit-overlay.jpg)
  includes the earlier F267 source pose.
- Inspect the [primary](../../reports/voran_side_fit/20261230T175956072998Z/voran-right.jpg)
  and [support](../../reports/voran_side_fit/20261230T175956072998Z/voran-left.jpg) hands
  from the back, palm, thumb edge, little edge and fingertips with the
  pistol visible and hidden. The right hand still has a hard edge on
  the thumb side with the prop hidden. Forearm hair and wrist creases
  remain stronger than in the reference.
- The [editable scene](../../reports/voran_side_fit/20261230T175945441623Z/VORAN_Fitted.scn)
  keeps the original skin maps, 1K pistol maps and 67 hidden guides.
  The [first reopen](../../reports/voran_side_fit/20261230T175945441623Z/fit-reopened.jpg)
  and [independent reopen](../../reports/voran_side_fit/20261230T180025573772Z/fit-reopened.jpg)
  produced identical images. The [scene check](../../reports/voran_side_fit/20261230T180025573772Z/console.log)
  compares the hand arrays, transforms, materials, lens and guide vertices
  with a fresh assembly.

The [right OBJ](../../reports/voran_index/20261230T184002668180Z/voran_right_fit.obj) moves
104 of 2,926 welded positions and adjusts 183 normals relative to the
[earlier mesh](../../reports/voran_side_fit/20261230T174628120769Z/voran_right_fit.obj).
Maximum movement was 9.75 mm on the back of the hand. Both wrists, all
thumb vertices, the left hand and the distal index stay in place. The
first two index section centres moved 0.30 and 0.38 mm. The remaining
centres are unchanged. The five reshaped sections farther down the index
only moved above the contact surface, by at most 2.19 mm. Both hands
retain their original 5,848 triangles, UVs and vertex order.

The [surface check](../../authoring/ranged_weapons/README.md#voran-fitted-hands)
samples the upper right silhouette every 0.125 mm and compares adjacent
2 mm chords. It excludes the thumb behind the slide at the index. The
registered eye view tests each hand separately against the mounted pistol.
Neither hand gained or lost a visible pixel at 1672 × 941. Shading and
surface depth can still change within those outlines. In the 850 × 699
right panel of the grip comparison, the mean absolute change from the
[previous render](../../reports/voran_knuckle/20261230T172738986539Z/fit-compare.jpg)
was 0.41 per 8-bit RGB channel. Against the reference panel the difference
was 9.69 before and 9.72 after. These measurements include the pistol
and background.

| Measurement | Previous grip | Smooth profile |
| --- | --- | --- |
| Largest side turn over index | 51.31° | 11.43° |
| Largest side turn through wrist | 52.68° | 8.62° |
| Largest distance to 3D web guide | 8.485 mm | 6.170 mm |
| Right knuckle differences from the reference mask | 7 px | 7 px |
| Both hands, reference mask intersection over union | 99.078% | 99.078% |

The [mounted check](../../reports/voran_side_fit/20261230T175936179676Z/console.log)
passed for both hands and the pistol. The geometry check found no
self-intersection, inverted faces or crossings between meshes. The unbent
pair passed the mirror, weight, UV, winding and ten digit checks.
On edges touching the revised faces, the largest ratio of edge length to
F267 rose from 2.03 to 2.37. Inspect the stretched skin in motion before
binding. Trigger contact, reload and visual approval remain open.

The [protected cost check](../../authoring/ranged_weapons/review_voran.py)
uses `cost --side-fit --isolated-render` at 1920 × 1080 with the same
camera and lighting. Timings are milliseconds for one installation and
90 measured frames after 24 warm-up frames.

| Study | CPU median / p95 | GPU median / p95 | Install | Peak working set in bytes |
| --- | --- | --- | --- | --- |
| [Earlier grip A](../../reports/voran_side_fit/20261230T174628120769Z/run.json) | 0.235 / 0.388 | 0.822 / 0.845 | 148.2 | 1,180,811,264 |
| [Earlier grip B](../../reports/voran_side_fit/20261230T174638163027Z/run.json) | 0.202 / 0.269 | 0.822 / 0.84 | 117.8 | 1,179,738,112 |
| [Smooth profile A](../../reports/voran_side_fit/20261230T180006418734Z/run.json) | 0.199 / 0.223 | 2.511 / 2.517 | 115.2 | 1,177,882,624 |
| [Smooth profile B](../../reports/voran_side_fit/20261230T180016093264Z/run.json) | 0.196 / 0.22 | 2.504 / 2.512 | 165.3 | 1,178,705,920 |
| [Earlier grip C](../../reports/voran_side_fit/20261230T180737458920Z/run.json) | 0.309 / 0.376 | 2.445 / 9.287 | 129.1 | 1,179,246,592 |
| [Smooth profile C](../../reports/voran_side_fit/20261230T180748399593Z/run.json) | 0.222 / 0.322 | 2.375 / 2.728 | 130.6 | 1,180,188,672 |
| [Earlier grip D](../../reports/voran_side_fit/20261230T180759402338Z/run.json) | 0.223 / 0.335 | 2.443 / 2.731 | 131.4 | 1,179,320,320 |
| [Smooth profile D](../../reports/voran_side_fit/20261230T180809984059Z/run.json) | 0.233 / 0.355 | 2.377 / 2.727 | 151.8 | 1,179,881,472 |

All eight runs drew 31 objects in 31 draws, with 17,692 primitives,
28,688,852 GPU buffer bytes, a retained installation of 441,546 bytes,
a timed memory delta of 860 bytes and a peak static allocation of
670,161,007 bytes. The counter does not capture individual allocation
calls. The first two new GPU medians were higher than both controls.
Runs C and D alternated the previous and current right OBJ in a single
exclusive session. The earlier mesh also ran at higher GPU times during
that session. The revised mesh had slightly lower GPU medians in both
pairs. The results vary across sessions and the control C tail includes
a spike. CPU time and installation cost also vary. Keep the study local
and uncommitted. Repeat against F267 under comparable GPU conditions
and verify the bound hand in motion before considering gameplay use.

### VORAN outer knuckle

**Local static study for visual review, 2026-12-30.** The outside
of the right index base now has a rounder profile. The
[rounded mesh](../../reports/voran_side_fit/20261230T174628120769Z/voran_right_fit.obj) moves
41 of 2,926 welded vertices and updates 77 normals. The largest displacement
from the [web fit](../../reports/voran_knuckle/20261230T165612162302Z/voran_right_fit.obj) is 5.27 mm.
The two thumb pads and nails, support hand, wrist frames, finger curl,
slide, camera, lights, UVs and [67 guides](#voran-grip-guides) stay in place.
The change preserves both sets of 5,848 triangles.

- [Pistol reference and revised grip](../../reports/voran_knuckle/20261230T172738986539Z/fit-compare.jpg)
  use the same crop. The [outer knuckle close-up](../../reports/voran_knuckle/20261230T172111495929Z/voran-knuckle.jpg)
  shows the reference, previous web fit and new mesh side by side.
- The [thumb detail](../../reports/voran_knuckle/20261230T172738986539Z/fit-detail.jpg),
  [full view](../../reports/voran_knuckle/20261230T172738986539Z/fit-eye.jpg) and
  [guide overlay](../../reports/voran_knuckle/20261230T172738986539Z/fit-overlay.jpg)
  use the original pistol textures. Wrist creases and forearm hair are
  stronger here than in the reference.
- Compare the [primary](../../reports/voran_knuckle/20261230T172758553308Z/voran-right.jpg)
  and [support](../../reports/voran_knuckle/20261230T172758553308Z/voran-left.jpg) boards
  from the back, palm, thumb edge, little edge and fingertips, with
  the pistol visible and hidden. The primary index base still looks
  angular and light from the thumb edge. The [mounted check](../../reports/voran_knuckle/20261230T172738986539Z/console.log)
  found no intersections with the pistol or between hands. Neither
  surface crossed itself in the [geometry check](../../authoring/ranged_weapons/README.md#voran-fitted-hands).
- The [editable scene](../../reports/voran_knuckle/20261230T172748100526Z/VORAN_Fitted.scn)
  keeps the hand maps at source resolution and embeds the pistol maps
  at 1K. The [first reload](../../reports/voran_knuckle/20261230T172748100526Z/fit-reopened.jpg)
  and [independent reload](../../reports/voran_knuckle/20261230T172825752793Z/fit-reopened.jpg)
  produced identical JPEGs. Godot [verified](../../reports/voran_knuckle/20261230T172825752793Z/console.log)
  the mesh arrays, frame transforms, materials, lens and all 67 curves
  without external resources.

The [surface check](../../authoring/ranged_weapons/check_voran_fit.py)
projects the triangles at 1672 × 941 with the pistol present. It measures
the knuckle in columns 1200 through 1289 and rows 600 through 745. All
66 changed silhouette pixels are inside that area. The check compares
the directions of consecutive 3-pixel-high sections of the outside edge
at quarter-pixel intervals. These measurements describe a single view.

| Measure | Previous web fit | Rounded knuckle |
| --- | --- | --- |
| Knuckle mask differences in pixels | 67 | 7 |
| Knuckle mask intersection over union | 99.046% | 99.900% |
| Largest change of direction | 31.41° | 20.37° |
| Right profile distance to guides, p95 / max in pixels | 1.34 / 2.18 | 1.27 / 1.56 |
| Both hands, whole view | 99.026% | 99.078% |

The palm overlap is unchanged in every checked row. The largest distance
from the 3D web guide to the right mesh remains 8.485 mm. Both nails are
visible. The construction check passed for both unbent hands and all ten
digits. The fit checks keep each thumb, the index beyond its first two
rings and every other finger fixed relative to the web fit. Some triangles
at the base of the index remain stretched. Check this area in motion before
binding the pose into the playable character.

The first [rounding pass](../../reports/voran_knuckle/20261230T170508750625Z/voran-knuckle.jpg)
softened the outline but left a red strip along the side. The
[second](../../reports/voran_knuckle/20261230T170926805317Z/voran-knuckle.jpg)
extended the soft web finish too far across the back of the hand. The
[third](../../reports/voran_knuckle/20261230T171053010934Z/voran-knuckle.jpg)
narrowed it. The [fourth](../../reports/voran_knuckle/20261230T171142125646Z/voran-knuckle.jpg)
restored contrast in the fold and damped the diagonal pattern at grazing
angles. The [fifth](../../reports/voran_knuckle/20261230T171437579406Z/voran-knuckle.jpg)
redistributed the surface under the same outline. The largest ratio of
edge length to the incoming F267 pose around the index base went from
2.26 in the web fit to 2.20 in the first rounded trial and 2.03 in this
mesh. The [sixth pass](../../reports/voran_knuckle/20261230T171642908385Z/voran-knuckle.jpg)
moved filtering after the bump derivatives and exposed a sharp light
transition at the crown. The [selected finish](../../reports/voran_knuckle/20261230T172111495929Z/voran-knuckle.jpg)
interpolates that light over the knuckle in the fitted hand frame. It
keeps the previous control and the reference visible alongside the new mesh.

For a colour check, take the same 60 × 60 sample from each 600 × 480
panel of the selected JPEG. Use columns 370 through 429 and rows 350
through 409 relative to each picture, excluding the label and margins.
This is the lower knuckle at reference coordinates (1234, 694) through
(1257, 717). The mean absolute difference from the reference over all
three 8-bit channels falls from 26.39 to 5.14. This is a local check of the
dark strip under the review light. It does not measure other angles.

The [right profile](../../reports/voran_right_side/20261230T173655202251Z/voran-right-profile.jpg)
and [closer rear-right view](../../reports/voran_right_side/20261230T173655202251Z/voran-right-knuckle.jpg)
show both hands on the saved pistol. The orthographic profile looks
along the negative X axis from the player's right. The closer view uses
perspective. The [camera check](../../reports/voran_right_side/20261230T173655202251Z/side_review.gd)
turns the studio lights with the lens and checks the wrist and pistol
transforms. Neither angle has a matching supplied reference. Both show
two peaks above the base of the index and a step behind them. See the
[next pass](#voran-smooth-right-profile) for the updated contour.
The [receipt](../../reports/voran_right_side/20261230T173655202251Z/run.json)
records the scene hash and both pictures.

The [cost check](../../authoring/ranged_weapons/review_voran.py) uses
`cost --knuckle --isolated-render` at 1920 × 1080 with the same camera
and lighting for 24 warm-up and 90 timed frames. Times are milliseconds.
Installation is measured once per run. A second pair of samples on each
version retains the GPU spike in control B for comparison.

| Study | CPU median / p95 | GPU median / p95 | Install | Peak working set in bytes |
| --- | --- | --- | --- | --- |
| [Previous A](../../reports/voran_knuckle/20261230T165612162302Z/run.json) | 0.197 / 0.229 | 0.822 / 0.841 | 121.5 | 1,171,689,472 |
| [Previous B](../../reports/voran_knuckle/20261230T165620622070Z/run.json) | 0.192 / 0.209 | 0.868 / 6.708 | 113.6 | 1,172,504,576 |
| [Previous C](../../reports/voran_knuckle/20261230T170409243438Z/run.json) | 0.206 / 0.274 | 0.821 / 0.836 | 147.8 | 1,173,262,336 |
| [Previous D](../../reports/voran_knuckle/20261230T170417841809Z/run.json) | 0.207 / 0.328 | 0.86 / 0.944 | 158.7 | 1,172,680,704 |
| [Rounded A](../../reports/voran_knuckle/20261230T172807607249Z/run.json) | 0.197 / 0.25 | 0.822 / 0.84 | 113.9 | 1,179,033,600 |
| [Rounded B](../../reports/voran_knuckle/20261230T172816552856Z/run.json) | 0.192 / 0.222 | 0.824 / 0.843 | 122.5 | 1,178,361,856 |
| [Rounded C](../../reports/voran_knuckle/20261230T173454174426Z/run.json) | 0.195 / 0.215 | 0.822 / 0.856 | 121.4 | 1,178,439,680 |
| [Rounded D](../../reports/voran_knuckle/20261230T173502175166Z/run.json) | 0.198 / 0.264 | 0.865 / 0.885 | 119.4 | 1,180,082,176 |

All eight checks used 31 visible objects, 31 draws, 17,692 primitives,
28,688,852 GPU buffer bytes and a timed memory delta of 860 bytes.
Each installation creates two hand meshes and two shader materials.
The retained allocation rose from 397,443 to 441,546 bytes. Peak static
memory went from 666,719,343 to 670,133,210 bytes. Sampled working sets
also rose. The counters do not report all allocator calls. Both CPU
and GPU medians overlap the control range. Keep this study local and
uncommitted. Before integration, measure shader and material setup
allocations separately and recheck timing and memory against both
the web fit and F267. Trigger contact, reload and motion remain open.

### VORAN right thumb web

**Local static study for visual review, 2026-12-30.** The revision
reshapes the right thumb web and the base of the index finger beside
the slide. The support OBJ, both wrist transforms, right thumb joints,
nail positions, camera, lights, pistol and [67 guides](#voran-grip-guides)
are unchanged. The web uses a softer transition in the existing skin
material and smooth normals across the stretched palm chart.

- [Reference and revised grip](../../reports/voran_web/20261230T165140242880Z/fit-compare.jpg)
  share the same crop. The [web detail](../../reports/voran_web/20261230T164925765803Z/voran-web.jpg)
  places the reference, previous fit and new mesh side by side.
- [Both thumbs](../../reports/voran_web/20261230T165140242880Z/fit-detail.jpg),
  [player view](../../reports/voran_web/20261230T165140242880Z/fit-eye.jpg) and
  [F267, revised fit and guide overlay](../../reports/voran_web/20261230T165140242880Z/fit-overlay.jpg)
  show the same static assembly. The [support](../../reports/voran_web/20261230T165158496204Z/voran-left.jpg)
  and [primary](../../reports/voran_web/20261230T165158496204Z/voran-right.jpg) boards check each
  surface from five directions.
- The [previous web scene](../../reports/voran_web/20261230T165148245540Z/VORAN_Fitted.scn)
  contains both hand meshes. [Reloading the bake](../../reports/voran_web/20261230T165148245540Z/console.log)
  checks the mesh arrays, transforms, guide points and camera against
  the [source assembly](../../authoring/ranged_weapons/README.md#voran-fitted-hands).
  The [saved view](../../reports/voran_web/20261230T165148245540Z/fit-reopened.jpg) uses compact
  1K pistol maps. The comparison sheets use the original pistol textures.
  A [separate Godot process](../../reports/voran_web/20261230T165232907738Z/run.json)
  reopened the authoring copy, verified all 67 curves and reproduced the
  [same image](../../reports/voran_web/20261230T165232907738Z/fit-reopened.jpg) byte for byte.

The [surface check](../../authoring/ranged_weapons/check_voran_fit.py)
uses the original [fitted right OBJ](../../reports/voran_web/20261230T155921642157Z/voran_right_fit.obj)
as a control. It projects the actual triangles with pistol occlusion at
1672 × 941. The web mask covers columns 1124 through 1231 and rows
567 through 660, including the corner of the backplate. This measures
the outline in one view. The depth check measures the nearest triangle
on the right hand for each of the 97 points of `R_Edge_Web`.

| Measure | Previous fit | Revised web |
| --- | --- | --- |
| Mismatched pixels in the web area | 439 | 164 |
| Web mask intersection over union | 89.160% | 95.950% |
| Both hands, whole view | 98.724% | 99.026% |
| Web distance in mm, median / p95 / max | 0.649 / 10.504 / 12.140 | 0.509 / 7.154 / 8.485 |
| Outer right profile p95 in pixels | 2.00 | 1.34 |

The web still falls short of guide point 88, which sits 0.39 mm from
the pistol. Of the 164 remaining mask differences, 62 occur in two
columns at the visible edge of the slide. The top of the web still
turns more sharply than in the reference. From the thumb edge, the
index base looks angular and has a lighter patch. The mesh remains closed
with 2,926 welded vertices and 5,848 triangles per hand. The
[mounted check](../../reports/voran_web/20261230T165140242880Z/console.log) found no crossings with
the pistol or between hands. Neither mesh crossed itself. The palm
overlap has the same edge in every checked row. Some triangles around
the web and index are stretched. Verify deformation, trigger contact
and reloading separately before using the pose in motion.

The [first](../../reports/voran_web/20261230T161648788296Z/voran-web.jpg) and
[second](../../reports/voran_web/20261230T161753973611Z/voran-web.jpg) trials raised a point.
The [third](../../reports/voran_web/20261230T162222554831Z/voran-web.jpg) exposed a dark diagonal
fold. The [fourth](../../reports/voran_web/20261230T163358149501Z/voran-web.jpg) left a ledge.
The [fifth](../../reports/voran_web/20261230T163943279607Z/voran-web.jpg) moved the palm edge
in 23 rows. The [sixth pass](../../reports/voran_web/20261230T164428000094Z/voran-web.jpg)
restored those rows and gave the fewest mask differences, 159. The
last edit exposes the bevel on the pistol at a cost of five extra
mismatched pixels and preserves that overlap.

The protected 1920 × 1080 cost checks use the same static view and
lighting, 24 warm-up frames and 90 timed frames. Times are milliseconds.
Installation is a single authoring step. Peak working set is sampled.

| Study | CPU median / p95 | GPU median / p95 | Install | Peak working set in bytes |
| --- | --- | --- | --- | --- |
| [Previous A](../../reports/voran_web/20261230T155921642157Z/run.json) | 0.198 / 0.237 | 0.813 / 0.827 | 142.3 | 1,167,765,504 |
| [Previous B](../../reports/voran_web/20261230T160007589102Z/run.json) | 0.208 / 0.364 | 0.853 / 0.888 | 133.5 | 1,168,855,040 |
| [Revised A](../../reports/voran_web/20261230T165207800608Z/run.json) | 0.284 / 0.448 | 0.868 / 0.901 | 143.7 | 1,171,070,976 |
| [Revised B](../../reports/voran_web/20261230T165216956084Z/run.json) | 0.215 / 0.39 | 0.821 / 0.844 | 118.7 | 1,172,918,272 |

All four drew 31 objects in 31 draws with 17,692 primitives. The
GPU buffer remained at 28,688,852 bytes and the timed memory delta
at 860 bytes. Static peak rose from 665,084,175 to 666,715,415 bytes,
with 397,443 bytes retained at installation versus 375,965. These
totals do not count allocations. Each cost receipt records one clean
process sample inside a reserved slot. The launcher writes the receipt
before the closing sample. The revised trials shared the reservation
with the other sequential checks. GPU results overlap and both CPU
medians rose. Keep this study local and uncommitted. Before integration,
compare moving the skin falloff to the vertex stage on the same poses,
measure allocations and recheck colour from the first-person and side
views. Check again in motion before changing play.

### VORAN fitted hands

**First static fit, 2026-12-30.** The [right web review](#voran-right-thumb-web)
continues this study. The
[two editable meshes and checks](../../authoring/ranged_weapons/README.md#voran-fitted-hands)
use the original F267 mounts and both Supply227 hand charts. The
[67 guide curves](#voran-grip-guides) set the thumb directions, nail
positions, overlap and wrist widths. The visible right web still has a
sharper corner by the slide than the reference. Check the right index
knuckle from above and the shadow between the palms before rigging.
The source survivor, pistol, gameplay and KORVEN take are unchanged.

- [Reference and fitted hands](../../reports/voran_fit/20261230T153727667840Z/fit-compare.jpg)
  use the same crop. The [thumb detail](../../reports/voran_fit/20261230T153727667840Z/fit-detail.jpg)
  shows both nail plates and the web. The [whole view](../../reports/voran_fit/20261230T153727667840Z/fit-eye.jpg)
  shows the same registration at player scale.
- [F267, fitted hands and projected guides](../../reports/voran_fit/20261230T153727667840Z/fit-overlay.jpg)
  share the same camera and light setup. Teal marks the support hand and
  gold marks the primary hand. Changes include both shape and shading.
- The [support](../../reports/voran_fit/20261230T153743491361Z/voran-left.jpg)
  and [primary](../../reports/voran_fit/20261230T153743491361Z/voran-right.jpg)
  boards show back, palm, both edges and fingertips. Compare 05B and
  Supply227 with the bare fit, mounted fit and guides over the surface.
- The [first saved scene](../../reports/voran_fit/20261230T154527944596Z/VORAN_Fitted.scn)
  includes the camera, lights, pistol, both hands and hidden curves.
  The [reopened view](../../reports/voran_fit/20261230T154527944596Z/fit-reopened.jpg)
  uses compact 1K pistol maps. The direct comparison above uses the
  original pistol textures. Both use the same hand geometry.

The [independent check](../../authoring/ranged_weapons/check_voran_fit.py)
projects the actual saved triangles at 1672 × 941, including pistol
occlusion. Intersection over union of the combined hand mask with the
reference skin mask rose from 87.920% to 98.724%. The 95th percentile
distances to the left edge, overlap and right edge guides were 1.61,
1.15 and 2.00 px in their sampled rows. These measure this silhouette
only. The thumbnail guide curves were at most 1.42 and 1.16 mm from
the fitted surfaces. The terminal 97 points of each thumb retained
their pairwise distances. Base to tip, the measured link lengths were
22.864, 22.244, 20.122 mm on the left and 22.431, 22.248, 20.184 mm on
the right. Thumb tip offsets from the guide axes were 2.15 and 2.91 mm.

For a separate depth check, measure each guide vertex against its nearest
hand triangle in pistol space with `static_clearance.nearest`. The table
gives median and maximum distances in millimetres. Each distal sample
combines the IP, pulp and tip rings, 48 points per ring. The web row
includes all 97 points of `R_Edge_Web`.

| Guide | F267 median / max | Fitted median / max |
| --- | --- | --- |
| Left distal thumb | 4.56 / 9.25 | 0.66 / 1.50 |
| Right distal thumb | 4.02 / 7.63 | 0.48 / 1.63 |
| Right thumb web | 5.36 / 23.32 | 0.65 / 12.14 |

The largest web discrepancy is beside the slide at guide vertex 88
(zero-based). The point lies 0.39 mm from the pistol. Pulling the nearby
web and index root toward the last 24 points in memory caused pistol
intersections in all twelve trials, using radii of 8, 13 and 18 mm at
33%, 67%, 100% and 115% strength. The next pass adjusted the web and
index base together.

Each wrist-local OBJ has 2,926 welded positions, 8,772 paired edges and
5,848 triangles. Neither surface crossed itself, the other hand or the
pistol. The [mounted Godot check](../../reports/voran_fit/20261230T153727667840Z/console.log)
also found zero pair and pistol crossings after restoring 3,087 split
vertices per side. The seven rear grip gaps ranged from 3.27 to 6.08 mm.
Both upper and lower groups had a sample within 4 mm. The right index
tip retained its original rest position, 3.74 mm from the trigger at
row 33. Contact during a press and finger clearance during reload still
need separate animated checks. Some web triangles remain stretched.

The [first fit](../../reports/voran_fit/20261230T145801568199Z/fit-compare.jpg)
left a gap between the palms. The [next attempt](../../reports/voran_fit/20261230T150356874956Z/console.log)
missed rear seating, and [the following attempt](../../reports/voran_fit/20261230T150555622081Z/console.log)
crossed the back pad. The [reseated version](../../reports/voran_fit/20261230T151005498118Z/fit-compare.jpg)
had bright nails and pinching. The [finger check](../../reports/voran_fit/20261230T151811802147Z/console.log)
then rejected a palm correction that moved two curled fingers.
The [first hair pass](../../reports/voran_fit/20261230T152350379346Z/fit-compare.jpg)
was too regular. The [second](../../reports/voran_fit/20261230T152517388359Z/fit-compare.jpg)
still had a stretched index root in the
[right view](../../reports/voran_fit/20261230T152749019888Z/voran-right.jpg).
The [rounder index](../../reports/voran_fit/20261230T153308628221Z/fit-compare.jpg)
preceded the last redistribution of tension across the web.

The [first scene check](../../reports/voran_fit/20261230T153902674117Z/console.log)
failed before packing. After preserving the exact hand arrays the
[saved scene](../../reports/voran_fit/20261230T154148225119Z/console.log)
lost the wrist transform in the skin shader. A
[repeat](../../reports/voran_fit/20261230T154437543936Z/console.log)
measured up to 431 mm of drift in shading coordinates. Storing the mat4
as a Godot `Projection` preserved both frames. The
[reload check](../../reports/voran_fit/20261230T154527944596Z/console.log)
verified both mesh arrays, the guide points and camera, and found no
external dependencies. After the fix, the
[fresh comparison](../../reports/voran_fit/20261230T155320475747Z/fit-compare.jpg)
matched the original comparison byte for byte. A separate Godot process
[loaded the authoring copy](../../reports/voran_fit/20261230T155338712444Z/run.json)
and reproduced the [saved view](../../reports/voran_fit/20261230T155338712444Z/fit-reopened.jpg)
with an identical image hash.

The static render comparison uses the unchanged 1920 × 1080 camera,
24 warm-up frames and 90 timed frames. Initial F267 GPU medians were
[0.732](../../reports/voran_fit/20261230T145207391267Z/console.log) and
[0.748 ms](../../reports/voran_fit/20261230T145253854786Z/console.log).
The following repeats reserved the profiling slot. Timings are viewport
CPU and GPU medians and 95th percentiles in milliseconds.

| Study | CPU | GPU | Sampled peak working set in bytes |
| --- | --- | --- | --- |
| [F267 A](../../reports/voran_fit/20261230T153807099284Z/run.json) | 0.198 / 0.214 | 1.268 / 2.139 | 1,167,716,352 |
| [F267 B](../../reports/voran_fit/20261230T153817535954Z/run.json) | 0.201 / 0.331 | 0.772 / 0.780 | 1,168,416,768 |
| [Fitted A](../../reports/voran_fit/20261230T153835067695Z/run.json) | 0.211 / 0.365 | 0.856 / 0.867 | 1,169,080,320 |
| [Fitted B](../../reports/voran_fit/20261230T153848030189Z/run.json) | 0.201 / 0.241 | 0.855 / 0.866 | 1,167,544,320 |

All four drew 31 objects in 31 draws with 17,692 primitives. Static
peak memory was 665,059,744 bytes and the timed memory delta was 860
bytes. These are memory totals, not allocation counts. Installing the
two OBJs in the authoring tool took 130.7 and 120.4 ms once, retaining
375,965 bytes each run. Buffer storage rose from 28,589,908 to 28,688,852
bytes. The first F267 repeat was noisy and the detailed fit cost more GPU
time than the other three F267 captures. Keep the study local. Before
integration, check a cheaper skin material and bind data against the
same geometry and compare real animation and gameplay costs separately.

### VORAN grip guides

**Authoring targets awaiting review, 2026-12-30.** The
[saved F267 view](../../reports/voran_still/20261230T141946673700Z/VORAN-F267.jpg)
still has a low left thumb, a right thumbnail turned out of view and a
gap at the web below the slide. The [67 editable curves](../../authoring/ranged_weapons/README.md#voran-grip-guides)
cover both hands. The pose, camera profile, skin and gameplay are unchanged.

- [Reference, current grip and thumbnail detail](../../reports/voran_guides/20261230T143814564049Z/voran-guides.jpg)
  shows the raised support thumb in teal and the overlapping primary thumb in gold.
  The [two overlays](../../reports/voran_guides/20261230T143814564049Z/voran-match.jpg)
  show the same contours on the image and the existing hands.
- [Left](../../reports/voran_guides/20261230T143755454487Z/voran-left.jpg)
  and [right](../../reports/voran_guides/20261230T143755454487Z/voran-right.jpg)
  each compare five angles of 05B, Supply227, F267 alone, F267 mounted
  and the construction lines over the unmodified hand. Concealed fingers
  follow F267. Depth estimates need checking again on the posed mesh.

The comparison camera was registered using only the sights. Front,
rear left and rear right residuals were 0.23, 1.03 and 0.62 pixels at
1672 × 941. The distance from the detected outer skin edge to the
projected curve reached 1.47 px on the left across 370 rows and 1.35 px
on the right across 360 rows. The median distance to the dark line between
the hands was 0.41 px in a ±7 px search band. These numbers measure the
guide projection in this view. The image cannot establish 3D contact.

The first construction crossed the slide at the web and sank parts of
the nail outlines into the pads. The revised web clears the slide and each
nail sits on the near half of its distal pad. All three measured lengths
per thumb are preserved. No guide segment pierces the pistol. In Godot
the mounted wrist files agree with the paired set within 0.00003 mm.
The [first render](../../reports/voran_guides/20261230T143335891557Z/run.json)
failed on an inherited script name. After renaming it, the
[first comparison](../../reports/voran_guides/20261230T143518595508Z/run.json)
and [repeat](../../reports/voran_guides/20261230T143814564049Z/run.json)
produced identical JPEGs. Review images stay local to their receipts.

The [fitted study](#voran-fitted-hands) now uses these curves. The
original F267 review and target measurements remain here for comparison.

### KORVEN motion

**Approved authoring checkpoint, 2026-12-30.** The maintainer approved
the [iron](../../authoring/ranged_weapons/KORVEN_K20_Iron.scn) and
[Holo](../../authoring/ranged_weapons/KORVEN_K20_Holo.scn) study for commit
and push. This approval covers the existing K20 grip and the first
action after the [narrower thumb-pad baseline](#korven-thumb-pad) in
`c6d5f364`. [The workbench](../../authoring/ranged_weapons/README.md#korven-motion)
contains the timing, reproduction commands and
[provenance](../../authoring/ranged_weapons/NOTICE.md#korven-rig-and-action).
The take covers idle, sight alignment, four automatic shots at frames
132, 138, 144 and 150, recovery and a return to the bind pose at 300.
The films have 300 frames at 60 fps. Their first decoded burst transient
is at 2.19925 s, with the first flash at 2.20000 s.

| Local evidence | Review |
| --- | --- |
| [Iron sights](../../reports/korven_motion/20261230T135731759018Z/korven-film.mp4) · [Godot scene](../../reports/korven_motion/20261230T135632561146Z/KORVEN_K20.scn) | [Eight frames](../../reports/korven_motion/20261230T140252984915Z/sequence.jpg) and [full eye](../../reports/korven_motion/20261230T140252984915Z/reopened.jpg) after reopening. |
| [Holo](../../reports/korven_motion/20261230T135023300840Z/korven_holo-film.mp4) · [Godot scene](../../reports/korven_motion/20261230T135229576012Z/KORVEN_K20.scn) | [Eight frames](../../reports/korven_motion/20261230T140238269668Z/sequence.jpg) and [full eye](../../reports/korven_motion/20261230T140238269668Z/reopened.jpg) after reopening. |
| [Support close-up](../../reports/korven_motion/20261230T140554933067Z/korven_holo-detail.mp4) | The side camera follows the fore-end. Check thumb, heel and wrist relative to the handguard throughout the action. |
| [Support](../../reports/korven_motion/20261230T140238269668Z/support.jpg) · [Primary](../../reports/korven_motion/20261230T140238269668Z/primary.jpg) | Back, palm, thumb edge, little edge and fingertips. Compare the 05B and fitted sources with idle, firing, rifle mounted and return. |

**Grip and contact.** Each hand uses an 18-bone Skeleton3D with a Skin.
The meshes keep 11,070 left vertices and 3,087 right vertices. The
[unrigged bind sample](../../reports/korven_motion/20261230T133920296090Z/run.json)
and [motion sample](../../reports/korven_motion/20261230T135301267073Z/run.json)
have identical `hands.bin` bytes. The wrist transforms remain fixed to
the rifle. Forearms articulate, the free surface of the left thumb pad
compresses up to 0.32 mm and three right index joints curl. Joint
deformation restores the rest surface within 0.00001 mm.

[The independent check](../../authoring/ranged_weapons/verify_korven.py)
reconstructs the uploaded weights and bone matrices at all 301 samples.
It found no new triangle crossings within or between hands, or against
the rifle, moving bolt or trigger. The maximum measured change in digit
arc length was 0.017 mm left and 0.077 mm right. This is a sampled check.
It does not prove continuous clearance or finger contact.

**Still open.** The right index chain is 77.2 mm. Its first joint is
87.7 mm from the nearest trigger surface at rest and 84.4 mm away when
the trigger is pulled. The fingertip samples
are 35.0 mm away in idle and 20.9 mm away when firing. See the [early
trigger-side view](../../reports/korven_motion/20261230T134547805912Z/index-132.jpg).
The trigger moves independently. A closer right-hand fit needs a separate
pose change and another clearance review. Preserve the existing grip as
requested. The take leaves the shared survivor, reload and gameplay alone.

**Playback checks.** The final [iron](../../reports/korven_motion/20261230T140735586591Z/console.log)
and [Holo](../../reports/korven_motion/20261230T140834161641Z/console.log)
timing checks counted four discharges and four bolt cycles in 301 samples.
Both scenes bundle their dependencies. The saved
[Holo](../../reports/korven_motion/20261230T135229576012Z/run.json)
and [iron](../../reports/korven_motion/20261230T135632561146Z/run.json)
scenes preserve the 77 tracks and 2,833 keys, with one embedded stereo
burst. Comparing 300 frames and 13 non-sequential seeks gave a maximum
position difference below 0.00015 mm. The independent camera checks
measured less than 0.0001 pixel of aim offset at frame 120. The initial
bake checks warned about setting autoplay on a live node and reported
34 objects still live at exit after repeated seeks.
The [in-memory recheck](../../reports/korven_motion/20261230T140348792430Z/console.log)
sets autoplay before mounting and mutes only the inspection copy.
The [saved Holo](../../reports/korven_motion/20261230T140933588994Z/console.log)
and [saved iron](../../reports/korven_motion/20261230T141036401011Z/console.log)
also autoplayed through a complete loop in fresh processes without
warnings or manual seeks. Both activated the camera, moved the index,
showed the flash and four cases, and reached −10.26 dB on the dummy
audio bus. The first sample after wrap was within 0.00042 mm of rest.
The [iron](../../reports/korven_motion/20261230T141338353824Z/run.json)
and [Holo](../../reports/korven_motion/20261230T141418141045Z/run.json)
playback checks also passed from the approved authoring files with no
local bake receipt or fitted character as input.

**Rejected passes.** The [first script](../../reports/korven_motion/20261230T134451979934Z/console.log)
collided with the engine easing function. The [first sight hold](../../reports/korven_motion/20261230T134547805912Z/console.log)
still drifted before the brace ramp was corrected. A [backward seek](../../reports/korven_motion/20261230T135151268564Z/console.log)
could leave the flash on. Visibility now samples the current time.
The [wide side view](../../reports/korven_motion/20261230T135940825695Z/korven_holo-detail.mp4)
exposes the cut ends of the first-person arms and is for diagnosis only.

#### Measured cost

Each isolated Holo run warms 24 samples then takes the same 300 frames
using the same camera, bolt, effects and shot schedule. The controls
keep both hands rigid. The two rigged runs change wrist, pad and index
geometry. These figures measure procedural pose updates and rendering,
not an in-game budget or the standalone player's load cost.

| Receipt | Pose CPU total µs | Render CPU median / p95 ms | GPU median / p95 ms | Process CPU s | Sampled peak working set B |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Rigid A](../../reports/korven_motion/20261230T135312462007Z/run.json) | 27,882 | 0.372 / 0.507 | 3.720 / 4.320 | 6.500 | 1,150,124,032 |
| [Rigid B](../../reports/korven_motion/20261230T135330522628Z/run.json) | 27,749 | 0.371 / 0.482 | 3.699 / 5.419 | 7.625 | 1,151,197,184 |
| [Rig A](../../reports/korven_motion/20261230T135433228529Z/run.json) | 34,438 | 0.380 / 0.499 | 3.692 / 4.489 | 7.453 | 1,150,730,240 |
| [Rig B](../../reports/korven_motion/20261230T140449659899Z/run.json) | 33,032 | 0.377 / 0.457 | 3.692 / 4.283 | 7.406 | 1,151,234,048 |

All four runs drew 28,077 calls and 10,026,530 primitives. The rig writes
six bones per frame, 1,944 updates with warmup, with zero mesh rebuilds.
Bind took 141–147 ms for support and 9.8–10.2 ms for primary. The two
binds retained 9,944,842 and 2,794,338 bytes in the authoring process.
During the measured action, the static memory delta rose from 3,991,915
to 4,038,166–4,038,230 bytes, with net object count changes of +5 and +3
respectively. The engine reported peaks of 650,380,414 and 650,380,310
bytes. Render buffers rose from 29,097,848 to 30,384,104 bytes.
Transient allocation counts remain unmeasured.

Pose CPU increased about 17–22 µs per frame. GPU results are within
control noise. Keep this approved authoring checkpoint isolated. Before player use,
measure the saved scene in the intended first-person rig, including
allocation counts, equivalent visible outputs, full-body costs and
contacts in motion. The prior reload defect remains open.

### KORVEN thumb pad

**Open for visual review, 2026-12-30.** The previous sculpt left a shelf
under the thumb and a hollow above the heel. The [rounded surface](../../authoring/ranged_weapons/korven_palm.obj)
joins the pad to the heel in 3D. A separate [set of six curves](../../authoring/ranged_weapons/korven_thenar.obj)
narrows just the area marked by the maintainer. The three cross-sections
and three lengthwise curves stay in the left wrist frame. Both static
variants retain the K20 pose, right hand, forearm, rifle and cameras.
See the [review commands](../../authoring/ranged_weapons/README.md#korven-support-hand-in-3d)
and [provenance](../../authoring/ranged_weapons/NOTICE.md#korven-left-hand-mesh).

| Private local evidence | What to compare |
| --- | --- |
| [Both sides with guides](../../reports/ranged_weapons/20261230T131209073756Z/korven-guide.jpg) | Full width, target on the current grip, narrower preview and untextured preview. Thumb above, fingers below. |
| [Full eye frame](../../reports/ranged_weapons/20261230T131209073756Z/korven-eye.jpg) | KORVEN Holo at 1920 × 1080 with the narrower pad. [Receipt](../../reports/ranged_weapons/20261230T131209073756Z/run.json) and [both rifles](../../reports/ranged_weapons/20261230T131209073756Z/console.log). |
| [Rebuild against reference](../../reports/ranged_weapons/20261230T130625912816Z/korven-guide.jpg) | Registered views of the old surface and rounded palm before narrowing. Lower heel softened since the [marked view](../../reports/ranged_weapons/20261230T130239722644Z/korven-eye.jpg). |
| [First round pad](../../reports/ranged_weapons/20261230T124536216843Z/korven-guide.jpg) | Too spherical. Further trials left a [dark crossing crease](../../reports/ranged_weapons/20261230T125208526770Z/korven-guide.jpg) and [grid noise](../../reports/ranged_weapons/20261230T125745750646Z/korven-guide.jpg). All three were rejected. |
| [First load failure](../../reports/ranged_weapons/20261230T124239796997Z/console.log) and [second](../../reports/ranged_weapons/20261230T124353639385Z/console.log) | The loader needed to preserve ten unindexed chart entries and handle the edge comment. |

The sight and receiver register the 383 × 326 crop to the fixed eye
view. The marked extent on the 1536 × 1024 sheet is approximately
(665, 205) to (818, 345). The [offline check](../../authoring/ranged_weapons/check_thenar.py)
projects the changed points before and after the edit to verify containment.
It measures triangle sections in millimetres in the pad frame. The section
widths change from 30.234 to 28.389 at the neck, 37.859 to 35.425 in the
middle and 42.300 to 39.550 at the heel. The [preview](../../authoring/ranged_weapons/thenar_width.gd)
moves 1,460 welded points (1,480 chart entries) by at most 1.6965 mm
across the pad. Length and depth stay fixed. All 258 curve samples fall
within 0.272 mm of the target. The photograph provides no depth data.

The rounded and narrow hands were closed with no self-crossings or rifle
crossings. Review included back, palm, both edges and fingertips in wrist
space, bare and fitted. Both assembled rifles passed on the private
desktop with zero hand-to-hand crossings. The palm clearance is 1.10 mm.
The nearest thumb surface and nearest thumb section are 0.24 and 0.33 mm
from the rifle. The index, middle, ring and little pad distances remain
0.58, 0.50, 0.50 and 0.69 mm. The eye sees all eight thumbnail samples
and six face centres. The mirrored GLB source check passed.

**Authoring costs.** Each camera sampled 15 frames after seven warmups.
The table gives median CPU / GPU milliseconds on the Holo, process CPU
seconds and sampled peak working set in bytes. Paired rows show control
then candidate under the same conditions. The first two controls preceded
exclusive guide runs. Compare candidate timings within a pair.

| Check and raw log | Eye | Finger side | Process CPU | Peak working set |
| --- | --- | --- | ---: | ---: |
| [Unchanged K20 A](../../reports/ranged_weapons/20261230T124100323081Z/console.log) | 0.395 / 2.442 | 0.258 / 4.579 | 8.219 | 1,144,852,480 |
| [Unchanged K20 B](../../reports/ranged_weapons/20261230T124120187377Z/console.log) | 0.316 / 2.443 | 0.299 / 4.352 | 7.969 | 1,145,831,424 |
| [K20 to rounded](../../reports/ranged_weapons/20261230T130625912816Z/console.log) | 0.293 / 0.962 → 0.294 / 1.091 | 0.299 / 1.537 → 0.266 / 1.797 | 8.250 | 1,148,747,776 |
| [Rounded to narrow](../../reports/ranged_weapons/20261230T131209073756Z/console.log) | 0.407 / 1.090 → 0.398 / 1.091 | 0.330 / 1.827 → 0.385 / 1.865 | 10.000 | 1,149,202,432 |

Refinement increases chart entries from 3,087 to 11,070 and triangles
from 5,848 to 21,538. The eye still takes 102 draws, with 18,422 to
34,112 primitives. The reverse view takes 48 draws, with 8,894 to 24,584
primitives. Both widths have the same counts. Collision candidates per
rifle went from 37,139 to 56,714 then 55,719, with 2,522, 3,178 and
3,178 narrow tests respectively. The two paired runs recorded buffer
usage of 29,253,896 and 29,711,636 bytes with both surfaces loaded.
Godot peaks were 649,984,352 and 649,986,464 bytes. Installing the rounded
surface took 209–412 ms per model, with up to 3,574,909 working bytes.
The logs record retained bytes, build and check times. Transient allocation
counts remain unknown. The added geometry costs more to draw and timing
evidence for the width change is mixed. The maintainer requested a snapshot
and push of this isolated study. Keep the preview out of gameplay.

**Still open.** The reverse fingernail angles and lower thumb creases
differ from the reference. The static study has no animation weights.
Only the separate K20 take above proceeds to motion. A paired GLB,
trigger contact, pickup, full-body checks and cost qualification remain.
No shared survivor, game or other weapon was changed by this study.

### KORVEN 3D guide

**Superseded by the rounded palm.** On 2026-12-30 the left support hand was
resculpted in wrist space with the K20 controls, fixed cameras and
right hand preserved. The editable [mesh](../../authoring/ranged_weapons/korven_left.obj)
and [construction curves](../../authoring/ranged_weapons/korven_guide.obj)
belong to the isolated [authoring study](../../authoring/ranged_weapons/README.md#korven-support-hand-in-3d).
See the [source record](../../authoring/ranged_weapons/NOTICE.md#korven-left-hand-mesh).
The two-view sheets include a private reference. Keep them within their
receipt-owned reports. No reference texture was applied to the hand.

| Local evidence | What it shows |
| --- | --- |
| [Handoff guide](../../reports/ranged_weapons/20261230T120355033209Z/korven-guide.jpg) | Initial wrist-space sketch. The pad line crossed the nail and the finger names were reversed relative to the GLB chart. |
| [Starting surface](../../reports/ranged_weapons/20261230T121305859558Z/korven-guide.jpg) | Original sculpt with corrected guide labels and the registered crops. |
| [First revision](../../reports/ranged_weapons/20261230T121412409136Z/korven-guide.jpg) | The thumb corner was still sharp. A wider finger gap remained. |
| [Lighting review](../../reports/ranged_weapons/20261230T121711347931Z/korven-guide.jpg) | Reverse key light revealed the finger pads and an angular heel shadow. |
| [Spacing revision](../../reports/ranged_weapons/20261230T122033877085Z/korven-guide.jpg) | The gap between the tall fingers closed. Index and little pads still sat 2.88 and 2.20 mm from the handguard. |
| [Cage comparison](../../reports/ranged_weapons/20261230T122453965712Z/korven-guide.jpg) | Supplied image, textured left hand, neutral material and guide. First person above, opposite side below. Studio lighting changed between revisions. |
| [Cage full eye frame](../../reports/ranged_weapons/20261230T122453965712Z/korven-eye.jpg) | Uncropped 1920 × 1080 KORVEN Holo. See [check receipt](../../reports/ranged_weapons/20261230T122453965712Z/run.json) and [both assemblies](../../reports/ranged_weapons/20261230T122453965712Z/console.log). |

The final OBJ SHA-256 is `f6be462335dc5a854d90694c3dc7b19bd5522d64306ad12c72e0c7c0ee220b78`.
The 25 guide curves have 631 original sample points. Mean point-to-surface
distance to the thumb joint went from 2.27 to 0.79 mm. The palm arch went
from 3.93 to 1.84 mm. Both readings use the same fixed 3D points.
These are distances to a sketch, not a reconstruction of photographed depth.
The [diagnostic](../../authoring/ranged_weapons/guide_distance.py) reports
each stroke separately. The heel still averages 5.27 mm with an internal
point 20.57 mm from the surface. Keep that discrepancy visible.

Both rifles passed on the private desktop. The nearest pad samples for
index, middle, ring and little changed from 2.54, 0.60, 0.51 and 2.23 mm
to 0.58, 0.50, 0.50 and 0.69 mm. The thumb reached 0.44 mm. All eight
thumbnail samples and six nail face centres were visible from the eye.
Neither hand crossed the rifle or the other hand. The surface has
2,926 welded vertices and 5,848 triangles, with 161 seam copies restored.
The GLB source mirror check passed. Five-angle inspection of the fitted
hands in wrist space included back, palm, both edges and fingertips with
and without the prop. The offline triangle check rejected several attempts
for crossings at the web, handguard and neighbouring digits before the
final pass. The first attempt to admit the spacing review stopped on a
concurrent scratch change. A later admission succeeded at the same limits.

**At that stage.** The thenar and heel meet more abruptly than in the reference.
The thumbnail and two fingertips face differently, the reverse side needs
more distinct joint folds, and slight speckling remains in the thumb shadow.
Review both crops and the neutral surface before accepting the static shape.
The pose controls passed their rigid-chain test before the separate sculpt.
The OBJ has no animation weights. Preserve the reference GLB. The new
take binds the mesh separately in memory. A paired GLB implementation,
moving contact, costs and the earlier pickup and integration checks remain.

#### Isolated authoring cost

The two unchanged guide runs
[A](../../reports/ranged_weapons/20261230T120827650681Z/run.json) and
[B](../../reports/ranged_weapons/20261230T120840600810Z/run.json)
used 6.61 and 6.47 process CPU seconds. Summed assembly and checks took
3.221 and 3.024 seconds. The [starting four-column review](../../reports/ranged_weapons/20261230T121305859558Z/run.json)
used 7.75 process CPU seconds and 3.443 seconds through both checks.
The final four-column review used 7.25 process CPU seconds and 3.415
seconds through both checks. Prop triangles stayed at 6,750 and 7,448.
Closer contact increased candidate comparisons per rifle from 35,233 to
37,139 and narrow tests from 2,348 to 2,522. Retained engine bytes remained
6,443,474 and 9,477,222. Peak engine memory on the four-column runs was
647,510,320 and 648,287,392 bytes. Peak working sets were 1,145,942,016
and 1,145,696,256 bytes. Isolated capture lighting and output differ
from the original two runs. No GPU or per-allocation gameplay qualification
was attempted. Keep this study out of normal play.

### Wrist and thumb comparison

#### Rigid thumb controls and the staged hand

**No visual approval.** The `rigid` control preserves F267 on VORAN
and K18 on KORVEN. The two rifles share the same trial. F267 uses
Supply227 on each side. K18 uses Round support and Corner primary.
The [pose records](../../authoring/ranged_weapons/weapon_poses.gd)
set both thumb rolls to zero. Each hand uses its own measured hinge
axes, with the original wrist and palm controls. F289 is an unapproved
intermediate fit. Keep F66 as an archived comparison only. The shared
owner's direct check on `aa1b9940…` found 82 new crossings on F66,
including right vertex 639. Do not select F66 as a current grip.

The staged GLB `aa1b99408b9987e8efe1ff7dc8c86a004b2f7bb024ad51be5ec76d4cbba87b2f`
has hand prefix `4f8097f294c990475b85b631f982bebd2a44920e5f703c5faeefd75df67f0c09`.
It retains the 3,087-point open chart, triangle indices, per-pose
colours and skin and palm texture bytes of `b3006ed3…`. The source UV
coordinates changed. In UV2, 131 U signs and eight V signs changed.
Negative V now identifies the same eight thumb landmarks previously
chosen on the painted nail, IDs 1815–1817, 1831–1833, 1848 and 1849.
They span source faces 3630–3633, 3664 and 3665. The left reader
reverses the entire index buffer. Preserve the supplied UV channels
on each side and validate against the specific GLB used for a review.

The [offline projection](../../authoring/ranged_weapons/static_fit.py)
reproduced the independent K18 support surface in
[the shared verification](../../reports/survivor_hand_release/20261230T075307480698Z/support.bin)
on the preceding GLB. Over all 3,087 world positions the maximum
distance was 0.0000674 mm and RMS 0.0000189 mm. This comparison
includes the wrist and the seam copies. Wrist height must remain
available when constructing radial vectors. An earlier numerical
draft overwrote the height while clearing the radial Y component,
leading to a false 1.577 edge ratio on F267. The corrected value
for 600–1675 is 1.330. The F230 edge 411–451 measured 17.366019 mm
against 17.36601 mm in the engine.

Independent static estimates on the staged GLB found no new self,
hand-to-hand or model crossings on F267 or either K18 rifle. The
front and back references still require visual review. These estimates
do not replace an installed-source receipt.

| Control hand | Combined wrist load | Displayed edge range | Minimum area ratio |
|---|---:|---:|---:|
| F267 support | 0.644 | 0.6642–1.3855 | 0.5775 |
| F267 primary | 0.860 | 0.6687–1.3813 | 0.6119 |
| K18 support | 0.970 | 0.6517–1.3835 | 0.5474 |
| K18 primary | 0.961 | 0.6519–1.3961 | 0.5696 |

#### F230 and K17 on the revised survivor

The [contact profile](../../authoring/ranged_weapons/weapon_poses.gd)
used the survivor `b3006ed3…` through the fitted reader.
VORAN uses Corner on the left and ThinEdge on the right. KORVEN and
its Holo variant use Round on the left and Corner on the right. The
fore-end saddle magnitude fell from 31° to 11.7411°. The left thumb
roll went from 104° to 14.0652°. Both changes are local to the new
static trials. The open chart, wrist arc, original link lengths, skin
and painted nails stay with each supplied hand.

The [first complete strain check](../../reports/ranged_weapons/20261229T151648631512Z/console.log)
verified all six zero-angle identities and all nine crossing checks.
The [first inspection attempt](../../reports/ranged_weapons/20261229T151818771009Z/run.json)
retained the same geometry readings but produced no images. The larger
inspection sheet did not finish inside the old capture path. The current
writer saves the registered views first and logs the actual JPEG sizes.
Re-encoding in memory at the previous final quality confirmed 111,160
bytes against the earlier 97,280-byte sheet limit.

The [matching static checks](../../reports/ranged_weapons/20261229T152211985968Z/console.log)
and [paired views](../../reports/ranged_weapons/20261229T153411288542Z/run.json)
share all 58 input hashes. Geometry and strain passed. Every registered
view retained the mismatch warning. Inspect the
[complete grips and forearms](../../reports/ranged_weapons/20261229T153411288542Z/both-hands.jpg)
including the fixed K13 camera and the oblique wrist view. The
[primary-only views](../../reports/ranged_weapons/20261229T153411288542Z/primary-only.jpg)
separate contact with the grip from contact between hands. The supplied
references and comparisons are private to this review.

| Private comparison | Overlap | Missing | Excess | Largest missing / excess distance |
|---|---:|---:|---:|---:|
| [VORAN](../../reports/ranged_weapons/20261229T153411288542Z/voran-pair.jpg) and [wrist](../../reports/ranged_weapons/20261229T153411288542Z/wrist-pair.jpg) | 88.798% | 10,253 | 2,793 | 49.74 / 23.00 px |
| [KORVEN Holo](../../reports/ranged_weapons/20261229T153411288542Z/korven-pair.jpg) player view | 82.310% | 10,895 | 3,751 | 50.21 / 15.62 px |
| KORVEN primary | 76.574% | 23,734 | 6,426 | 105.12 / 43.10 px |
| KORVEN support | 80.889% | 11,177 | 8,557 | 27.80 / 32.45 px |

The [thumb crop](../../reports/ranged_weapons/20261229T153411288542Z/thumb-pair.jpg)
measured 82.982% with 9,994 missing and 3,751 excess pixels. Overall
KORVEN measured 79.498% with 45,806 missing and 18,734 excess. The
[log](../../reports/ranged_weapons/20261229T153411288542Z/console.log)
records five of nine left dorsal thumb landmarks visible in first
person and all nine from both additional left-side inspections.
The [fixed-frame bound](#fixed-k17-reach-test) explains why the index
alone cannot resolve the largest gap without a new hand placement.

| Hand | Wrist load | Edge ratio | Area ratio | Net thumb turn / peak step |
|---|---:|---:|---:|---:|
| VORAN support | 0.474 | 0.6658–1.3808 | 0.6276–1.7602 | 0.92° / 1.08° |
| VORAN primary | 0.916 | 0.7048–1.3813 | 0.6741–1.5334 | 13.67° / 2.95° |
| KORVEN support | 0.981 | 0.6542–1.3950 | 0.5208–1.8553 | −0.48° / 3.09° |
| KORVEN primary | 0.961 | 0.6636–1.3839 | 0.5572–1.4170 | 5.45° / 2.26° |

These are displayed ratios against the actual GLB input for that pose.
Both pre-wrist and displayed shapes cleared the strain review limits.
Backstrap-to-palm distances range from 3.31 to 6.92 mm on VORAN and
3.43 to 7.37 mm on KORVEN. The distal index reaches 2.47 mm at
VORAN section 25 and 4.81 mm at KORVEN section 23. Terminal distances
are 8.15 and 15.79 mm. These checks do not establish visual approval.

For F230, discard the unbounded right-arm `projected_x_px` log line.
The forearm extends 18.6 mm behind the first-person camera. Projecting
both ends before clipping a crossing edge produces false coordinates.
An independent triangle-edge projection clipped in camera space at
the 55 mm near plane gives the following unoccluded bounds. The normal
render and raw hand mask already clip with the same camera.

| Reference row | Left extent | Right extent |
|---:|---:|---:|
| 725 | 969–1202 | 1039–1264 |
| 800 | 939–1223 | 1052–1269 |
| 875 | 931–1196 | 1053–1345 |
| 930 | 916–1125 | 1057–1442 |

The projected nail-region centres on VORAN are about (1023,635) and
(1043,640). Both sit behind the visible primary hand. At row 600
the reference has 102 skin pixels and the posed silhouette has none.
The thumb position and the KORVEN primary index remain unresolved.

#### Whole-hand strain and wrist inspection

The [F171 and K14 geometry trial](../../reports/ranged_weapons/20261229T143226148621Z/console.log)
used the original `5c1c2ca0` GLB. The [receipt](../../reports/ranged_weapons/20261229T143226148621Z/run.json)
records all 57 inputs. It passed the static checks and verified
zero-control identity on both sides of all three assemblies. The
shared palm step alone reached edge ratio 1.391 on the left VORAN
hand and minimum area ratio 0.513 on the right. These measurements
start at the already posed hand. The right index tips still stood
14.58 mm from VORAN and 27.59 mm from the rifle. No pairing or
animation was run for this trial.

The [K13 left wrist](../../reports/ranged_weapons/20261229T141014565641Z/both-hands.jpg)
in the lower-left panel was reported as broken. Its inspection camera
uses the local direction `(-1,-.10,.36)` with no roll and a 30° vertical
field of view. Reconstruction puts the eye at
`(-700.938,-57.055,297.604)` mm and target at
`(-19.841,11.055,52.409)` mm. The first visible surface lies about
70 mm in front of the centre of the first thumb ring. The arm is
present in the mesh. The contact angle hides the root and the legacy
31° saddle and 104° axial twist distort the palm and thumb before
the wrist bend. The refined review retains this camera alongside
a separate oblique view. See the [profile and diagnostic notes](../../authoring/ranged_weapons/README.md#fitted-weapon-review).

On the original fitted shape, Cup, ThinEdge, Shallow and Cylinder share
the open wrist chart, 161 welded seams, nail and skin channels and
summed digit centreline lengths of 77.20, 80.64, 73.45, 61.19 and
66.53 mm. The authored Point pose extends its index but uses shorter
middle, ring and little chains of 57.38, 57.39 and 49.59 mm. These
are the sums of distances between adjacent ring centres. The straight
middle-finger chord is only 47.27 mm. Whole-pose strain must be read
against the selected input to separate a new pinch from differences
between authored shapes.

#### Second registered static comparison

The [separate F115 and K13 fit](../../authoring/ranged_weapons/weapon_poses.gd)
uses the same survivor GLB with the `--alternate` switch. The
[static checks](../../reports/ranged_weapons/20261229T134423906661Z/console.log)
and [capture](../../reports/ranged_weapons/20261229T141014565641Z/run.json)
used the same input hashes. Neither changes the poses in the earlier
study. Inspect both assembled hands in the
[side views](../../reports/ranged_weapons/20261229T141014565641Z/both-hands.jpg)
and check rear contact in the separate
[primary views](../../reports/ranged_weapons/20261229T141014565641Z/primary-only.jpg).
The [log](../../reports/ranged_weapons/20261229T141014565641Z/console.log)
records the checks, projected contours and per-view warnings.

| Private comparison | Overlap | Missing | Excess | Largest missing / excess distance |
|---|---:|---:|---:|---:|
| [VORAN](../../reports/ranged_weapons/20261229T141014565641Z/voran-pair.jpg) and [wrist](../../reports/ranged_weapons/20261229T141014565641Z/wrist-pair.jpg) | 77.584% | 23,980 | 1,932 | 192.59 / 17.72 px |
| [KORVEN Holo](../../reports/ranged_weapons/20261229T141014565641Z/korven-pair.jpg) player view | 85.257% | 8,165 | 4,091 | 47.71 / 15.62 px |
| KORVEN primary | 82.488% | 18,176 | 3,933 | 69.01 / 25.08 px |
| KORVEN support | 87.921% | 9,435 | 2,279 | 26.02 / 10.00 px |

The [thumb crop](../../reports/ranged_weapons/20261229T141014565641Z/thumb-pair.jpg)
measured 85.203% with 7,914 missed pixels and 4,087 extra. KORVEN
overall measured 84.959% with 35,776 missed and 10,303 extra.
The [earlier admission](../../reports/ranged_weapons/20261229T135134511871Z/run.json)
expired while waiting on the exclusive launch gate. It started no
engine and produced no comparison. The launcher retains and charges
that receipt. This second completed board used the third admission.

Wrist loads for left and right hands were 0.308 and 0.994 on VORAN,
0.967 and 0.959 on both rifles. The KORVEN left roll is +19° around
local DOWN after mirroring the hand. The rear grip samples measured
1.65–6.73 mm to the VORAN palm and 3.91–6.42 mm to the rifle palm.
All three assemblies cleared the static crossing and contact checks.
The right VORAN wrist and KORVEN index still miss their reference
edges. These comparisons change the pose and camera together.
This earlier trial remains unapproved and static.

#### Registered camera trial on the original fitted checkpoint

The [F66 and K12 geometry receipt](../../reports/ranged_weapons/20261229T131619814803Z/console.log)
and [annotated stills](../../reports/ranged_weapons/20261229T131712416186Z/run.json)
share the approved `5c1c2ca0a4…` GLB and matching source hashes. The
[capture log](../../reports/ranged_weapons/20261229T131712416186Z/console.log)
records the hand placements, angles and camera calibration. The wrist
and contact rules passed. The reference warning remains active on every
matched view. No handling motion was tested.

| Private comparison | Overlap | Missing | Excess | Largest missing / excess distance |
|---|---:|---:|---:|---:|
| [VORAN](../../reports/ranged_weapons/20261229T131712416186Z/voran-pair.jpg) and [wrist](../../reports/ranged_weapons/20261229T131712416186Z/wrist-pair.jpg) | 77.369% | 23,154 | 3,321 | 195.80 / 26.02 px |
| [KORVEN Holo](../../reports/ranged_weapons/20261229T131712416186Z/korven-pair.jpg) player view | 84.552% | 8,163 | 4,787 | 41.23 / 16.76 px |
| KORVEN primary | 82.954% | 16,310 | 5,473 | 72.00 / 30.00 px |
| KORVEN support | 84.933% | 11,365 | 3,419 | 27.80 / 20.62 px |

The [thumb crop](../../reports/ranged_weapons/20261229T131712416186Z/thumb-pair.jpg)
shares the player camera. Its overlap was 85.346% with 7,200 missed and
4,787 extra pixels. The three rifle views together reached 84.013%
with 35,838 missed and 13,679 extra pixels. Also inspect the
[complete grips](../../reports/ranged_weapons/20261229T131712416186Z/both-hands.jpg)
and [primary hands](../../reports/ranged_weapons/20261229T131712416186Z/primary-only.jpg)
without colour overlays.

The VORAN wrist falls short of the lower right reference edge. KORVEN's
primary index misses the end of the traced finger and the heel of the
rifle grip extends below the crop. Both pose and camera changed in this
trial. No target pixels overlay a slide, sight or magazine in the
weapon-only pass. The original GLB has two distinct distances from the
wrist origin to the middle knuckle, about 103.6 mm for the open chart
and 77.1 mm for PowerGrip. The latter already inclines the knuckle row.
The limits remain in the shared wrist frame.

#### Hardware registration and index reach

##### K17 proportions in the primary inset

The three intact Clyoan GLBs in the [intake manifest](../../authoring/ranged_weapons/clyoan/MANIFEST.csv)
use glTF metre units and unit scale on every visible mesh. Both rifles
hide a spare magazine, two spent cases and a flash with 0.000001 scale.
The [loader](../../authoring/ranged_weapons/fitted_review.gd) applies a
quarter turn about Y to each rifle. Its hand frame is a rotation plus
translation, with mirroring for the left hand. Neither the 184.66 mm
pistol nor the 921.06 mm rifles have a scale factor for this survivor.
The K13 side camera has vertical FOV 18.655°. Resizing the 1280 by 720
frame to 828 by 466, then taking the centre 766 columns, changes the
horizontal to vertical scale ratio by about 0.054%.

Slice the visible triangles through Y = −35 mm in prop coordinates.
The VORAN Body, GripLeft, GripRight, FrontPad and BackPad span 28.61 mm
across X and 47.36 mm along Z. KORVEN Grip, PalmPad and PalmBack span
33.74 and 68.30 mm. These are horizontal cuts through sloping parts.

The following in-memory diagnostic compares the target with a separate
triangle projection of the K17 Corner hand and the actual Holo mesh
at the K13 primary camera. Each vertical extent is the outer skin span
in a column of the 766 by 466 crop. At column 440 use just the first
continuous run for the index. Intersect the rays through the two edges
of each span with the Housing surface plane X = 15.70 mm.

| Column and region | Reference pixels | K17 pixels | Apparent reference mm | Apparent K17 mm |
|---|---:|---:|---:|---:|
| 40, forearm | 194 | 198 | 57.7 | 58.9 |
| 260, outer palm | 294 | 248 | 95.7 | 80.7 |
| 440, index | 72 | 48 | 25.3 | 16.9 |

These are projected comparisons. The true skin is at different depths.
Allow a few pixels for the independent rasterizer, shadows and silhouette
extraction. A 20 mm change in the comparison plane changes all three
apparent measurements by about 5%. Reference to model ratios vary from
0.98 for the forearm to 1.19 for the palm and 1.50 for the index.
At this view the projected GripHeel endpoint span is about 162 pixels
versus roughly 145 pixels between the two annotated source landmarks.
The model endpoints sit 32–56 pixels lower, with the bottom outside
the crop. Uniform rescaling cannot reconcile those differences.

One diagnostic rigid camera used eye (1015.47, −126.31, 791.79) mm,
target (0, −20.48, 166.83) mm, vertical field 7.98° and forward-axis
roll 3.68°. Over 15 estimated hardware points the RMS reprojection
error dropped from 33.2 to 20.7 pixels. Stock stud, four receiver
studs, guard, trigger and grip heel errors respectively went from
99.0, 14.9, 14.5, 9.9, 47.1 to 61.3, 12.4, 11.2, 7.6, 24.4 pixels.
The same K17 index tip moved from column 503 to 493, farther from
target 608. The camera test alone does not solve the hand pose.
It preserves the historical camera and all measured silhouette warnings.

##### Fixed K17 reach test

This bound applies only to the K17 Corner primary transform and K13
primary inset camera in [the pose table](../../authoring/ranged_weapons/weapon_poses.gd)
on the `b3006ed3` GLB. The support hand is hidden in this particular
inset. The rightmost index in the reference reaches column 608. The
projection of every triangle of this primary hand stays to the left
of 572.5 even when every digit may turn freely about its knuckle.
There are 1,343 target pixels at columns 579 and higher. This count
leaves six columns for edge filtering. Solving this gap requires
revisiting the whole-hand placement or a better registration to the
hardware. The test says nothing about an unrelated hand frame.

To reproduce the test, use millimetres and the 766 by 466 primary crop.
For K13 camera right and forward unit vectors `X,D`, eye `E`, and K17
hand basis and origin `M,O`, take the horizontal focal length
`f = (466/2) / tan(18.655°/2) × (828/466) × (720/1280)`.
For column `u` set `N = normalize(X − ((u − 383)/f) D)`,
`n = transpose(M) N`. A point `p` in wrist coordinates at positive
camera depth can project at or beyond this column only if
`n·p ≥ N·(E − O)`. At 572.5 this requires 184.657 mm with
`n = (0.188814, 0.979688, −0.067539)`.

| Region | Upper bound on n·p, mm |
|---|---:|
| Index | 173.020 |
| Middle | 183.832 |
| Ring | 178.618 |
| Little | 164.222 |
| Thumb | 125.883 |
| Palm and forearm | 158.265 |

For each finger use the maximum over its rings of the summed centreline
length to that ring plus its largest vertex radius. Add this to the
knuckle bound. For root `r`, use `(x,y,z) = r − (0,26,0)` and
`q = 14° × smoothstep(−12,41,x)`. The ordinary palm cup rotates
about Y then X. The extra metacarpal cup rotates about X around
`H = (0, 0.18 × mean(knuckle Y), 0)`. Therefore a conservative
knuckle bound is
`n·H + n.x × x + |n.x| × (|x|(1−cos q) + |z|sin q) + hypot(n.y,n.z) × (|26−H.y| + hypot(y, |x|sin q + |z|))`.
For the thumb use distance from its socket to its shared opposition
pivot plus pivot radius from the wrist origin before adding reach.

The palm above −48 mm stays inside a 130.265 mm sphere. Add the maximum
pivot shifts to the largest bind radius, using `2 × pivot radius × sin(angle/2)`
for the ordinary cup (at most 22.96°) and the larger of the two shared
rotations (up to 44° at the thumb or 14° at the knuckles). The shared
weights form a convex combination and vanish below −48 mm. The lower
forearm radius is smaller. A wrist bend starts no higher than +28 mm.
Its centreline only moves away from the test plane because even the
independent flexion and deviation limits give a turn below 59° from
local down. Axial roll preserves radius. These bounds cover every vertex
and hence every triangle, including the attachment strips. At the actual
608.5 target ray the index alone falls at least 23.31 mm short.

##### K18 placement and the upper palm contact

The same plane test at the K18 Corner frame and K13 camera permits
at most column 580.53 for any part of the primary hand and 547.09
for the index. This calculation allows all digit hinges to turn freely.
For a tighter bound on the knuckles, sample the permitted ordinary cup
0–14° and shared cup −14–14° every 0.1°. At each root add the maximum
travel to the nearest grid sample. With `a = smoothstep(−12,41,x)` this
is at most `radians(0.05) × ((1 + 1.64a) |r| + |26 − H.y|)` mm
in the notation above. The ordinary rotation about Y and X has total
angular travel at most 1.64 times its control change. The shared rotation
is about X. At column 581.5 the required projection is 184.142 mm and
the largest bound is 183.835 mm at the middle finger. Even leaving
another six columns for edge filtering, 902 target pixels remain at
columns 587 and higher.

The following separate test allows other primary transforms while
retaining the K13 camera, the Corner chart and the same contact region.
For index rings 0–22 use centreline length plus radius. The rings from
23 to the tip turn together. Use the summed links to centre 23 plus
the largest direct bind distance from that centre to a distal point.
The maximum possible reach from the index knuckle is then 77.175 mm.

At Y = 0 the centre of the KORVEN Grip rear is (0,0,203.046) mm.
Its shortest distance to the viewing ray for (608.5,119.5) is 108.207 mm.
The 8 mm rear clearance therefore requires at least 23.032 mm between
the contacting palm point and the index knuckle. Vertices 872–874
share the index root's rigid knuckle frame. Their X positions are below
−12 mm so the independent cup has zero weight there. They remain above
the wrist arc. The distance from 873 to the knuckle is 11.866 mm.
The source edge 873–833 measures 8.671 mm. The 1.40 strain ceiling
keeps 833 within 24.005 mm. On the K18 upper contact face (833,873,872)
the original barycentric weight of 833 is only 0.288. Even using
13.068 mm for both other vertices, reaching the ray would require
more than 0.90 weight on 833 or a different contact.

A more restrictive condition applies **if the index point on that ray
must itself be within 4 mm of the rifle**. Intersect the ray with the
7,448 Holo triangle boxes expanded by 4 mm. The largest possible X is
25.931 mm at Flank. With the same index and 8 mm clearance, the minimum
knuckle distances to rear contacts at Y = 0, −12, −24, −36, −48, −60
are now 39.54, 49.60, 61.06, 71.63, 82.63, 93.48 mm. The tighter
4 mm contact adds 4 mm at one upper and one lower sample. Following
edges from anchor 874 via 834 to 794 gives a 37.86 mm upper bound.
That excludes the adjacent (794,834,833) face at the upper mark under
this condition. The general guard accepts index contact elsewhere,
and different palm patches or a different camera can change the result.
Neither test proves that every possible registration fails.

##### Earlier hardware checks

The three Clyoan hashes match the [source manifest](../../authoring/ranged_weapons/clyoan/MANIFEST.csv).
The static loader rotates the rifles 90 degrees about Y. It retains
the native dimensions, including 184.66 mm VORAN length and 921.06 mm
length for both rifles. The models supply no calibration to the fitted
survivor. The two-hand span in the reference increases from 307 to
308 pixels between rows 725 and 800, then widens to 539 by row 930.
The projected model spans 284, 320 and 345 pixels on these rows.
Uniform scale alone cannot explain this change in contour.

An in-memory calculation used the KORVEN primary inset, 766 by 466,
on the original fitted checkpoint. A pixel on the rightmost edge
of the index has centre (608.5, 119.5). K12 and K13 place the knuckle
91.20 and 92.31 mm from its viewing ray. For Cup, summing the original
link lengths to each section and adding its outer radius gives an
optimistic reach of 80.10 mm. Even unrestricted rotation around the
fixed first thumb ring gives at most 64.92 + 80.10 mm from its centre
to the finger surface. The two viewing rays require 152.59 and
153.07 mm from that centre.

To check the effect of changing cameras, these eight hand-annotated
landmarks define a separate diagnostic. Coordinates on the model are in
prop-space mm. The target coordinates are in the primary inset.

| Landmark | Model X, Y, Z | Target u, v |
|---|---|---|
| StockStud1 | 20.747, 31.39, 313.9 | 87, 88 |
| PanelStud00 | 14.942, 50.74, 201.24 | 310, 41 |
| Pivot | 19.35, 43.86, 136.74 | 461, 49 |
| PanelStud01 | 15.372, 60.63, 93.31 | 555, 9 |
| PanelStud03 | 20.962, 43.86, 69.23 | 609, 54 |
| Trigger tip | 2.8, −10.8, 109.7 | 516, 207 |
| GripHeel front | 12.7, −105.3, 187.1 | 358, 451 |
| GripHeel rear | 12.7, −92.9, 247.7 | 217, 416 |

For a projective camera with rows U, V, D, normalize the mean depth
of these eight homogeneous points to one. Require positive depth and
`(u−12)D ≤ U ≤ (u+12)D` on each point, with the analogous inequalities
for V. Suppose the tip stays near the receiver, within X 15–35 and
Y −8–65 mm. For Z 111–285 mm all eight corners of that box gave
infeasible linear systems when tested individually with `U ≥ 608.5D`.
The separating plane therefore excludes the entire box. With the
80.10 mm reach bound, K12 and K13 require Z at least 121.31 and
120.83 mm respectively. Adjusting the camera alone cannot satisfy
these assumptions. The result is conditional on the landmarks, box
and fixed knuckle placements. Other placements remain open. The
12-pixel tolerances apply only to this diagnostic. The silhouette
warning still counts every missing and excess pixel.

#### Previous static silhouette review

**Both grips failed visual review.** Inspect the
[VORAN player view](../../reports/ranged_weapons/20261229T125540465164Z/voran-pair.jpg),
[VORAN wrist detail](../../reports/ranged_weapons/20261229T125540465164Z/wrist-pair.jpg),
[KORVEN Holo and both side details](../../reports/ranged_weapons/20261229T125540465164Z/korven-pair.jpg)
and [KORVEN thumb detail](../../reports/ranged_weapons/20261229T125540465164Z/thumb-pair.jpg).
These four comparisons include private supplied images. Keep them local.
The [complete two-hand views](../../reports/ranged_weapons/20261229T125540465164Z/both-hands.jpg)
and separate [primary-only checks](../../reports/ranged_weapons/20261229T125540465164Z/primary-only.jpg)
have no matching reference and carry a warning.

The left panels show the supplied references. The yellow line on the right
traces their visible hand and forearm boundary. Cyan shows missing coverage.
Magenta shows excess. The [static receipt](../../reports/ranged_weapons/20261229T125540465164Z/run.json)
records a successful geometry check and `reference_match: false`.
The [measurements](../../reports/ranged_weapons/20261229T125540465164Z/console.log)
count pixels before JPEG compression. The reference trace is an estimate,
especially in the deep shadows between digits.

| Static view | Intersection over union | Missing pixels | Extra pixels |
|---|---:|---:|---:|
| VORAN full and wrist | 69.771% | 26,532 | 11,220 |
| KORVEN full sheet | 70.772% | 67,652 | 26,677 |
| KORVEN player view | 73.754% | 13,407 | 9,950 |
| KORVEN primary hand | 69.332% | 34,632 | 4,156 |
| KORVEN support hand | 69.998% | 19,613 | 12,571 |
| KORVEN thumb detail | 74.739% | 12,018 | 9,950 |

VORAN still lacks the shape around the thumb web and the right forearm
extends too far toward the centre. KORVEN's primary fingers remain too
spread, the support fingers sit farther forward and the thumb and wrist
profiles differ. The projected skin area alone cannot settle contact.

The [protected static check](../../reports/ranged_weapons/20261229T125520839686Z/console.log)
found no crossings on VORAN, KORVEN or KORVEN Holo. Rear contact readings
span 1.87–6.43 mm on VORAN and 3.90–6.69 mm on both rifles. Combined wrist
fractions were 0.40113 left and 0.97349 right on VORAN and 0.48144 left
and 0.98922 right on KORVEN. The left pistol hand rests against the right
hand, with no measured near contact against the pistol itself.

The [previous Cup baseline](../../reports/ranged_weapons/20261229T124537191843Z/wrist-pair.jpg)
reached 63.111% in the full VORAN frame. Its rifle trace still included
a strip of the handguard and missed some nail highlights. Use the corrected
comparison above. [Reproduction steps](../../authoring/ranged_weapons/README.md#fitted-weapon-review)
keep this Cup pose available separately. The new S44 test uses the same
approved GLB with the closed PowerGrip chart on the right. It has no
motion path. The earlier [S37](../../reports/ranged_weapons/20261229T125254655565Z/console.log)
and [S44 before the bind correction](../../reports/ranged_weapons/20261229T125417885450Z/console.log)
retain the original measured geometry for comparison.

**For the shared hand owner.** The closed chart's lowest thumb attachment
is at +0.1401 mm. The old arc stretched an attachment edge from 3.54
to 8.04 mm. The [bind correction](../../authoring/ranged_weapons/weapon_hand.gd#L184)
moves the same 76 mm arc to start at zero on the closed chart. Peak wrist
edge change falls from 127.08% to 25.55% and maximum web extension from
6.00 to 3.15 mm. The [separate lower-palm trial](../../reports/survivor_hand_fit/20261229T123540913883Z/support.jpg)
belongs to the shared offline study. Neither that trial nor the preceding
failed trial was applied here.

#### Primary grip contact

The light visible behind the pistol grip in frame 79 came from a real gap.
The [first reproduction](../../reports/ranged_weapons/20261229T115824284606Z/console.log)
measured 14.23–17.84 mm along the back of VORAN's grip and 13.62–19.89 mm
on each KORVEN. The earlier whole-palm minimum had sampled the sides of
the grip. The curled fingers could similarly approach it only near their
tips. The three VORAN middle joints stood 22.13–22.49 mm from the grip.
The new check measures the backstrap, middle joints and distal joints
independently. The [authoring guide](../../authoring/ranged_weapons/README.md#temporary-weapon-adjustments)
lists the remaining local adjustments for the shared hand migration.

The [next rejected assembly](../../reports/ranged_weapons/20261229T121205430004Z/console.log)
brought both palms closer but put the KORVEN forearm through the stock.
Both variants reported 268 intersections, first at triangle 437 and
vertex 219 on HeelPad. Using the [shared wrist rule](../../authoring/survivor_controls/motion.gd#L69),
the logged right-hand angles gave fractions of 1.341097 for VORAN and
1.414214 for KORVEN. A fraction above one exceeds the combined range
even when the individual channels are within bounds.

**Open for the shared hand owner.** The VORAN fit with right palm anchor
(−6.622, −35.526, 44.837) mm brings the distal palm close to the backstrap.
A separate check traced the nearest points on the triangles back to
the Cup chart. For grip heights −5, −15, −25, −35, −45, −55 and −60 mm,
the corresponding local palm heights were 83.9, 80.6, 76.8, 73.8, 71.1,
68.5 and 67.7 mm. The thenar pad lies nearer local heights 25–45 mm.
The wrist centre at local height zero was (−41.0, −40.35, 95.84) mm in
prop space, reaching x = −47.1 mm at local height −13 mm. A trial closer
to the pad at 43–55 mm moved the middle knuckle from x = 30 to 47.5 mm
and introduced conflicts with the frame, supporting hand or finger wrap.
The backstrap distance alone cannot establish that the pad bears the load.

#### Earlier wrist and thumb study

These captures predate the primary grip contact checks.

[Watch the handling review](../../reports/ranged_weapons/20261229T115131053689Z/fitted-hands.mp4)
· [Motion log](../../reports/ranged_weapons/20261229T115131053689Z/console.log)
· [Receipt](../../reports/ranged_weapons/20261229T115131053689Z/run.json).
The silent 11-second film shows the VORAN followed by KORVEN Holo at
5.5 seconds. The side view exposes gaps between the pistol fingers after
the supporting hand leaves. During withdrawal the pistol magazine rests
on the open palm. The rifle hand wraps the bottom of the magazine. Both
studies reseat the same magazine. These poses remain under visual review.

Use the [VORAN player view](../../reports/ranged_weapons/20261229T114916764518Z/voran-pair.jpg)
and [wrist close-up](../../reports/ranged_weapons/20261229T114916764518Z/wrist-pair.jpg)
alongside the [KORVEN Holo player view and side details](../../reports/ranged_weapons/20261229T114916764518Z/korven-pair.jpg)
and [thumb close-up](../../reports/ranged_weapons/20261229T114916764518Z/thumb-pair.jpg).
Each sheet shows the supplied reference on the left and the Godot render
on the right. The sheets contain private review material. Do not redistribute
them. The iron-sight model shares the same hand settings and was checked
separately. The [static receipt](../../reports/ranged_weapons/20261229T114916764518Z/run.json)
records both reference hashes and the exact source files.

The [render log](../../reports/ranged_weapons/20261229T114916764518Z/console.log)
compares the two player views before compression. The warm-skin mask
includes the visible forearms. Lighting affects this estimate.

| Player view | Mask intersection over union | Centre shift in pixels | Largest wrist edge change, left / right |
| --- | ---: | ---: | ---: |
| VORAN | 91.0% | 2.5 right, 0.1 up | 13.8% / 29.0% |
| KORVEN Holo | 71.4% | 3.4 right, 10.6 up | 9.9% / 20.0% |

VORAN's outer wrist edges are within two pixels at row 930. At row 800
they extend 15 pixels farther left and 23 farther right. The right thumb
still masks part of its nail and the wrist taper differs. The VORAN web
extends by up to 6.53 mm. The most stretched edge along the right thumb
reaches 1.80 times its original length. The rifle support hand is still
too narrow at the base of the thumb. Its six sampled thumb gaps range
from 1.08 to 5.51 mm. The underside of the palm remains angular near the
little finger. The corner is also present on the original Cup surface,
outside the thumb pivot's influence. The rifle's projected forearm edges
at row 520 lie 35 pixels farther right and 56 farther left respectively.
Neither view matches the reference exactly.

The [headless handling check](../../reports/ranged_weapons/20261229T114952279609Z/console.log)
passed all 132 frames on the VORAN, KORVEN and KORVEN Holo. Each sequence
contained 31 distinct hand and prop configurations. At pickup, the pistol
magazine base came within 0.23 mm of the palm. Both rifle magazines came
within 0.42 mm of the palm and 1.23–1.31 mm of the five digits. There were
no detected new finger or hand crossings in the sampled configurations.
These measurements do not establish continuous clearance or grip force.

The [weapon adapter](../../authoring/ranged_weapons/weapon_hand.gd) uses
the approved 3,087-vertex hands from `lab_survivor/survivor.glb` (SHA-256
`5c1c2ca0a444ade174f79dd1fa6ab72e80305849923cbea9d725f3d202d975f2`).
The forearm target could previously exceed the lateral wrist limit while
the profile still read zero. The adapter now solves the bend in each
palm's local frame. The static check reads back the signed flexion,
deviation and roll, checks the shared limits and compares every rendered
vertex with the collision sample. The KORVEN thumb landmarks follow the
same pivot as the thumb and its web. That correction fades out during
magazine pickup. The shader, nails and source file are unchanged.

The [source reader](../../authoring/lab_survivor/fitted.gd) uses the base
UV chart for both Relaxed and Cup. The open-hand thumbnail uses the
[original atlas and vertex colors](../../addons/addon_character_calibration/anatomy/hand_rest.gd).
The [shader](../../addons/addon_character_calibration/anatomy/grip.gdshader)
also supports a separate roughness flag. The 2,170-vertex closed chart
has 48 negative V values, while the 3,087-vertex chart has none on either
hand. Negative U identifies the thumb seam. Changing its sign or copying
the closed chart would corrupt the approved surface.

The [failed web check](../../reports/ranged_weapons/20261229T113029314797Z/console.log)
exceeded the shared 7 mm extension limit. The current thumb distributes
twist across its original sections and the palm carries more of the
motion at the base. The weapon check also examines the first thumb strip
against the web and palm, including during pickup. It welds UV duplicates,
skips faces sharing a vertex and excludes only exact intersections already
present in that bind. The [intermediate handling run](../../reports/ranged_weapons/20261229T113949873415Z/console.log)
checked 132 frames on each prop after adjusting the VORAN base pose.

The [rejected wrap](../../reports/ranged_weapons/20261229T105946596868Z/console.log)
put the middle finger near the rifle at its tip while the middle and end
joints stood 14.33 and 7.75 mm clear. Each of the four supporting fingers
now has a separate 12 mm middle-joint and 6 mm end-joint limit. The
[first wrist revision](../../reports/ranged_weapons/20261229T111456124038Z/console.log)
showed a peak change of 42.9% in VORAN's right wrist edge lengths. A
[shorter bend into the palm](../../reports/ranged_weapons/20261229T111804528274Z/console.log)
reduced this to 22.0%. The [earlier replay](../../reports/ranged_weapons/20261229T110844364234Z/fitted-hands.mp4)
predates those changes.

### Reference grips and motion

**Earlier review.** These poses precede the wrist and thumb comparison.

[Watch the 11-second handling review](../../reports/ranged_weapons/20261229T101358679116Z/fitted-hands.mp4)
· [Render log](../../reports/ranged_weapons/20261229T101358679116Z/console.log)
· [Receipt](../../reports/ranged_weapons/20261229T101358679116Z/run.json).
The silent film shows VORAN followed by KORVEN Holo at 5.5 seconds.
Each view raises the prop, shows removal and reseating of the same
magazine and returns to the reference grip. The iron-sight model was
tested separately in the same run. No gameplay or firing is included.

The current [pose records](../../authoring/ranged_weapons/weapon_poses.gd)
and [motion](../../authoring/ranged_weapons/fitted_motion.gd) use the
approved GLB, its digit charts and the original skin and nail materials.
[Reproduce with protected checks](../../authoring/ranged_weapons/README.md#fitted-weapon-review).
The maintainer supplied two visual references on 2026-12-29 and requested
motion. Neither reference is redistributed.

| VORAN | KORVEN Holo |
| --- | --- |
| ![VORAN player view](../../reports/ranged_weapons/20261229T101145237988Z/voran-eye.jpg) | ![KORVEN Holo player view, cropped to the reference panel](../../reports/ranged_weapons/20261229T100812397785Z/korven_holo-eye.jpg) |
| [Thumb side](../../reports/ranged_weapons/20261229T101145237988Z/voran-thumb.jpg) · [Index side](../../reports/ranged_weapons/20261229T101145237988Z/voran-index.jpg) · [External](../../reports/ranged_weapons/20261229T101145237988Z/voran-external.jpg) | [Thumb side](../../reports/ranged_weapons/20261229T100812397785Z/korven_holo-thumb.jpg) · [Index detail](../../reports/ranged_weapons/20261229T100812397785Z/korven_holo-index.jpg) · [Support](../../reports/ranged_weapons/20261229T100812397785Z/korven_holo-support.jpg) · [External](../../reports/ranged_weapons/20261229T100812397785Z/korven_holo-external.jpg) |

KORVEN without optic · [Player](../../reports/ranged_weapons/20261229T100812397785Z/korven-eye.jpg)
· [Thumb](../../reports/ranged_weapons/20261229T100812397785Z/korven-thumb.jpg)
· [Index detail](../../reports/ranged_weapons/20261229T100812397785Z/korven-index.jpg)
· [Support](../../reports/ranged_weapons/20261229T100812397785Z/korven-support.jpg)
· [External](../../reports/ranged_weapons/20261229T100812397785Z/korven-external.jpg).
The right-hand detail alone hides the distant left arm. The full assembly
is visible in the external views and the motion test.

[Static pistol](../../reports/ranged_weapons/20261229T101145237988Z/console.log)
and [both rifles](../../reports/ranged_weapons/20261229T100812397785Z/console.log)
passed. The VORAN thumb-side web still shows a narrow dark edge under
the slide. The supporting middle and ring fingers have sampled minimum
separations of 2.88 and 3.74 mm from the primary hand. Check these spaces,
thumb orientation and wrist curvature in both views. The rifle support
thumb arches more than in the guide. The reference inset places the short
finger toward the muzzle. This study retains the left hand's anatomical
finger order. Both rifle grips keep the right index above the trigger.
The reference silhouettes are approximate. The approved geometry and
materials remain unchanged.

The [early failure](../../reports/ranged_weapons/20261229T095029187942Z/console.log)
had 19 pistol crossings. The [wider grip](../../reports/ranged_weapons/20261229T100502849436Z/voran-eye.jpg)
exposed the backstrap and failed index/middle separation. The
[previous handling test](../../reports/ranged_weapons/20261229T100832538148Z/fitted-hands.mp4)
predates the 4 mm adjustment to the VORAN hand. Preserve earlier
receipts and [image identities](images/manifest.json) for comparison.

The [headless handling check](../../reports/ranged_weapons/20261229T101307989157Z/console.log)
sampled all 132 frames on each of the three weapons. Each sequence used
31 distinct relative configurations. The reverse travel shares the
outbound samples. The test detected no new finger crossings or contact
between the left thumb and index. At pickup, the pistol base was 0.23 mm
from the palm. The rifle magazine was 0.42 mm from the palm with the five
digits within 1.30 mm. These are sampled clearances, with the original
inherited mesh pairs excluded. The test does not establish pressure or
continuous clearance. In particular the VORAN wrist has a maximum edge
length change near 70% in the shader bend. Review the crease before use.

### Fitted weapon review

**Earlier static candidates.** Each view uses the approved
survivor GLB (SHA-256 prefix `5c1c2ca0`) with separate poses on the two
3,087-vertex hands. The earlier rejected meshes and the cylinder remain
separate. No gameplay, reload, sound or animation changes were made here.

| VORAN thumb side | VORAN index side |
| --- | --- |
| ![Support thumb and web](../../reports/ranged_weapons/20261229T092640030210Z/voran-thumb.jpg) | ![Primary hand and supporting fingertips](../../reports/ranged_weapons/20261229T092640030210Z/voran-index.jpg) |
| [First person](../../reports/ranged_weapons/20261229T092640030210Z/voran-eye.jpg) | [External three-quarter view](../../reports/ranged_weapons/20261229T092640030210Z/voran-external.jpg) |

The [first fit](../../reports/ranged_weapons/20261229T091135012658Z/console.log)
crossed the pistol and folded the left thumb web. The
[first clear pose](../../reports/ranged_weapons/20261229T091714698665Z/voran-external.jpg)
still had a loose little finger. Rotating the supporting palm and posing
the digits separately brought the four supporting fingers within 0.46 to
1.09 mm of the right hand. The [VORAN log](../../reports/ranged_weapons/20261229T092640030210Z/console.log)
gives a 0.42 mm minimum between right palm and pistol, 1.70 mm between
the left palm region and the right hand, and 1.25 mm between the left
thumb and right hand. Check the visible space at the back of the grip,
the thumb overlap and the left middle finger silhouette in particular.
Use the [photo sources](../../authoring/ranged_weapons/NOTICE.md#voran-static-study)
for comparison. The photos are external and could not be displayed
alongside this review.

| Model | Thumb side | Index side | Front support | First person | External |
| --- | --- | --- | --- | --- | --- |
| KORVEN | [Thumb](../../reports/ranged_weapons/20261229T092250469108Z/korven-thumb.jpg) | [Fingers](../../reports/ranged_weapons/20261229T092250469108Z/korven-index.jpg) | [Palm](../../reports/ranged_weapons/20261229T092250469108Z/korven-support.jpg) | [Player](../../reports/ranged_weapons/20261229T092250469108Z/korven-eye.jpg) | [Both hands](../../reports/ranged_weapons/20261229T092250469108Z/korven-external.jpg) |
| KORVEN Holo | [Thumb](../../reports/ranged_weapons/20261229T092250469108Z/korven_holo-thumb.jpg) | [Fingers](../../reports/ranged_weapons/20261229T092250469108Z/korven_holo-index.jpg) | [Palm](../../reports/ranged_weapons/20261229T092250469108Z/korven_holo-support.jpg) | [Player](../../reports/ranged_weapons/20261229T092250469108Z/korven_holo-eye.jpg) | [Both hands](../../reports/ranged_weapons/20261229T092250469108Z/korven_holo-external.jpg) |

Both rifles showed ten triangle crossings beneath the fore-end on the
[first pass](../../reports/ranged_weapons/20261229T091910536552Z/console.log).
Lowering the support by 2.1 mm resolved them on
[both meshes](../../reports/ranged_weapons/20261229T092250469108Z/console.log).
The closest palm samples are 1.28 mm on the right and 3.40 mm on the
left. Inspect the support palm gap, the index position and the low carry
with and without the optic. The external camera shows the isolated
forearms, including their ends. This is not a full-body test.

The [reproduction commands and controls](../../authoring/ranged_weapons/README.md#fitted-weapon-review)
check joint limits, hand self-contact, seam copies, palm drift, UV and
colour data, and triangle crossings between the hands and the props.
Distances are local minima by region. A small value alone does not establish
a firm grip. No static pass covers the previous left thumb and index
crossing during magazine pickup. Wait for visual approval before motion,
then inspect the whole transfer and repeat the old failure interval.

[Headless run one](../../reports/ranged_weapons/20261229T092732999328Z/run.json)
and [run two](../../reports/ranged_weapons/20261229T092826878753Z/run.json)
used identical input hashes and reproduced the rendered measurements.
Each checked 20,190 model triangles, 71,957 candidate pairs and 3,880
pairs with overlapping bounds. Whole-process CPU took 6.89 and 6.86 s.
Peak working sets were 622,706,688 and 623,071,232 bytes. The rifle
capture predates the last VORAN-only edits to the profile file. Both
rifle profiles are unchanged. The authoring checks do not measure
gameplay cost, allocation counts or GPU time.

### Fitted GLB workbench

![One straight 20 mm bar. Palms above, knuckles below](../../reports/ranged_weapons/20261229T085850196198Z/grip.jpg)

[Thumb side](../../reports/ranged_weapons/20261229T085606664608Z/thumb-side.jpg)
and [little-finger side](../../reports/ranged_weapons/20261229T085606664608Z/little-side.jpg)
show each hand from its own camera. HandL is on the left of each comparison.
The [five-angle sheet](../../reports/ranged_weapons/20261229T085606664608Z/paired.jpg)
compares 05B, FP_PickWide tick 38 and the adjusted grip from top to bottom.

The previous workbench bypassed the approved fit by loading construction
hands from the MeshLibrary. The [editor](../../authoring/hand_rig/README.md#original-hand-workbench)
now reads the fitted survivor GLB directly. Reset binds the 3,087-vertex
open hands. Fit bar uses the 2,170-vertex PowerGrip. Each has a separate
[anatomical map](../../authoring/hand_rig/fitted_layout.gd) and guard.
The [initial closed fit](../../reports/ranged_weapons/20261229T085212002639Z/console.log)
crossed the thumb and index. Opening the thumb to the first clear position
keeps it against the outside of the index. The earlier construction pose
and weapon studies below remain historical comparisons.

The [full comparison](../../reports/ranged_weapons/20261229T085606664608Z/console.log)
and [straight bar check](../../reports/ranged_weapons/20261229T085850196198Z/console.log)
passed 636 assertions each. Both hands have a 0.033 mm minimum palm clearance,
0.035 to 0.037 mm finger clearances and a sampled 0.044 mm thumb-to-index
gap. No inherited triangle intersections were allowed on the shaft.
The two inherited patch contacts on each open bind are tracked separately.
The checks cover the sampled surfaces, signed UVs, colors, split vertices,
joint controls and pose round trip. They cannot establish contact pressure
or continuous motion. The angular silhouettes of the underlying shaft
knuckles remain visible in close-up.

The [last isolated receipt](../../reports/ranged_weapons/20261229T085850196198Z/run.json)
records a 20-evaluation fit at 1.34 seconds and 66,192 retained bytes.
Whole-process CPU was 12.98 seconds and peak working set was 1,124,687,872
bytes including GLB loading and capture. No gameplay, GPU or allocation-count
comparison was made. Keep the trial isolated pending review. After visual approval
fit both actual weapons and compare VORAN against photographs before animation.

### Previous construction hand workbench

![Both hands with joint controls and a 20 mm bar](../../reports/ranged_weapons/20261228T215530447500Z/editor.jpg)

[Five angles](../../reports/ranged_weapons/20261228T215530447500Z/paired.jpg)
show the left and right hand at the same scale. The rows are the source,
the pose alone and the pose on the fixture. The [palm view](../../reports/ranged_weapons/20261228T215530447500Z/palms.jpg)
shows the original skin and nails. All ten digits reach the fixture. The side
views show clearance behind the cylinder, so a firm palm seat is still open.
There is no weapon pose approval or animation change.

The [previous pistol test](../../reports/ranged_weapons/20261228T213239557739Z/console.log)
preserved finger sizes but reported 31 palm points inside the pistol and
five digit points inside the other hand. Keep the [thumb side](../../reports/ranged_weapons/20261228T213239557739Z/thumb-side.jpg)
and [trigger side](../../reports/ranged_weapons/20261228T213239557739Z/trigger-side.jpg)
for comparison. The first workbench [render](../../reports/ranged_weapons/20261228T215120165631Z/palms.jpg)
had pointed tips because the idle shader bend stopped partway across a
curled pad. Its [sheet](../../reports/ranged_weapons/20261228T215120165631Z/paired.jpg)
was cropped. The [corrected preview](../../reports/ranged_weapons/20261228T215306648899Z/palms.jpg)
preserves the skin and bypasses idle flex in posed previews only.

Reproduce with the [local workbench](../../authoring/hand_rig/README.md#original-hand-workbench).
The [isolated check](../../reports/ranged_weapons/20261228T215530447500Z/console.log)
passed 556 assertions plus scripted editor checks. The worst length and pad
changes were 0.000031 and 0.000006 mm. The three inherited thumb-web
patch intersections per side are tracked at triangle level. The bar pose
also passed with no attachment exceptions. Static surface samples cannot
certify continuous movement or every possible fold.

The same fit used 71 evaluations in [headless run one](../../reports/ranged_weapons/20261228T215458803712Z/run.json)
and [run two](../../reports/ranged_weapons/20261228T215614013354Z/run.json).
The solver took 1.57 and 2.79 seconds, retaining 96,656 bytes in each run.
Whole-check CPU was 8.91 and 10.13 seconds. Sampled peak working sets were
157,577,216 and 158,314,496 bytes. The rendered check includes capture and
image processing. No GPU or allocation-count comparison with gameplay
exists. Leave this authoring tool out of normal play.

Next, prove palm seating, contact and existing hand dimensions on the actual
objects. Compare the VORAN against photographs from both sides with the
original skin and get visual approval before any new animation work.

### Revised nails and wrists

![Thumb side with revised wrist taper](../../reports/ranged_weapons/20261228T212319065656Z/thumb-side.jpg)

![Trigger side with individual nail shapes](../../reports/ranged_weapons/20261228T212319065656Z/trigger-side.jpg)

The [first pass](../../reports/ranged_weapons/20261228T212232936902Z/trigger-side.jpg)
lost the stripes but left sharp nail corners. The second pass rounds
the edges, softens the cuticle and preserves each nail's shape.
[Paired views](../../reports/ranged_weapons/20261228T212319065656Z/grips.jpg)
and [static measurements](../../reports/ranged_weapons/20261228T212319065656Z/console.log)
cover both hands. The pose build took 56,746 microseconds, retaining
1,677,920 bytes. This is authoring evidence only. Player review of the
taper and nail finish is still open. No animation files changed.

### Earlier static wrist and nail review

![Revised thumb side](../../reports/ranged_weapons/20261228T212003484521Z/thumb-side.jpg)

![Revised trigger side](../../reports/ranged_weapons/20261228T212003484521Z/trigger-side.jpg)

The [paired wrist check](../../reports/ranged_weapons/20261228T212003484521Z/grips.jpg)
shows both hands against the source. The [static measurements](../../reports/ranged_weapons/20261228T212003484521Z/console.log)
passed on this pose. The nails still show fine regular lines. Review
both sides before any animation work.

### Previous VORAN study, static only

![Thumb side of the new static grip](../../reports/ranged_weapons/20261228T211526313286Z/thumb-side.jpg)

![Trigger side of the same grip](../../reports/ranged_weapons/20261228T211526313286Z/trigger-side.jpg)

The previous grip was rejected despite passing sampled motion tests.
The [new static study](../../authoring/ranged_weapons/README.md#static-voran-study)
starts from the unbent hand. Both wrists, the thumb web and the cascade
of the support fingertips were authored against external photo references.
[Five angles per hand](../../reports/ranged_weapons/20261228T211526313286Z/grips.jpg)
and [the rear view](../../reports/ranged_weapons/20261228T211526313286Z/eye.jpg)
show the result. The nails still look uniform and there is a narrow
strip of grip between the palms. Check this and the crease across
the right palm before accepting the silhouette.

[First static attempt](../../reports/ranged_weapons/20261228T210643609716Z/trigger-side.jpg)
had intersecting fingers. The [first large comparison](../../reports/ranged_weapons/20261228T211229250165Z/eye.jpg)
exposed the gap at the heel and its [measurements](../../reports/ranged_weapons/20261228T211229250165Z/console.log)
showed excess compression of the middle and ring pads. A subsequent
heel change crossed the frame in 20261228T211341349062Z. The
[latest log](../../reports/ranged_weapons/20261228T211526313286Z/console.log) reports no detected
overlaps and all ten profiles within 0.30 mm. Building the two poses
took 44,937 microseconds in this capture, retaining 1,677,920 bytes.
This measures one static authoring operation. It does not qualify game
performance. Await player review before animation work. All earlier
attempts remain pinned.

### Rejected VORAN motion study

![VORAN from the thumb side](../../reports/ranged_weapons/20261228T205454668673Z/thumb-side.jpg)

![VORAN from the trigger side](../../reports/ranged_weapons/20261228T205454668673Z/trigger-side.jpg)

Compare the earlier [thumb web](../../reports/ranged_weapons/20261228T204250274620Z/web.jpg)
and [little finger](../../reports/ranged_weapons/20261228T204250274620Z/trigger-side.jpg)
with the [unobstructed web](../../reports/ranged_weapons/20261228T205454668673Z/web.jpg)
and [underside](../../reports/ranged_weapons/20261228T205454668673Z/underside.jpg).
The revised palm cups the grip and the little knuckle follows the back
of the hand. Its pad gap fell from 3.03 to 0.92 mm. The support thumb
moved from 2.71 to 0.86 mm. See the [paired views](../../reports/ranged_weapons/20261228T205454668673Z/grips.jpg)
and [eight pistol poses](../../reports/ranged_weapons/20261228T205454668673Z/pistol.jpg).
The [motion check](../../reports/ranged_weapons/20261228T205650074605Z/console.log)
found no overlaps on either weapon at the sampled times.

### Earlier two-weapon comparisons

![Previous two-weapon close-ups](../../reports/ranged_weapons/20261228T193916903168Z/closeups.jpg)

Previous comparison. The first six frames show VORAN and the next six
KORVEN. The reverse side of the rifle magazine can hide a crossing.

![Rigged two-weapon close-ups](../../reports/ranged_weapons/20261228T200029919652Z/closeups.jpg)

First shared rig comparison from the same cameras. The VORAN support
fingers settle closer to the shooting hand. The KORVEN spare is held by
five digits. Check the right thumb crease and the pistol magazine pinch.
[Five-angle neutral study](../../reports/ranged_weapons/20261228T200029919652Z/grips.jpg)
and [motion](../../reports/ranged_weapons/20261228T200029919652Z/Clyoan-study.mp4)
include both sides. These are isolated Godot 4.7.2 Forward+ captures on an
RTX 4050 Laptop GPU. No saved world or input was used. The pinned evidence
remains in its original receipt folders. See [image hashes](images/manifest.json).

## Changes and verification

[The shared rig](../../authoring/hand_rig/README.md) applies joint limits,
object contact and mutual finger separation. It fits the rear hand before
using it as an additional support surface. The trigger moves independently.
The [original self-intersection check](../../reports/ranged_weapons/20261228T194609597278Z/console.log)
reports crossings in samples 105–112 of 113 for the left rifle hand.
[The new run](../../reports/ranged_weapons/20261228T200029919652Z/console.log) repeats the
check on both hands and both grips and tests transfer at 10 ms intervals
around release and return. The [study log](../../authoring/ranged_weapons/README.md)
records the rejected attempts and measured cost.

## Remaining work

Review the grips, weapon handoff, spare swap and firing on a full body before
considering use in gameplay. The wrist starts from an item guide. A small gap cannot prove
load transfer. Check folds at the thumb web and the base of the palm.
Preserve the current tool and empty-hand fits during performance comparisons.

## Reproduce the earlier motion study

Use the [protected commands](../../authoring/ranged_weapons/README.md#reproduce-from-terraforest).
Run the rig and probe checks before rendering. Use the `voran` mode for
the updated pistol views. For the earlier two-weapon sheet, look at the
rifle pickup. View the lower centre
close-up and inspect the paired neutral views around 3.49 s of the rifle
sequence. The optical sight variant shares the same hand bank.
