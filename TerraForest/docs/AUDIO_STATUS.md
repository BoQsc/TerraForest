# Audio direction and status

## Stillwood, 1 January 2027

[Stillwood](../addons/stillwood/README.md) is the only gameplay audio system.
Its library holds 196 edits for 87 actions, including 189 one-shots and
seven loops. The axe cuts are provisionally accepted and the tree fall is
approved. The Survivor pickaxe on granite is approved. Other sounds still need review. Night and
rain are manual audio previews until the world supplies those conditions.

### Survivor pickaxe on granite

The first granite strike in the 1 January listening comparison is the
reference. The [yard](../addons/addon_character_calibration/anatomy/pick_stone.gd)
plays an air rush at 0.82 speed and a granite strike at normal pitch.
The [Stillwood bake](../tools/bake_stillwood.gd) uses the same procedural
sources. The old recording and its two edits are retired.

The first-person pick starts the rush eight ticks before the tick 38
contact at 60 Hz. A cancelled wind-up stays silent. A miss after the rush
has no second swing or impact. Only a confirmed stone contact plays
`work/pick`. Other materials retain their own responses. Remote listeners
receive the spatial impact once. Original keeps its existing swing timing.
The [playback test](../tests/stillwood.gd) checks the decoded PCM, local
and remote channels, mute and misses. The [action test](../tests/player_view_selection.gd)
checks the timing independently of the audio device.

On 1 January 2027 the protected [comparison](../reports/checks/20270101T050134157699Z/run.json)
alternated the old and new cues on one prepared mixer, seed 44017. For
200 strikes the old pair of alternatives dispatched 200 voices and mixed
11,157,100 frames in 343–594 million thread cycles. The approved rush
and impact dispatched 400 voices and mixed 6,988,800 frames in 109–206
million cycles, with zero drops or retained objects. The two initial
controls measured 363 and 451 million cycles. The process heap peaked at
74,291,178 bytes with both banks loaded. Lossless playback adds 5,262
bytes on disk and 6,688 bytes at mixer preparation, with the same 334
objects. The [decode check](../reports/checks/20270101T045810590277Z/run.json)
found no change to the other 194 clips. Neither test draws frames.

### Walking and running

The [footstep recordings](../authoring/stillwood/sources.json) cover grass
and leaves, dirt, boards, stone, water, steel, snow and mud. Each has a
walking and running performance with two or three variations. Starts still
trigger after 0.15 m. At normal speeds a walk now sounds about twice per
second and a sprint about three times. Crouch keeps the short stride.
Movement speed, hearing rules and the surface probe are unchanged.

