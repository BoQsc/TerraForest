# Audio direction and status

## Stillwood, 27 December 2026

[Stillwood](../addons/stillwood/README.md) is the independent survival sound
library and default playback system. Its 78 actions use 189 one-shots and seven
loops. The axe contacts are provisionally accepted. The tree fall is approved.
Both come from Dry Timber and stay lossless in the engine. The rest of the
library awaits listening feedback. A separate blade slash was omitted.

Start a world normally for Stillwood. The [guide](../addons/stillwood/README.md)
covers the actions and manual ambience previews. Use `-- --legacy-audio`
for a comparison with the old system or `-- --no-audio` for silence.
The rejected TerraSound trial, its switch,
media, source files and credit entry have been removed.

### Verification and cost

The Stillwood test passed 2,252 checks. All 196 streams were selected for
playback. The second integration pass added 23 actions with 52 variants.
In total, 76 actions with 194 clips follow gameplay or environmental inputs.
Night and rain are audio-only choices in the Audio page and default off.
The game does not currently supply weather or day/night state. Link these
controls to real conditions if those systems arrive.

Checks used an in-memory host plus native inventory, pickup, crafting and
consumption transactions. Water transfer results used a test double.
The tests cover independent ambience controls, interrupted actions,
remote inventory isolation, material responses, voice selection, loop
limits and resets. The ground pickup fixture originally lacked the current
boulder and ownership interfaces. After adding them, all 31 checks passed,
including the successful hand pickup signal. Player survival passed 31.
The production audio test passed 52, player life passed 19 and door
component reported no failures.

### Populated island comparison

One session choice controls world audio and combat. Normal play skips
the original weapon banks and the old audition logger. The two paths
share world observations and volume settings. No save format changed.

On the read-only M05 island, six zombies were active. The matched runs
covered movement, material sampling, ambience, fire updates, actor calls,
tree strikes, gunfire and stone hits. The engine mixed sound with no lost
capture frames or dropped requests. The test stopped normal player
physics to replay identical positions, then resumed the live world.
The normal world passed all 16 audio checks, and `--no-audio` passed
three silence checks. The blast range now tracks the simulation slider.

The earlier short tests mixed startup and teardown into the CPU figure.
Seven timed 12-second runs now isolate the playback interval, including
engine mixing and deferred starts. Median process cycles fell **4.5%**
and synchronous dispatch cycles fell **28.4%**. The larger bank kept
119 more live objects at setup but created 211 fewer objects overall
during setup and used 1,078,197 fewer bytes. Playback created 809
objects versus 821. Every run served 86 sounds and 72 loop updates.

Headless physics intervals varied in both modes. A separate trace
through the scene queue measured Stillwood's median work at 114–120 µs
per tick and at most 491 µs before any interval over 20 ms. The source
of the longer waits remains open. Check pacing during the rendered
travel pass before drawing conclusions about presentation.

See [measurements and reproduction](STILLWOOD_VALIDATION.md). These are
audio and headless simulation results. No rendering, streaming or graphics
settings changed. The development report and scratch budgets remain
saturated. Record a full-quality travel pass when space is available.
Packaged playback, end-to-end multiplayer and listening on a physical
device still need separate checks. The comparisons below document earlier
iterations and their limitations.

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

## Legacy audio foundation and first playable slice — 2026-11-03

The following pack, configuration and voice limits apply to `--legacy-audio`.

The optional addon, versioned data-only packs, curated NOX content, surface
footsteps, forest bed and physical fire loops are implemented. This closes the
first two stages of the audio proposal within the boundaries below. The full
world soundscape and listening/performance acceptance remain open.

See the [addon/API/content guide](../addons/audio_runtime/README.md),
[replacement example](../mods/example_audio/README.md) and
[engineering evidence](evidence/audio_runtime/README.md).

## Implemented scope

- Optional session attachment; no world-save component or migration.
- Stable semantic events and caller-owned loop handles; fixed 32+4 voice pools,
  eight positional-loop cap, priority admission and cancellation-safe beds.
