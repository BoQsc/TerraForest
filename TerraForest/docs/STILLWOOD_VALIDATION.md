# Stillwood playback measurements

## Walking and running

30 December 2026. At `c4e5cf27` both gaits drew from the same pool.
All 38 files lasted longer than one step at full speed, even at the
1.04× run pitch. The new walk cuts last 280–310 ms and the run cuts
220–250 ms. The first 5 ms window within 18 dB of each clip's loudest
window starts at 5–15 ms. The other 158 media hashes match. The library
went from 4,755,731 to 4,565,355 bytes. The new library and index SHA-256
prefixes are `93150a293ce5` and `f25f1c8071f9`.

Use the [protected commands](../addons/stillwood/README.md#rebuild-and-verify)
with the same tests against each bank, mixer and cadence helper. Godot
4.7.2 Steam ed1daf0bf ran headless on a private Windows desktop at 60 Hz
with seed 44017, 44.1 kHz mix rate and no GPU work. Timings use warm files
and a fresh process for each run. Console results only, no saved world.

The [step test](../tests/stillwood_cost.gd) runs 1.8 million movement ticks.
Each surface gets 125 repeats of ten seconds at each of 5.5, 9.9 and 2.6 m/s.
Queued local starts are cancelled before mixing. Walk/run/crouch counts
went from 31/37/15 to 21/31/15 per ten seconds. The second pass starts
and decodes 1,600 contacts independently of cadence. It uses the selected
streams and their actual pitch with one playback per contact. The two
initial unchanged decode runs took 656 and 625 ms of thread CPU.

| Alternating runs, old / new | Pair 1 | Pair 2 | Pair 3 |
| --- | ---: | ---: | ---: |
| Travel and dispatch, thread CPU ms | 1250 / 1188 | 1203 / 1125 | 1547 / 1391 |
| Travel and dispatch, elapsed ms | 1237 / 1206 | 1276 / 1127 | 1625 / 1399 |
| Fixed contacts, thread CPU ms | 516 / 219 | 516 / 203 | 656 / 281 |
| Fixed contacts, elapsed ms | 516 / 218 | 519 / 219 | 666 / 279 |
| Peak working set MiB | 119.9 / 119.4 | 120.1 / 119.3 | 120.1 / 119.2 |

Median thread time per decoded contact fell from 322 to 137 µs. Shorter
recordings reduced output from 45,640,454 to 18,856,110 frames. No voices
dropped. Setup retained 334 objects either way. Engine peak fell from
68,821,824 to 68,663,184 bytes. Both travel passes retained 10,648 bytes.
An earlier cadence-only trial was slightly slower in three pairs. Checking
the valid distance range once and skipping stride selection below the
shortest stride resolved that cost in the combined travel test above.

The [session test](../tests/stillwood_session_cost.gd) with `--steps --audio-ticks`
forces identical contact times for both banks including simultaneous
local and remote steps on every surface, plus combat, fire and ambience.
Two initial unchanged runs used 2.468 and 2.470 billion process cycles
during playback. Three alternating pairs used 2.460/2.287, 2.339/2.402 and
2.398/2.339 billion cycles. Process CPU varied from 422–781 ms before and
453–594 ms after. These session measurements show ordinary variation.
The direct test above isolates the decoding change.

All six sessions completed 114 starts, 72 loop updates and 720 ticks with
zero drops, discarded frames or extra live objects after drain. Setup
registered 353 objects and play registered 838 in both versions. These
counts exclude raw heap calls. Setup heap fell from 5,439,850 to 5,271,046
bytes. Peak engine memory stayed below 98 MB. The new stereo peaks were
0.811–0.881. The first trial of the library test read the older cue sheet
and missed 19 run edits. Matching the sheet to the bank verified all 196.
The headless checks do not cover device latency or player listening approval.

After removing the comparison switch, the normal bank passed 12 cadence
checks, 2,526 library and integration checks, 16 world checks and three
silent-world checks. The fixed workload decoded the same 18,856,110 frames
and the mixed session completed 114 starts with no losses. The offline
rebuild matched all files. The existing [CC0 notice](../addons/stillwood/NOTICE.txt)
covers the eight original text-only Sound takes and their edits.

## Earlier comparisons

27 December 2026 · [audio status](AUDIO_STATUS.md#populated-island-comparison)

The comparison tables below describe the two systems available at
`bd63305e`. Only Stillwood remains in the project. The [current check](#reproduce-stillwood-playback)
runs the same workloads on Stillwood.

## Removal of the former system

The headless workload below ran unchanged in normal Stillwood mode before
removal and again with only Stillwood available. Run it with the
[protected command](#reproduce-stillwood-playback) and
`test = "stillwood_session_cost"`. The bank did not change.
Every accepted run completed 86 starts and 72 loop updates, dropped zero
and drained to zero additional objects. Setup registered 353 objects and
retained 336 in 5,439,738 bytes. Play registered 809 objects including the
fixture. These counts do not measure raw allocation calls.

| 720 ticks per run | Before removal | After removal |
| --- | --- | --- |
| Dispatch, million thread cycles | 117.60, 100.91, 120.42 | 106.20, 96.04, 100.60, 98.60, 92.70 |
| Process, million cycles through play interval | 2253, 2267, 2278 | 2343, 2243, 2284, 2381, 2226 |
| Process CPU during play, ms | 391, 672, 625 | 656, 672, 609, 484, 359 |
| Peak working set through play, MiB | 151.5–151.6 | 149.9–151.1 |
| Net engine bytes during play | 81,120–108,056 | 81,916–109,208 |
| Peak engine bytes through play | 90,581,891 | 89,437,317–89,446,797 |

Median dispatch was 118 versus 99 million cycles. The 17 million cycle
difference in median process cost is within the 25 million cycle spread
of the unchanged runs. There is no claim of faster whole-game playback.
One initial run with a competing Godot job mixed only 479,232 frames and
failed the minimum-duration check. It is excluded above. Two intermediate
checks with a competing process passed with 86 starts and zero drops.

The mine had an independent player that bypassed mute. The Stillwood owner
test prepares the shift, rings it twice within the cooldown and checks
one spatial start at the actual bell, followed by a muted strike. Preparing
and ringing the shift took 43.1–44.4 million cycles with the original
player and 38.5–39.9 million on the shared mixer. It retained 156 versus
160 extra objects and used 15,520 fewer bytes. In isolation the two ring
requests took 0.26–0.36 million cycles instead of 0.15–0.17 million.
The new path includes shared priority, range and volume handling.
The native waveform, cooldown, physical swing and AI hearing are unchanged.

The repeated M05 route matched both position and actor hashes. All 32
paced requests played and the second pass captured 262,144 stereo frames
with peak 0.464 and zero lost frames. No GPU or rendered travel comparison
was performed. World playback, suppression at launch, PX9 actions and
firearm impacts passed 16, 3, 47 and 38 checks respectively. The inventory,
remote avatar, mine and bank checks passed together (2,255 assertions).
The first impact test counted the zombie's reaction as another strike.
It now counts the strike cue separately. The reload test compares each
magazine change to its own starting counts. Short tests allow stopped
voices to drain at exit.

A separate `combat_remote_blast` run failed before sound dispatch both with
the earlier combat files from `bd63305e` and with the cleanup. The fixture
expects standard chains to advance while terrain rejects excavation. The
combat owner defers that blast. The console run also lacked the fixture's
isolated settings directory. Reconcile the crater contract and use the
admitted settings fixture before treating that test as passing. This work
did not change detonation rules. Stillwood's direct blast checks cover the
simulation radius and culling.

## Sustained playback before changing the default

The first comparison used total process CPU from launch to exit. To
separate startup and verification overhead, the revised
[session test](../tests/stillwood_session_cost.gd) times 720 physics ticks
with the same actions for each bank. Both adapters run in one fixed forest
scene with a real listener. Each run has 36 steps, 12 calls, 12 axe strikes,
12 shots, 12 impacts, one forest loop and one fire with 72 updates. Readback,
scanning the stereo buffer, reset and shutdown occur after the measured
interval. The test rejects empty audio, clipping, lost frames or missing
admissions. The driver mixed 44.1 kHz stereo. No other Godot process was
observed by the runtime slot during these seven runs.

| Run | Prep ms | Dispatch M cycles | Process M cycles during play | CPU ms during play | Peak WS MiB through play | Frames mixed |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Legacy 1 | 97.821 | 128.29 | 2268.58 | 484.375 | 154.57 | 528384 |
| Legacy 2 | 129.732 | 136.49 | 2293.42 | 890.625 | 154.05 | 520192 |
| Stillwood 1 | 10.365 | 93.32 | 2163.30 | 437.5 | 153.32 | 524288 |
| Legacy 3 | 115.817 | 130.32 | 2287.22 | 687.5 | 154.50 | 524288 |
| Stillwood 2 | 10.822 | 93.40 | 2180.30 | 375 | 152.42 | 524288 |
| Legacy 4 | 105.998 | 130.65 | 2277.73 | 562.5 | 154.30 | 528384 |
| Stillwood 3 | 11.099 | 96.88 | 2246.08 | 656.25 | 152.72 | 524288 |

Windows process cycle counters bracket the two console markers. They
include the engine main thread, deferred callbacks, audio mixing and
normal engine housekeeping. They exclude loading the bank. The first
two legacy controls differed by 24.84 million cycles (1.1%). Differences
between adjacent runs were 130.12, 106.92 and 31.64 million cycles in
Stillwood's favor. Median process cycles dropped 4.5% and median
synchronous dispatch dropped from 130.49 to 93.40 million cycles,
or 181 to 130 thousand cycles per tick including requests. The CPU
time counter has coarse 15.625 ms increments and greater variance.
The main thread alone, including generic engine work, was within noise.
Use process cycles to compare the combined workload.

The test checks the ObjectID generation interval against 128 known
transient objects and two boundary markers on this Godot build. It
counts registrations including objects freed within the interval.
This is an engine object count. It excludes raw allocator calls.
Setup created 564 versus 353 objects and kept 217 versus 336 live,
using 6,517,935 versus 5,439,738 bytes (legacy then Stillwood).
Playback created 821 versus 809 objects including fixture activity.
Net engine heap during play was 120,236–125,820 versus 79,268–102,232
bytes. After draining, the change in live objects was +12 versus zero.
Peak sample magnitude remained below 0.725 on both paths.

The default changes audio selection only. These tests make no claim
about GPU work, presentation speed or listening quality. The renderer,
simulation and streaming policies are unchanged. Report and scratch
admission were over budget, so this pass used protected headless runs
with in-memory results only. The existing rendered travel and physical
listening follow-up is tracked in [audio status](AUDIO_STATUS.md).

## Playback and frame pacing

The next two series repeat the 12-second test with 720 physics intervals
retained in memory per run. Runs 5–8 cap the main loop at 60 Hz. Runs
9–12 use 120 Hz, with physics unchanged at 60 Hz. A dagger indicates
another Godot job observed by the runner. Use these runs for functional
coverage only. CPU milliseconds are from the Windows process time
counter. The cycle column includes all process threads. “Default” in
these tables identifies the Stillwood candidate tested without a flag.

| Run | Dispatch M cycles | Process M cycles during play | CPU ms during play | p95 / p99 / max / worst 60 ms | Over 20 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| Legacy 5 | 142.12 | 2419.23 | 703.125 | 16.789 / 19.525 / 25.067 / 16.841 | 6 |
| Legacy 6 | 151.29 | 2421.16 | 625 | 16.76 / 18.581 / 20.241 / 16.726 | 1 |
| Default 5 | 105.14 | 2171.10 | 437.5 | 17.098 / 18.615 / 26.045 / 16.822 | 3 |
| Legacy 7 | 134.87 | 2225.55 | 859.375 | 16.887 / 17.965 / 20.42 / 16.729 | 1 |
| Default 6 | 105.19 | 2117.71 | 468.75 | 17.371 / 21.074 / 34.252 / 16.952 | 12 |
| Legacy 8 | 154.59 | 2334.37 | 640.625 | 16.779 / 22.617 / 41.595 / 17.113 | 11 |
| Default 7 | 111.07 | 2135.86 | 453.125 | 17.172 / 25.187 / 45.705 / 17.169 | 13 |
| Legacy 9 † | 161.71 | 3498.82 | 500 | 16.774 / 18.812 / 34.595 / 16.965 | 6 |
| Legacy 10 | 161.32 | 3472.14 | 609.375 | 16.903 / 20.557 / 52.026 / 17.255 | 8 |
| Default 9 † | 107.00 | 3218.45 | 593.75 | 16.681 / 17.316 / 39.515 / 17.231 | 6 |
| Legacy 11 | 149.42 | 3409.33 | 500 | 16.687 / 19.279 / 50.654 / 17.371 | 5 |
| Default 10 | 119.44 | 2923.80 | 453.125 | 19.233 / 24.831 / 33.434 / 16.955 | 28 |
| Legacy 12 † | 155.94 | 3506.44 | 421.875 | 16.687 / 17.418 / 53.636 / 17.282 | 4 |
| Default 11 | 126.26 | 3198.55 | 796.875 | 17.07 / 18.643 / 26.524 / 16.834 | 4 |

The 60 Hz series still reduced process cycles in each adjacent comparison.
Its three Stillwood runs had 28 intervals over 20 ms across 2,160 ticks.
Four legacy runs had 19 across 2,880 ticks. At 120 Hz the longest interval
was in the legacy group, but Default 10 had more misses. The second cap
did not establish a consistent pacing improvement. All fourteen tests
completed the requested work with no lost capture frames, dropped sounds
or clipping. Frame pacing is distinct from the direct audio cost.

### Time through queued playback

For the final pass `--audio-ticks` adds a timestamp before each tick's
dispatch and a callback after its queued starts. This includes other
scene work before the callback. It excludes the wait until the next
tick and the independent mix thread. The process measurement above
includes the mix thread. Every run returned all 720 callbacks.

| Run | Total work ms | Work median / p95 / p99 / max µs | Longest tick interval ms | Late intervals | Largest work sample before late interval µs |
| --- | ---: | ---: | ---: | ---: | ---: |
| Legacy 13 | 118.159 | 134 / 318 / 678 / 1369 | 41.026 | 7 | 185 |
| Legacy 14 | 133.276 | 152 / 392 / 597 / 1574 | 30.001 | 2 | 158 |
| Default 13 † | 99.623 | 119 / 268 / 358 / 1200 | 31.391 | 1 | 213 |
| Legacy 15 † | 114.554 | 137 / 333 / 476 / 858 | 30.212 | 5 | 205 |
| Default 14 | 99.924 | 120 / 267 / 402 / 1063 | 23.283 | 2 | 491 |
| Legacy 16 † | 197.803 | 156 / 532 / 2613 / 12329 | 44.697 | 36 | 4830 |
| Default 15 † | 100.474 | 114 / 280 / 455 / 1642 | 58.977 | 4 | 240 |

Stillwood took 99.6 to 100.5 ms in total over 720 ticks, including
the scene queue. Across the two uncontended legacy controls the
corresponding totals were 118.2 and 133.3 ms. The longest work sample
before a Stillwood interval over 20 ms was 491 µs. No request was
lost. This resolves the on-tick audio cost question. It does not
attribute the variable headless waits to any particular subsystem.
The decision concerns playback and makes no claim of faster rendering.

## Default and legacy selection on the M05 island

The table below uses the same pinned fixture, ordered requests and
interval statistics as the earlier island comparison. Legacy A and B
used the previous default. Opt-in A used the explicit Stillwood flag.
Legacy C onward used `--legacy-audio` and the Default runs used no
audio flag. Each successful run had the same collision and actor hashes,
six live residents, 200 burst admissions, all 32 timed actions, no
refusals and no mixer capture overruns. No separate pistol or impact
player was created in the default sessions. One additional legacy
attempt with a competing process started 11 mm lower. The route guard
rejected it before measurement.

| Run | Burst ms / M cycles | Synchronous ms / M cycles | p95 / p99 / max / worst 60 ms | Over 20 ms | Peak WS MiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| Legacy A | 181.555 / 411.19 | 30.445 / 70.80 | 16.709 / 18.29 / 24.818 / 16.699 | 1 | 2011.98 |
| Legacy B | 178.774 / 400.48 | 27.768 / 73.14 | 16.795 / 18.065 / 18.8 / 16.692 | 0 | 2035.37 |
| Opt-in A | 76.354 / 177.64 | 18.84 / 52.68 | 17.135 / 18.115 / 18.593 / 16.696 | 0 | 2011.12 |
| Legacy C | 181.919 / 447.51 | 24.97 / 66.17 | 16.685 / 17.859 / 17.987 / 16.688 | 0 | 2015.67 |
| Default A | 85.497 / 189.84 | 24.999 / 59.75 | 16.678 / 17.807 / 46.301 / 17.16 | 2 | 2002.97 |
| Default B | 125.577 / 309.13 | 32.9 / 69.94 | 16.694 / 21.726 / 47.863 / 17.186 | 6 | 2029.48 |
| Legacy E | 192.662 / 414.11 | 28.71 / 77.60 | 16.951 / 18.92 / 21.158 / 16.741 | 1 | 2012.27 |
| Default C | 88.789 / 190.15 | 23.383 / 61.53 | 16.73 / 17.993 / 25.926 / 16.82 | 2 | 2016.82 |
| Legacy settled | 352.877 / 817.57 | 32.842 / 82.47 | 16.699 / 17.644 / 19.808 / 16.718 | 0 | 2029.66 |
| Default settled | 65.31 / 151.91 | 25.361 / 54.76 | 17.166 / 18.289 / 33.34 / 17.167 | 2 | 2015.70 |

The first default run's longest interval followed tick 212 and the
second's followed tick 98. Neither tick had a scheduled contact or
loop update. The test now records the synchronous cost on the tick
preceding each interval above 20 ms. In the follow-up, that cost was
49 µs for Legacy E and 239 and 27 µs for Default C. The two longer
intervals did not recur. Their cause remains unassigned. The slowest
individual synchronous call group across the 360 ticks took 1.368 ms
and 1.712 ms respectively. The simulation includes variable background
work. Default B's world heap grew by 44.7 MB during the timed route,
compared with 0.8 MB for Default C.

The last pair adds `--settled-audio` to both runs, waiting 1,170 ticks
instead of 270. Heap growth during the replay fell to 615 KB and 600 KB.
The two late Stillwood intervals contained 38 and 29 µs of direct
dispatch. This measures only the synchronous work inside those intervals.
The two runs started with different total world heaps and cannot isolate
the cause of whole-world stalls.

The pre-switch regression failed on the selection without a flag and
on a 768 m blast. The world now supplies its current barrel simulation
distance when a blast starts. The test confirms the cue starts with
the 3,072 m setting and is culled at 384 m. The standalone bank retains
its authored reach. The selected engine and voice pool are also checked
on direct, guest and muted paths. The guest tests replay received
actions in memory. They do not launch a live network session.

## Populated island comparison

“Production” labels the former mixer in these historical tables. The two
versions shared surface observations and cadence. Only the former mixer
loaded the audition map and event logger and prepared separate weapon pools.
Local steps and loops reserve a channel until the scene queue starts
playback. Reset, priority replacement and mute invalidate queued handles.
No delayed start is used for the axe.

The [island test](../tests/stillwood_island.gd) uses the pinned M05 island,
seed 1703, population revision 7, with temporary read-only restore,
no derived cache, no input
and no save. Godot 4.7.2.stable.steam.ed1daf0bf ran headless on a private
Windows desktop. The mix comes from the engine's Dummy driver. The fixture
contained 4,265 files, with identity `e4b6ca9ccd21`. All files matched
the pinned identity before and after the tests. World observations used
the actual terrain, building collision, tree grid and water queries.
The scene reported 136 structure model collections and six active zombies
without extra spawns. The control bypasses the audition selection file
and event logger to avoid external overrides and writes.

Seed 44017 fixes the requests and the main mixer. The 48 collision points
hash to 3085495804 and the six actor positions to 4098102462. One attempt
started 11 mm lower and failed the hash check before timing. World physics
is held while the test positions the player and camera. Background work can
continue. The camera moves through 45 of the 48 sampled points. After
270 settling ticks, two workloads run.

* 7,200 observations in 20 blocks include 60 surface contacts, 120 fire
  starts with update and stop, and 20 forest beds. All 200 admissions must
  be distinguished from playback. Resets can cancel queued sounds in this
  burst. It measures the cost of requests and cancellation.
* A six-second pass at 60 physics ticks per second includes one forest bed,
  15 ground contacts, four actor calls projected to nine metres in actual
  resident directions, four tree contacts, four sidearm shots and four
  stone impacts. Calls are interrupted after 50 ticks on both paths. An
  earlier overlapping schedule exceeded the production voice limit.
  Production uses 24 world admissions plus eight combat events. Stillwood
  handles all 32 through its mixer. The test samples every eighth stereo
  frame from the master bus, then restores simulation for 90 ticks.
  Individual voices can still mask one another in this mix.

| Run | Burst ms / CPU ms / M cycles | Burst µs per tick | Live dispatch ms / M cycles | World main CPU ms | Process CPU s | Peak WS MiB | p95 / p99 / max / worst 60 ms | >20 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Production A | 183.081 / 187.5 / 446.5 | 25.43 | 27.287 / 75.4 | 1390.625 | 77.34 | 2010.8 | 16.734 / 17.643 / 23.959 / 16.873 | 2 |
| Production B | 294.782 / 250 / 614.6 | 40.94 | 30.237 / 77.0 | 1906.25 | 76.22 | 2031.2 | 16.686 / 17.63 / 18.479 / 16.685 | 0 |
| Stillwood A | 122.659 / 125 / 305.4 | 17.04 | 23.558 / 65.4 | 1609.375 | 78.77 | 2034.8 | 16.678 / 16.715 / 16.787 / 16.668 | 0 |
| Production C | 267.577 / 265.625 / 666.7 | 37.16 | 30.176 / 81.5 | 2125 | 81.33 | 2022.7 | 16.682 / 16.987 / 18.801 / 16.702 | 0 |
| Stillwood B † | 142.22 / 140.625 / 354.1 | 19.75 | 25.094 / 70.0 | 2812.5 | 84.31 | 2029.3 | 16.684 / 16.693 / 16.75 / 16.667 | 0 |
| Stillwood D † | 119.768 / 109.375 / 276.4 | 16.63 | 27.6 / 71.8 | 1625 | 77.48 | 2022.9 | 16.69 / 16.94 / 18.469 / 16.696 | 0 |
| Production D | 200.569 / 203.125 / 493.9 | 27.86 | 25.13 / 68.2 | 1578.125 | 76.77 | 2028.4 | 16.688 / 17.107 / 19.744 / 16.717 | 0 |
| Stillwood E † | 89.579 / 93.75 / 208.3 | 12.44 | 25.135 / 69.7 | 1578.125 | 74.64 | 2005.2 | 16.68 / 16.717 / 22.475 / 16.667 | 1 |
| Production F † | 235.738 / 218.75 / 581.9 | 32.74 | 39.846 / 80.0 | 2234.375 | 76.83 | 2027.8 | 16.679 / 16.698 / 16.785 / 16.668 | 0 |
| Stillwood F † | 116.122 / 109.375 / 289.2 | 16.13 | 21.955 / 61.5 | 2218.75 | 78.84 | 2035.5 | 16.678 / 16.742 / 17.273 / 16.676 | 0 |
| Production H | 268.219 / 265.625 / 663.7 | 37.25 | 28.306 / 77.1 | 2375 | 74.80 | 2028.5 | 16.68 / 16.877 / 22.656 / 16.766 | 1 |
| Stillwood H | 160.043 / 156.25 / 398.3 | 22.23 | 21.61 / 60.4 | 1984.375 | 74.44 | 2029.7 | 16.678 / 16.701 / 17.377 / 16.678 | 0 |

† Another Godot process was observed. Treat these runs as functional
coverage only. Burst CPU and millions of cycles use the Windows main thread counters.
Process CPU and peak working set include startup and teardown. Burst ticks
include transforms, timers, queries and their callbacks. Live dispatch
brackets synchronous calls only. Mixing, deferred starts, world streaming
and other simulation work occur outside that bracket. Every successful
pass included all 360 physics intervals, 262,144–266,240 captured stereo frames,
zero buffer loss, no sampled clipping, zero refusals and six residents
after resuming. These are physics intervals under a 60 Hz cap. No GPU or
presentation intervals were measured.

Pairs F and H check the final callback batching change and the stricter
admission assertions. Earlier pairs used one callback per pending start.
The first pair of controls differed by 111.701 ms on the burst and
2.950 ms on live dispatch. All six optimized bursts cost less than the
fastest production burst. Stillwood A and H had no other observed Godot job. The final H
comparison reduced direct dispatch from 77.11 to 60.39 million cycles
(22%) and from 28.306 to 21.610 ms over 360 ticks. Process peak working
set increased by 1.23 MiB, inside the earlier control variation. The whole-world live pass changed the engine heap by 0.78 to
55.70 MB during background work. The burst itself left five additional
objects on the control and zero on Stillwood. Heap deltas can include
streaming. No change to world streaming or quality was made.

Before optimization, two identical unpaced 7,200-observation runs took
232.494 and 274.506 ms with Stillwood, versus 199.843 and 177.502 ms for
production. The trial retained 102 extra objects and about 874 KB each
time. Both combat systems loaded. An intermediate change removed the
extra combat setup and reduced the burst to 212.794 ms, 62 objects and
760 KB. These early runs omitted the settling period. The current version
also avoids redundant stationary motion checks, reuses parsed cue rows
and cancels pending playbacks before a same-tick reset.

## Weapon setup and sustained playback

The [isolated session](../tests/stillwood_session_cost.gd) charges both
world and weapon preparation. In the actual world, production prepares
the weapons earlier. Timing the world adapter alone misses that cost.
Both scripts are loaded in advance. The fixture has a 3D listener,
a fixed outdoor observation and the real combat audio callbacks. The
first harness attempt also stepped the combat simulator on a partial
test host and produced script errors. Those numbers were discarded.
The comparison disables that simulation and polls the audio adapters
at 60 Hz. Four seconds include 30 admissions, 24 updates to an active
fire, a persistent forest bed, footsteps, interrupted actor calls, chops,
gunshots and stone hits. It checks every captured sample for clipping.
Runs 1–4 precede the callback batching change and share another Godot
process. Runs 5–8 include the change, with no other Godot job observed.

| Build | Setup ms | Setup M cycles | Synchronous M cycles | CPU ms | Peak WS MiB |
| --- | ---: | ---: | ---: | ---: | ---: |
| Production 1 | 138.408 | 323.26 | 44.47 | 1328.1 | 156.1 |
| Production 2 | 139.786 | 337.75 | 44.78 | 1203.1 | 155.8 |
| Stillwood 1 | 11.081 | 27.08 | 30.32 | 1078.1 | 154.1 |
| Production 3 | 103.688 | 254.11 | 44.29 | 1187.5 | 156.2 |
| Stillwood 2 | 13.738 | 34.05 | 33.91 | 1000 | 154.2 |
| Production 4 | 119.545 | 294.41 | 44.46 | 1281.2 | 155.9 |
| Stillwood 3 | 11.207 | 27.90 | 31.66 | 1078.1 | 154.5 |
| Production 5 | 129.142 | 306.20 | 44.93 | 1234.4 | 145.0 |
| Production 6 | 127.783 | 313.96 | 42.48 | 1125 | 145.8 |
| Stillwood 5 | 10.801 | 26.92 | 32.59 | 1046.9 | 143.6 |
| Production 7 | 123.199 | 279.32 | 43.68 | 1093.8 | 145.6 |
| Stillwood 6 | 10.526 | 26.24 | 31.73 | 1156.2 | 144.2 |
| Production 8 | 118.163 | 278.39 | 42.66 | 1015.6 | 145.3 |
| Stillwood 7 | 12.184 | 27.58 | 35.07 | 953.1 | 144.1 |

Production added 217 live objects and 6,519,087 bytes in preparation.
Stillwood added 336 and 5,439,738 bytes after batching (5,439,682 before).
After reset and a 400 ms drain the final deltas from prepared state were
+12 objects and 61,548 bytes versus zero objects and 43,868 bytes.
The final Stillwood mix peaked at 0.722 or lower. Neither build dropped
a request or lost capture frames. The audio differs by design.

Median direct dispatch fell from 43.17 to 32.59 million cycles per
four-second sequence, about 25%. That includes the 240 observation
ticks. Median preparation took 125.49 versus 10.80 ms. Process CPU
includes startup, queued starts, mixing and exit. It was higher for
Stillwood in one alternating pair, despite lower direct dispatch cost.
The engine peak was 89,941,348 versus 89,941,484 bytes. Counts of live
objects and net bytes cannot establish total transient allocations.

## Cancellation and warm-up

The last adjustment batches queued footsteps and loop starts into one
scene callback per tick. The 7,000-request [mixer test](../tests/stillwood_cost.gd)
issues all requests and stops in one tick. It can cancel 1,000 pending
fire starts. This saves 999 callbacks but only 120 net bytes over the
previous version. It cannot establish the cost of sustained mixing.
With other engine work present, production took 848–877 ms and Stillwood
56–62 ms. Net engine heap was 22,600 versus 70,924 bytes. Passing
`--warm` in the user arguments runs one extra group and drains the queue
before measuring. The corresponding deltas then fell to 1,828 and 3,588
bytes. Most of the first-use difference occurred before steady playback.
The stationary fixture completed 24,000 ticks with 1,100 admissions,
1,500 water checks and zero drops in 73.824, 96.048 and 80.554 ms.
It retained 2,659,244 bytes against the previous 10,514,444 bytes.

## Reproduce Stillwood playback

Run in TerraForest on Windows with the pinned fixture available. The
command emits the intervals and resource counters to the console.
Stop the series if the fixture identity changes.
For the sustained session comparison without an island, set
`test = "stillwood_session_cost"` instead.
Add `--audio-ticks` after `--sustained` for the queue measurements.
Keep the engine cap at 60 except for the 120 Hz comparison.
The reserved NUL log path produces an expected file warning. Use the
exit code, script errors and completion marker together.

```powershell
@'
import ctypes as C, sys, subprocess, threading
from pathlib import Path
sys.path.insert(0, "tools")
from check_shared_building import fixture_selection
from check_building_addon import protected
from check_game_session import FIXTURE
from runtime_slot import RuntimeSlot
from run import parse_args
import godot_process
engine = str(Path(parse_args([])[0].godot).resolve())
test = "stillwood_island"
def verify_fixture():
    if test != "stillwood_island":
        return
    with fixture_selection(FIXTURE) as (fixture, expected):
        prefix = "worlds/" + fixture["slot"] + "."
        assert {k:v for k,v in protected(full=True).items()
                if k.startswith(prefix)} == expected
verify_fixture()
try:
    for run in range(2):
        args = [engine, "--headless", "--log-file", "NUL", "--path", ".",
                "--max-fps", "60", "--quit-after", "11400", "--script",
                "res://tests/" + test + ".gd", "--"]
        if test == "stillwood_session_cost":
            args.append("--sustained")
        # For the settled island pair add args.append("--settled-audio") here.
        with RuntimeSlot(Path.cwd(), exclusive=True, timeout=60, continuous=True) as slot:
            with slot.launch(godot_process.start, args, stdin=subprocess.DEVNULL,
                             stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as p:
                assert p.private_desktop
                lines = []
                kernel = C.WinDLL("kernel32")
                handle = C.c_void_p(p.handle)
                def collect():
                    marks = []
                    for line in p.stdout:
                        if line.startswith((b"BEGIN_PLAY ", b"END_PLAY ")):
                            times = [C.c_longlong() for _ in range(4)]
                            cycles = C.c_ulonglong()
                            mem = (C.c_size_t * 12)()
                            assert kernel.GetProcessTimes(handle, *map(C.byref, times))
                            assert kernel.QueryProcessCycleTime(handle, C.byref(cycles))
                            assert C.WinDLL("psapi").GetProcessMemoryInfo(
                                handle, C.byref(mem), C.sizeof(mem))
                            ticks = times[2].value + times[3].value
                            if marks:
                                print("play cycles", cycles.value-marks[0],
                                      "CPU ms", (ticks-marks[1])/10000, "peak WS", mem[1])
                            marks = [cycles.value, ticks]
                        lines.append(line)
                reader = threading.Thread(target=collect)
                reader.start()
                try:
                    if kernel.WaitForSingleObject(handle, 245000) != 0:
                        raise TimeoutError("island")
                    times = [C.c_longlong() for _ in range(4)]
                    memory = (C.c_size_t * 12)()
                    assert kernel.GetProcessTimes(handle, *map(C.byref, times))
                    assert C.WinDLL("psapi").GetProcessMemoryInfo(
                        handle, C.byref(memory), C.sizeof(memory))
                    print("CPU ms", (times[2].value+times[3].value)/10000,
                          "peak WS", memory[1])
                    code = p.wait()
                finally:
                    if p.poll() is None:
                        p.kill()
                        p.wait()
                    reader.join()
            print(slot.stats)
            out = b"".join(lines).decode("utf-8", "replace")
            print(*(s for s in out.splitlines() if s.startswith(
                ("ISLAND ", "INTERVALS ", "WORK_US ", "SESSION ", "SETUP ", "END_PLAY "))), sep="\n")
            assert code == 0 and "SCRIPT ERROR" not in out
            assert ("ISLAND complete failures=0" if test=="stillwood_island"
                    else "SESSION actions=86 updates=72 drops=0") in out
finally:
    verify_fixture()
'@ | py -3 -B -
```