The [playback checks](STILLWOOD_VALIDATION.md#walking-and-running) cover
both local and nearby players. First-person listening on the player's
hardware remains open. Check the transition to a sprint, the first step
after a stop and the change from grass to boards.

### Starting a session

Enter a world normally. The Audio page preserves volume and mute preferences.
`--no-audio` or `terraforest/audio=false` skips the mixer entirely.
No save migration is needed. The game ignores old pack assignments.

The former addon, pack loader, audition tools, example mod, separate
weapon players, recordings, archive and comparison switch were removed.
The footstep timing helper moved with its Godot resource identity to
[world runtime](../addons/world_runtime/footstep_cadence.gd). [Historical
evidence and notices](evidence/audio_runtime/README.md) stay outside exports.

Close actions, remote players and infected actors share one voice budget.
The mine's shift bell keeps its native waveform. Stillwood prepares it when
the mine becomes resident and plays it on Effects. The bell animation and
AI hearing remain gameplay events even if the player mutes the game.

### Populated island comparison

After removal the protected read-only M05 test followed the same 48
positions (hash 3085495804) and actor states (4098102462). Six zombies
were active after resuming simulation. All 200 accelerated starts and
32 paced actions played. The first pass captured 266,240 stereo frames
with peak 0.468, zero drops and no lost frames. The world integration
test passed 16 checks and the silent launch passed three. All 4,265
fixture files matched their expected hashes before and after the tests.

The [validation record](STILLWOOD_VALIDATION.md) includes the reproduction
procedure and the measurements from the earlier default change. The
historical comparisons below predate removal of the earlier mixer.

The [retirement checks](STILLWOOD_VALIDATION.md#removal-of-the-former-system)
include the separate, pre-existing barrel-chain fixture failure. Return to
that fixture when reconciling the standard chain and crater admission rules.

### Remaining checks

- Confirm levels, foot placement, surface transitions, loop seams and
  distance by ear during first-person play. Keep the approved fall.
- Check full-quality travel on target hardware, dense fire sources,
  multiplayer and packaged playback when storage admission permits.
  Headless measurements here cover audio and simulation only.
- Revisit shoreline materials, obstruction, caves and weather as the
  game exposes better environment information. Check candidate fairness
  in dense settlements before changing emitter budgets. Measure memory
  and decode time again before expanding the resident sound library.

### Earlier world adapter comparison

The [activity test](../tests/stillwood_activity.gd) runs 100 groups of 240
headless ticks. Each group has six foot contacts, a chop, inventory open
and close, one infected vocalization, a forest bed and reset. Seed 44017.
The roof and forest result is fixed and the water probe returns dry. All
runs produced 1,100 playback starts, zero drops and 410 additional live
objects on setup. The first two runs used the previous 55-action adapter.
The final version made 1,500 depth queries. These are simulated observations.
There is no GPU, world streaming, native water traversal or device playback
in this comparison.

| Run | Process CPU ms | Peak working set bytes | 24,000 ticks ms |
| --- | ---: | ---: | ---: |
| 55 actions 1 | 1109.4 | 189267968 | 208.930 |
| 55 actions 2 | 1109.4 | 189362176 | 211.409 |
| 78 actions 1 | 1109.4 | 178163712 | 232.071 |
| 78 actions 2 | 1187.5 | 178307072 | 228.037 |
| 78 actions 3 | 1328.1 | 177500160 | 353.256 |

The test retained 10,514,444 net bytes over dispatch in both versions.
Preparation rose from 5,427,806 to 5,430,906 bytes. Engine peak rose from
91,583,233 to 91,765,928 bytes. The first fixture left playbacks at
shutdown. Explicit startup and drain time resolved it before comparison.
An intermediate version loaded additional test dependencies and reached
148,893,915 bytes of engine peak. Owner tests now load separately.
Earlier 78-action runs before skipping redundant walking checks measured
292.288, 347.445 and 300.712 ms. At this stage the higher median and
variance kept the trial disabled. The later island and sustained tests
above followed changes to movement checks and playback preparation.

### Earlier mixer comparison

An intermediate integration test timed out. After the distance check was
given an explicit float type, two runs completed, including an uncapped run.
The normal report runner refused storage admission at
`reports/checks/20261227T022451621956Z/run.json`.
These runs used `tools/godot_process.py` headless on a private Windows
desktop with console output only. Godot warns about the reserved NUL log path.
No budget changed. No world was saved.

The cost fixture uses Godot 4.7.2.stable.steam.ed1daf0bf, seed 44017 and
1,000 groups of two surface contacts, an infected call, a hit, wood, stone
and a fire. Every run started and stopped 7,000 voices, updated 1,000 loops
and dropped zero requests. The control sequence matches across runs. The
recordings differ by design. CPU covers the whole child process. Prepare and
dispatch are wall time. Peak WS is the Windows process peak working set.
All memory deltas below are in bytes. No rendering or GPU work was involved.

| Run order | CPU ms | Peak WS | Prepare ms | Dispatch ms |
| --- | ---: | ---: | ---: | ---: |
| Production 1 | 1218.8 | 139104256 | 86.900 | 884.674 |
| Production 2 | 1406.2 | 139137024 | 82.501 | 1102.164 |
| Stillwood 1 | 796.9 | 138166272 | 25.256 | 537.556 |
| Production 3 | 1250.0 | 138899456 | 77.579 | 939.770 |
| Stillwood 2 | 796.9 | 138203136 | 20.991 | 539.565 |
| Production 4 | 1296.9 | 138682368 | 101.391 | 962.683 |
| Stillwood 3 | 859.4 | 138235904 | 20.304 | 616.304 |

| Preparation and dispatch | Production | Stillwood |
| --- | ---: | ---: |
| Net engine heap after preparation | 5656137 | 5574900 |
| Additional live objects after preparation | 195 | 413 |
| Net engine heap during dispatch | 22600 | 75284 |
| Engine peak | 68923953 | 68858954 |

Earlier unchanged warm runs used 1,781.2 and 1,500.0 ms CPU with 1,312.701
and 1,051.851 ms dispatch. Preparing the first PCM version retained
14,084,020 bytes. Runtime compression reduced memory but slowed preparation.
The current offline bake retains lossless felling and moves encoding out of
startup. SHA-256 prefixes are ff3b04906cf1 for the 4,755,731-byte library and
ca6cc8f2e331 for the cue sheet.

Dispatch and CPU were lower in this short test. More objects stayed alive
after preparation and net memory during dispatch rose. Net bytes cannot
establish allocation counts. This early result kept the trial opt-in
pending the sustained and populated comparisons above.

## Second Walker, first listening study, 26 December 2026

The requested direction is a serious, tense survival game. A vulnerable
listener needs to hear weight up close and recognize danger at a distance.
The planned PS3-era visuals do not set a ceiling on recording fidelity.
The initial 24-second study uses ten newly generated OpenAI Sound takes
mixed at 48 kHz in stereo. The WAV and MP3, six isolated listening tests,
input hashes, prompts and mix recipe are separate local auditions. No part
of this study has been imported into the game or approved for gameplay.

The design starts with what a stationary listener can infer.

- Can you hear the load on the walker's back? Separate the boot landing,
  loose material settling and strap motion. Test light and laden traversal
  at the same pace. A pitch change alone cannot convey the difference.
- Can you place the distant shot and hear the size of the valley? Keep a
  dry source and a separate environmental response so a doorway or a ridge
  can change the reflection without replaying the source.
- When you stop, can you tell that something else is still moving? Player
  motion, breath, weather and other actors have independent timing. A
  localizable threat should come from a real actor or world event. Leave
  enough quiet for it to be noticed without a musical cue.

## Retired trial, 26 December 2026

The earlier replacement followed the previous event list and failed its
listening review. Its 132 replacement clips and 100 extras were deleted.
The following historical figures describe that retired experiment only.

The initial two warm baseline runs dispatched 7,000 events each in 348 and
313 ms. The first PCM loop build reached 75.7 MB engine peak against 69.6 MB.
Ogg lowered that trial to 67.7 MB. The expanded fixture also preloads the
combat, mine and lab scripts. Its first run leaked six pending playbacks on
shutdown. Allowing mixer startup and stopping the voices before teardown fixed
the test. The final baseline/trial pair completed 7,000 requests each without
drops. World preparation took 140/59 ms including impact setup, with 203/229
additional objects, 6.27/3.55 MB net heap and 4,886,192/2,914,582 manifest
bytes. Dispatch took 547/415 ms with 27,644/33,716 net bytes. Whole process
CPU was 1,625 ms in each, peak working set 150.94/150.29 MB. No GPU work
was under test. Timing varied across pairs. Total allocation counts, sustained
mixing, full-world costs, export and listening acceptance remain unverified.