- Explicit startup configuration, dependencies, replacements, context selection,
  fallback, repeat avoidance, input limits and atomic external-set rejection.
- 82 NOX recordings/derivatives, 23 definitions, 4,500,376 encoded bytes; archive,
  source-member and derivative hashes plus retained CC0 evidence and credits.
- One-player actual-distance steps with floor/material lookup, bounded native
  terrain queries, fallback and pause/flight/swim/drive/teleport suppression.
- Onset correction: 0.15 m lead-in sampled at 60 Hz; material lookup updates a
  cache without delaying playback. See [footstep delay](../issues/footstep-delay/README.md).
- Forest-cell/roof-based ambience and bounded existing nearby fire placements,
  plus visible held torch sound. Mixer controls for addon playback.
- Held torch level reduced by 6 dB on 2026-11-04, on creation and moving-loop
  updates; placed-fire levels retain their pack settings. User listening review
  of the revised mix remains open in the existing listening-acceptance row below.

## Required follow-up

| Requirement | Current limit and reason | Return trigger / evidence needed |
| --- | --- | --- |
| Listening acceptance | Levels, cadence, randomization and loop seams have engineering checks but no user listening approval | Play walk/run routes across materials and approach/leave fires; accept or revise recordings and mix |
| Foot-plant alignment | First slice uses actual distance; authored gait contacts vary across tools | Establish common locomotion/contact events; record synchronized first/third-person walk/run/crouch/landing evidence |
| Full terrain mapping | Natural surface fallback is grass/rock with explicit materials, water and high-altitude snow; sand/gravel/leaves need richer context | Expose existing authoritative biome/cover context without new per-frame world sampling; verify representative shores, underground and painted terrain |
| Environment transitions | Forest occupancy uses 128 m renderer cells and one roof probe, so edges/interiors are coarse | Add authoritative environment zones/time/weather context; listening evidence for edge, cave and indoor transitions |
| Other world adapters | River/stream geometry, vehicle RPM/load, character vocals, doors, tools and combat are later stage work | Connect their existing authoritative events/state to the shared API; verify activation/retirement, repetition, priority and mute |
| Existing combat mixer | Synthesized combat retains its original pool; the new Audio page currently controls addon playback | Route combat through semantic events with an explicit synthesized fallback; preserve AI hearing and damage timing |
| Dense emitter scheduling | First slice reuses native collision residency, caps fire candidates at 128 and keeps at most eight loops; candidate ordering is not a globally nearest guarantee | Native region/emitter descriptors and fair bounded selection; demonstrate dense settlements and high-speed travel without whole-world scans or starvation |
| Obstruction and acoustics | Roof probe only, without wall occlusion or room reverb | Add budgeted cached obstruction/environment policy; compare audible transitions and runtime cost |
| Larger content libraries | Startup-loaded encoded content has a 48 MiB limit; no streaming cache/eviction | A measured larger library requires it; validate memory, decode load and hitch-free prefetch/retirement |
| Representative performance | Scoped headless and graphical correctness are not old-laptop or populated travel qualification | Record audio CPU, heap, drops and frame-time deltas on target hardware with dense sources and travel |

Tests do not authorize broad claims about world acoustics or human acceptance.
Executable/native mods retain the existing explicit trust model; audio data packs
do not install scripts or native libraries.

## Kaino export boundary — 2026-11-09

The already admitted Kaino WAVs are consumed by the existing custom decoder;
Godot's WAV importer rejects 211 of their original headers. Their import mode is
now [Keep File (exported as is)](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/import_process.html),
including existing split recordings. All 277 WAV source bytes and inherited
notices remain unchanged. The selection JSON and CC0 legal text are exported.
Resource paths remain `res://` through FileAccess so decoding works inside the
PCK as well as source; loose user paths remain supported.

Export passes with the existing engine and fourteen matching native libraries.
`reports/performance_changes/pack_contracts_20261109T091454Z/audio_pack_paths`
passes all five selected sounds in the actual executable; decoded PCM hashes,
sample rates and channels equal the source check `reports/checks/20261109T085551679602Z`.
This repairs delivery, not mixing/listening acceptance or new sound adapters.
