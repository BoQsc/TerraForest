# World loading, concurrency and derived content

## Repeat joins with a populated Windows cache

### Reported 138-second timeout

The local Windows client requested entry at process time 16.556 s.
At 34.775 s it had received 1,652,815 bytes and reused 5,257,275 bytes
across 2,034 products. Local verification took 10.295 s. The session
entered world preparation at 34.782 s. It logged “World loaded” at
39.508 s but never reached shared play. The client timed out at
154.786 s, **138.230 s after Join**. The host also recorded an admission
deadline failure. The preceding attempt had succeeded in 62.597 s.
These figures come from rotating local logs. Neither attempt recorded
the exact readiness check still pending at timeout.

In `eff92597`, the receiver verifies small cached files in batches of
at most 64, using up to four concurrent reads and 4 MiB of payload
scratch. File reads and hashing run outside the readiness lock. Each
successful product still needs the expected length and SHA-256 digest.
Only the transfer worker publishes results. Failed reads, partial files
and large records keep their original validation and repair path.

Previously a single scan could consume the whole cache before sending
the first request for a missing nearby product. The receiver now sends
queued frames between batches and resumes even when no network packet
arrives. The scene and connection deadlines are unchanged.
`session.join_preparing` records the loading stage, work summary, frame
rate and transfer counters at most once per second on stage changes
and about every ten seconds during a long wait.

The [focused checks](../reports/coop_gameplay/s06_join_timeout/20261212T214123Z/run.json)
passed 916 assertions. The mixed-cache case sent the first repair with
more than 400 required products still outstanding. Exactly one damaged
230-byte product came over the wire. The other 513 were verified locally.
The [first rendered attempt](../reports/coop_gameplay/s06_warm_rejoin/20261212T214507Z/interrupted.json)
reported 31.685 s on empty cache before the test launcher was interrupted
between epochs. Its logs and original receipt are preserved. It cannot
establish restart performance.

The [completed restart pair](../reports/coop_gameplay/s06_warm_rejoin/20261212T215457Z/run.json)
ran on one PC with the protected island fixture. Timings are seconds from
the join request. Received bytes are the delivery sample at admission,
including any background data that had arrived by then.

| Cache | Required data ready | Shared play | Received bytes |
| --- | ---: | ---: | ---: |
| Empty | 16.661 | 33.079 | 13,915,266 |
| Restart | 10.306 | 22.728 | 1,630,085 |

The restart verified 2,030 reused products in 2.460 s. The first client
entered with distant products still streaming. Both host processes
kept sampling local input with action and inventory access while the
client downloaded and prepared the world. The client also received
one contact effect on its mining action. All 378 checks passed, and
the 4,596 protected entries, source inputs and render catalog matched
after exit. The host checks were committed in `aaa56cfa`.

The exact cause of the reported timeout remains unconfirmed. Compare
repeated joins from the affected save, including a guest joining while
the host edits a building. If preparation stalls, use the new stage
and transfer samples to isolate the remaining work. The empty-cache
join exceeded 30 seconds. A consistent 30-second target and two-device
review are still open.

### Gameplay follow-up on December 12

The [gameplay restart run](../reports/coop_gameplay/s06_warm_rejoin/20261212T205747Z/run.json)
on `c6eca7e5` passed 190 client checks and 107 on restart, including
private merchant delivery. The host saved and shut down, with all 4,596
protected entries unchanged. The client took 34.716 s to reach shared
play on first join and 85.597 s on restart. The restart received only
1,630,085 bytes. The local cache was ready at 20.096 s, followed by
20.965 s attributed to nearby visuals, 14.981 s to object collision and
9.836 s to boulders. This result rules out a consistent 30 s bound.

An unavailable archive request moved the arrival page behind ordinary
world pages. `69d8d51d` preserves nearby page priority across retries.
Both queues share the two read slots and existing work and memory limits.
The first fixture mistakenly stopped the worker, causing a terminal
error and a timeout in `20261212T210741119107Z`. Its retention writer
was busy during final cleanup. The corrected test occupies all eight
archive requests and then releases them. It failed the nearby page check
alone on the old libraries (`20261212T211058928309Z`) and passed all 95
checks on the rebuilt libraries (`20261212T211258278296Z`). This isolates
one scheduling problem. Disk contention and other entry stages can still
affect the end-to-end time.

On the [rebuilt run](../reports/coop_gameplay/s06_warm_rejoin/20261212T211846Z/run.json)
at `c6d29dc8`, the client recorded the following times in seconds. All
times use `session.join_ready`. Cache readiness is a milestone measured
from the request. Scene work can overlap it.

| Join | Cache ready | Shared play | Received bytes |
| --- | ---: | ---: | ---: |
| Empty cache | 15.365 | 33.021 | 9,946,603 |
| Cached restart | 20.151 | 46.212 | 1,831,096 |

The cached run had no separate nearby visuals or model collision wait
recorded in `COOP_ENTRY_WORK`. Preparing boulders still took 10.504 s.
The host passed 38 checks on first launch and 39 on restart. The client
passed 192 and 107 respectively. All protected entries and source inputs
matched after exit. These two pairs differ in bytes received and machine
load. The queue test establishes retry order, while these single-machine
measurements do not isolate its end-to-end effect. To qualify the 30 s
goal, compare repeated matched joins and measure cache verification and
the boulder and exclusion page wait separately on both machines.

### Earlier cache investigation

Two local client logs from 2026-12-12 recorded the following intervals in
seconds. The clock runs from `session.join_requested` to the first
`session.state` with mode `joined`, excluding host launch. The middle
interval runs from `world_downloading` to the “Preparing the host's world”
message. It includes local work and can include waiting for assets.

| Before the change | Setup | Download screen | Scene through admission | Total |
| --- | ---: | ---: | ---: | ---: |
| Earlier join | 3.062 | 47.880 | 13.281 | 64.223 |
| Latest join | 3.211 | 49.348 | 11.508 | 64.067 |

The Windows local client already held 8,854 content files totaling
40,238,839 bytes. A separate read-only SHA-256 pass matched all names.
It took 43.583 s on first access. A warm Win32 read and hash pass took
0.393 s and a warm directory walk with sizes took 0.016 s. These probes
used different access methods. They show sensitivity to file access.
They cannot isolate the time spent in the old game code or on the network.
The original local logs rotate. Only aggregate timings are recorded here.

The old cache inventory opened every product for its length, even products
outside the initial view. The transfer worker now gets sizes and attributes
in a single Windows directory enumeration under the cache lease. Both
finished and partial files count against the budget. The worker still
checks the manifest, verifies requested contents by hash and rejects
unexpected paths. Existing caches require no conversion or reset.

The dialog distinguishes the index, local file checks and data delivery.
`session.join_cache` reports incoming transfer bytes including the index
and framing, bytes verified and reused, file counts and time in inventory
and cached file verification. `session.join_ready` records total time and
intermediate milestones. Scene and template preparation overlap transfer.
Their timestamps are relative to the request and must not be added together.
The handoff counters exclude later background streaming.

The [four focused controls](../reports/coop_gameplay/s06_warm_join/20261212T194842Z/run.json)
passed 903 assertions. The repeat case reused 122,990 bytes in 514 files
with zero product payload. Inventory took 1.147 ms and verification
15.532 ms. The controls include resume, damaged content, exact budget
accounting, unexpected files and progress captions.

The first [rendered attempt](../reports/coop_gameplay/s06_warm_rejoin/20261212T195316Z/run.json)
on the updated inventory failed after transfer. A joining client began
creating local zombies. After checking five of nine candidate positions it
timed out waiting for collision at a spawn point. The listen host already
owns the AI and sends creature snapshots. The corrected public client binds
the snapshot stream and leaves its own population scanner disabled from
scene setup. This applies only to scenes configured with the public cache.
Hosts and solo scenes retain their ordinary population and collision gates.
The rendered check now asserts the host finishes admission and the client
never starts a separate population. The original timeout remains in force
for worlds that own residents.

The [script check](../reports/project_script_compilation/62b90a2e3ec8a8314a25c62fad02b28ddb5794d41bd511a25ea6b69be437609f/run.json)
compiled 1,931 scripts. API generation and its freshness check passed.
Both integration attempts used the [extended file inventory](../reports/coop_gameplay/s00_protection_reconciliation/20261212T194817Z/run.json).
It retained all 4,579 original digests plus 17 additional files and checked
the pinned fixture. The first storage preflight refused a 160 MiB scratch
reservation. Verified archival of completed controls allowed the retry
under the same limits.

### Timing the full local join

In the [first completed pair](../reports/coop_gameplay/s06_warm_rejoin/20261212T195820Z/run.json)
the fresh client reached play in 28.678 s and the repeat took 39.753 s.
This used the existing M05 island and fresh host and client processes for
each join. The restart reused the first client's files after the host saved.
All 372 assertions passed. The repeat still missed the 30 s goal.

At repeat handoff the inventory covered 8,835 files in 19.022 ms.
Verification reused 2,030 files totaling 5,272,855 bytes in 2.238 s.
The client received 1,630,085 bytes including 1,287,932 bytes of index.
The remaining delay was visible after handoff at 10.152 s. The loading
screen spent 14.367 s on boulders. At one sample 63 of 66 local areas
were ready, with three boulder areas retrying placement and two building
exclusion pages still pending. Those pages keep rocks clear of structures.

The structure reader previously checked availability and returned when a
product was missing. That left the file in ordinary background order.
The new digest request marks advertised missing products as needed by the
scene, like terrain and water reads. Mandatory downloads retain precedence.
The reader still waits for verified content before allocating a job.
Pure availability checks keep their old behavior.

A [first run](../reports/coop_gameplay/s06_priority_join/20261212T200827Z/run.json)
and [retry](../reports/coop_gameplay/s06_priority_join/20261212T200930Z/run.json)
stopped when unrelated migration and character file changes altered the
checkout between checks. The [six repeated suites](../reports/coop_gameplay/s06_priority_join/20261212T201025Z/run.json)
passed 836 assertions with a stable checkout. They include a real native
region reader asking for a missing advertised digest, unknown digest
refusal, verification and restoration of background ordering.
[All 1,931 scripts](../reports/project_script_compilation/24eb8b0f2e9ae3a7794ab27d977d99c3a3083af2b143989bffe52cb77d4af31f/run.json)
compiled and API extraction and its freshness check passed with the
rebuilt debug and release libraries.

The [final local pair](../reports/coop_gameplay/s06_warm_rejoin/20261212T201201Z/run.json)
used the same fixture after the scheduling change. Durations are seconds
from starting the browser join to the joined notification. The first
column of timings ends at the download screen. The second ends at verified
cache handoff. The third ends at play. Byte counts are at handoff.

| Client | Setup | Transfer and verification | Scene through admission | Total | Bytes received | Bytes reused |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Empty cache | 5.601 | 8.512 | 14.430 | 28.543 | 6,994,278 | 0 |
| Restart with cache | 4.260 | 9.663 | 14.469 | 28.392 | 1,630,085 | 5,272,855 |

The repeat still verified 2,030 cached products in 5.768 s and enumerated
8,835 files in 21.950 ms. No separate boulder wait appeared in the phase
samples. The forest wait was 0.736 s. The receipt's later gameplay samples
read 28.588 s and 28.426 s and include background traffic since handoff.
Host and client both exited cleanly twice with 372 assertions passed in
total. All 4,596 protected files, source, working files and render catalog
matched.

The timing varies with disk activity, startup work and the world. One
pair below 30 s on a running host does not establish a general bound.
[Repeat on the affected world](../issues/join-dialog-lifecycle/README.md#repeat-joins-with-thousands-of-cached-products)
after an idle interval and compare the two client events. Keep visual
review and two-computer timing separate.

## Cold regional entry after the grouped transfer checkpoint

The baseline is `fe42a8db`. It includes the regional transfer, local asset
warm-up, cancellation and live model visibility changes described below.
The earlier timings were taken with those changes in the working tree.
The cold join clock starts at the browser request against a running host
and stops at the first joined state. Cold means an empty client cache.
This excludes host boot and does not guarantee frame pacing or completion
of background transfers. The full gameplay checks run after this clock.

### Measured cold joins on the same PC

All times are seconds. The scene column includes final admission. The
walk is a short gameplay sample with two rendered processes on one PC.
The inventory and covered-upload trials each include a repeat with unchanged code.

| Change under test | Setup | Transfer | Scene | Total | Walk FPS |
|---|---:|---:|---:|---:|---:|
| [Overlapping distant building reads](../reports/coop_gameplay/s05_hud_scene/20261212T022135Z/run.json) | 6.205 | 7.728 | 19.195 | 33.128 | 36.67 |
| [Early terrain preparation](../reports/coop_gameplay/s05_hud_scene/20261212T023140Z/run.json) | 6.491 | 7.991 | 19.317 | 33.799 | 35.30 |
| [Two workers and early catalog trial](../reports/coop_gameplay/s05_hud_scene/20261212T024325Z/run.json) | 7.314 | 9.700 | 19.101 | 36.115 | 32.01 |
| [Independent resident startup](../reports/coop_gameplay/s05_hud_scene/20261212T025334Z/run.json) | 6.438 | 7.903 | 18.753 | 33.094 | 41.09 |
| [Defer hidden parents at entry](../reports/coop_gameplay/s05_hud_scene/20261212T030517Z/run.json) | 6.535 | 7.812 | 17.873 | 32.220 | 27.48 |
| [Native planner through play](../reports/coop_gameplay/s05_hud_scene/20261212T031615Z/run.json) | 6.256 | 7.428 | 17.102 | 30.786 | 37.01 |
| [Cache inventory](../reports/coop_gameplay/s05_hud_scene/20261212T032814Z/run.json) | 6.415 | 7.557 | 17.582 | 31.554 | 44.89 |
| [Same build repeated](../reports/coop_gameplay/s05_hud_scene/20261212T033631Z/run.json) | 6.329 | 7.231 | 17.522 | 31.082 | 41.13 |
| [Shared decoded regions](../reports/coop_gameplay/s05_hud_scene/20261212T041126Z/run.json) | 7.110 | 7.624 | 18.564 | 33.298 | 28.74 |
| [Idle writes and preview overlap](../reports/coop_gameplay/s05_hud_scene/20261212T042855Z/run.json) | 7.046 | 8.217 | 17.193 | 32.456 | 26.94 |
| [Departure collision first](../reports/coop_gameplay/s05_hud_scene/20261212T043921Z/run.json) | 6.465 | 8.056 | 16.871 | 31.392 | 33.69 |
| [Covered building uploads](../reports/coop_gameplay/s05_hud_scene/20261212T045235Z/run.json) | 6.259 | 7.490 | 14.543 | 28.292 | 39.54 |
| [Same covered build repeated](../reports/coop_gameplay/s05_hud_scene/20261212T045728Z/run.json) | 6.368 | 7.875 | 15.096 | 29.339 | 35.63 |

All successful cold sessions entered with 144 local water regions installed.
No run used a user save as a writable test world. A successful join and
a short walk cannot qualify a severe link or two separate devices.

The [before run](../reports/coop_gameplay/s06_arrival_before/20261212T021145Z/run.json)
passed 35 building, 93 model and 23 startup checks. The [new controls](../reports/coop_gameplay/s06_arrival_red/20261212T021306Z/run.json)
failed two pipeline expectations on the old library. The [paired build](../reports/coop_gameplay/s06_view_build/20261212T021356Z/run.json)
and [renderer repeat](../reports/coop_gameplay/s06_arrival_native/20261212T021523Z/run.json)
passed with 38 building and 93 model checks. All 20 resident and 20 archive
mesh array hashes matched the corresponding baseline, including 8,545 and
9,447 triangles respectively. The sorted combined SHA-256 was
`9dee9b4a35d247800911d5b25037c1d3893555bc0694b907009c5e3dfec93ac3`.

The initial version queued three immutable region snapshots for one worker.
The owner consumed results in order, rejected stale epochs and revisions,
and drained region markers without spending mesh slots. The four meshes
per step, 1 ms soft slice, eight-result queue, 32 MiB queue allowance and
128 MiB visual limit were unchanged in this trial. Vertex channels use contiguous writes.
Disable, replacement, near/far transitions and archive-only rendering are
covered by the isolated fixture. It does not certify the full island image.

The [first script check](../reports/coop_gameplay/s06_presentation_closure/20261212T021659Z/run.json)
rejected an invalid GDScript type check. The [corrected check](../reports/coop_gameplay/s06_presentation_closure/20261212T021806Z/run.json)
passed all 1,918 scripts and 16 native signatures. The verified scene
borrows already prepared template inputs until setup ends. The shipped
opaque loading screen may suspend covered 3D draws during regional setup.
UI, terrain, collision, uploads and all admission checks continue. The
scene restores the viewport before reveal or teardown.

### First integrated comparison

The [normal empty client](../reports/coop_gameplay/s05_hud_scene/20261212T022135Z/run.json)
passed 37 host and 183 client checks. Both exited cleanly and the source,
input, bake and protected data matched. Setup took 6.205 s, transfer
7.728 s and the remaining work 19.195 s, for **33.128 s**. The client
observed 495 covered frames with 3D disabled and 73 loading frames with
3D enabled before admission. It published all 171 building regions, with 1,027 meshes,
110 overlapped archive reads and no read failures. Up to three snapshots
were active. The peak per step was four uploads. The distant-building
wait was 3.901 s. Scene setup took 6.253 s, terrain and collision 4.682 s,
and landscape coverage 2.646 s. The largest join interval was 1,190 ms.
The short walk averaged 36.67 FPS with 2 corrections and 51 replay steps.
This single observation combines scheduling and display changes.

### Preparing terrain during scene initialization

After verifying the public checkpoint, the terrain worker can use the time
before the scene polls its startup message to prepare the native planner's
first choices. It stops at new work, cancellation, the first consumer,
32 meshes or 16 MiB of retained payload. The ordinary reconstruction path
checks the required public halo. No public terrain uses the unmodified base
shortcut. Only real demand can consume an identical checkpoint and build
epoch during startup. The ordinary collision and publication rules apply.

The [terrain baseline](../reports/coop_gameplay/s06_arrival_terrain_before/20261212T022458Z/run.json)
passed 70 pipeline and 657 planner checks. A [missing preparation check](../reports/coop_gameplay/s06_arrival_terrain_red/20261212T022615Z/run.json)
failed before implementation. The [first comparison](../reports/coop_gameplay/s06_arrival_terrain_after/20261212T022648Z/run.json)
incorrectly compared separate native collision recipe instances for equality.
The [corrected test](../reports/coop_gameplay/s06_arrival_terrain_exact/20261212T022727Z/run.json)
compared the bytes of all mesh channels and ordered collision faces,
required exact native shape reuse and checked canonical terrain, one-time
consumption, late demand and stale epochs. All 79 pipeline checks, 657
planner checks and 3 CPU fallback checks passed. [Compilation and API](../reports/coop_gameplay/s06_presentation_closure/20261212T022814Z/run.json)
also passed.

The [next empty client](../reports/coop_gameplay/s05_hud_scene/20261212T023140Z/run.json)
passed 37 host and 183 client checks. Both processes exited cleanly and the
source, bake, inputs and 11,732 protected entries matched. Setup took
6.491 s, transfer 7.991 s and scene through admission 19.317 s, for **33.799 s**.
Scene setup took 6.146 s. The 18 prepared terrain hits coincided with
3.393 s for terrain and collision, 2.512 s for landscape and 4.036 s waiting
for distant buildings. The 171 regions published 1,027 meshes with no read
failures. The client saw 476 covered frames and 64 restored frames before
entry. The largest interval was 1,185 ms. The short walk averaged 35.30 FPS
with 1 correction and 1 replay step. The terrain stage was shorter. Overall
time increased by 0.671 s, so no additional end-to-end gain is established.

### Parallel distant buildings and local catalog preparation

The [new worker check](../reports/coop_gameplay/s06_arrival_parallel_red/20261212T023556Z/run.json)
failed on the serial library. The [paired build](../reports/coop_gameplay/s06_view_build/20261212T023634Z/run.json)
and [isolated controls](../reports/coop_gameplay/s06_arrival_parallel_after/20261212T023808Z/run.json)
passed 40 building, 93 model and 23 startup checks. Up to two workers
prepare separate immutable regions when at least six hardware threads
are reported. Each packet names its owning version, including cancelled
completion markers. Both workers share the previous snapshot, memory,
queue and upload limits. Both ran together. The same 40 resident and
archive surface hashes matched the serial run. Replacement, disable
and reload still drained the old jobs.

This experiment restored the installed render catalog after the local
templates finished, if the verified world had yet to arrive. Registration
still validated the catalog. Only the standard opaque regional cover can
defer 3D rendering until 90% of the building regions are ready. The UI
and all scene admission gates remain active. [Script and native verification](../reports/coop_gameplay/s06_presentation_closure/20261212T023956Z/run.json)
passed for all 1,918 scripts and 16 native signatures.

The [two-worker run](../reports/coop_gameplay/s05_hud_scene/20261212T024325Z/run.json)
passed 37 host and 184 client checks. Source, inputs, render bake and protected
data matched. Request to download took 7.314 s, the required transfer 9.700 s,
then scene through admission 19.101 s, for **36.115 s**. Both workers ran.
All 171 regions and 1,027 meshes were ready before their gate, with 112
overlapped reads, zero read failures and a four-upload peak. All draws
resumed before play. Of the loading frames observed, 371 were covered
and 133 restored. The terrain wait took 3.042 s with 18 prepared meshes,
landscape 2.991 s and nearby object collision 1.442 s. Resident startup
then cost 3.616 s because its previous early opportunity required waiting
for buildings. The short walk averaged 32.01 FPS with 2 corrections and
36 replay steps. The largest join interval was 1,311 ms.

### Independent resident preparation

The catalog experiment used 871 ms on the main thread and required a
second fingerprint at registration. Scene setup still took 6.229 s.
The extra pass was removed. The ordinary preflight and registration
validate the installed catalog. Local template reuse remains.

Once the regional client has restored the snapshot, selected a spawn,
published local terrain collision and installed the starting water view,
resident preparation can advance independently of the distant renderer.
It still requires collision for each individual actor, and can advance
at most once per loading tick. The last readiness check remains mandatory.

The [next script and API check](../reports/coop_gameplay/s06_presentation_closure/20261212T024810Z/run.json)
passed all 1,918 scripts and 16 native signatures.

The [independent resident run](../reports/coop_gameplay/s05_hud_scene/20261212T025334Z/run.json)
passed 37 host and 184 client checks, with clean exits and unchanged
protected data, source, inputs and bake. The client joined in **33.094 s**,
comprising 6.438 s for setup, 7.903 s for transfer and 18.753 s through
admission. Preparing residents began during nearby terrain loading.
No separate wait was recorded for residents or buildings. Both workers
ran, with 111 overlapped reads and 1,027 meshes across all 171 regions.
There were 486 covered frames and two restored frames during loading.
The 22 terrain hits coincided with 3.762 s near terrain and 6.324 s for
landscape coverage. Scene setup took 6.155 s. The largest join interval
was 1,206 ms. Short movement averaged 41.09 FPS, with nine corrections
and 67 replay steps. The longer coverage interval and 150 fine requests
were measured together. This does not isolate a cause.

### Regional terrain coverage

The [planner regression](../reports/coop_gameplay/s06_arrival_cut_red/20261212T030028Z/run.json)
demonstrated a request to bake a missing, still-split parent after the
renderer had already published a finer child. The available cut cannot
use that parent to replace its visible descendant. During regional entry
the scheduler defers these absent ancestors. It retains all requested
residency keys, siblings, repairs and original publication gates. Normal
play and local saves keep the original schedule.
[All 662 planner, 79 CPU terrain and three fallback checks](../reports/coop_gameplay/s06_arrival_cut_after/20261212T030051Z/run.json)
passed, including a missing sibling, restoring the normal request set
and an uncovered parent that must still be built.

The [script, API and binary check](../reports/coop_gameplay/s06_presentation_closure/20261212T030115Z/run.json)
passed all 1,918 scripts and 16 native signatures.

The [empty client with startup deferral](../reports/coop_gameplay/s05_hud_scene/20261212T030517Z/run.json)
passed 37 host and 184 client checks. Source, inputs, render bake and
11,732 protected entries matched. The first joined state took **32.220 s**,
with setup 6.535 s, required transfer 7.812 s and scene through admission
17.873 s. The 256 m terrain job count dropped from 11 to seven. The client
used 22 prepared tiles and waited 4.111 s for nearby terrain, 3.872 s for
landscape and 1.202 s for residents. Scene setup took 6.867 s. All 171
building regions and 1,027 meshes arrived with no separate wait or read
failures. The client observed 383 covered and 49 restored loading frames.
The largest join interval was 1,234 ms. The short walk averaged 27.48 FPS,
with one correction, no replay steps and a 58.317 ms worst interval.

### Transition to player control

The [handoff regression](../reports/coop_gameplay/s06_arrival_play_red/20261212T030936Z/run.json)
confirmed that the first implementation requeued the hidden coarse parent
on the first ordinary play plan. That does not prove it caused the slower
short walk. The native planner now reuses its existing visible-descendant
flags. The regional client opts in for both loading and play. As soon as
the player moves far enough to coarsen the branch, the missing fallback
becomes eligible in the same plan. Existing calls keep the default behavior.

The [terrain build](../reports/coop_gameplay/s06_landscape_build/20261212T031018Z/run.json)
passed for both targets. The [seven focused suites](../reports/coop_gameplay/s06_arrival_play_after/20261212T031205Z/run.json)
passed 911 assertions, comprising 663 planner, 14 navigation, 19 generation
mesh handoff, 79 CPU terrain, three fallback, 40 building and 93 model
checks.

The [first full check](../reports/coop_gameplay/s06_presentation_closure/20261212T031233Z/run.json)
stopped at report admission before compiling. [Verified retention](../reports/coop_gameplay/s00_telemetry_retention/20261212T031319Z/run.json)
recovered 1,107,563 ready bytes from duplicate samples in 16 already
archived receipts. The exact samples remain in the archive. No save,
limit, compiler setting or gameplay threshold changed.

The [rerun at the original limits](../reports/coop_gameplay/s06_presentation_closure/20261212T031328Z/run.json)
passed all 1,918 scripts and 16 signatures. The generated API matches
the combined terrain and structures builds.

The [native planner cold join](../reports/coop_gameplay/s05_hud_scene/20261212T031615Z/run.json)
passed 37 host and 184 client checks with clean exits and all preservation
guards intact. Setup took 6.256 s and required transfer took 7.428 s.
The next 17.102 s brought the total to **30.786 s**. Scene setup took
6.540 s, terrain and collision 3.917 s and landscape coverage 4.724 s.
There were 20 prepared terrain hits, 416 covered frames and two restored
loading frames. The client published all 171 regions and 1,027 distant
meshes, including 112 overlapped reads and no failed reads. The largest
join interval was 1,187 ms. The short walk averaged 37.01 FPS with one
correction, zero replay steps and a 46.371 ms worst interval. The results
vary between runs and remain below the frame rate target.

### Inventory of terrain, water and building downloads

The [six unchanged controls](../reports/coop_gameplay/s06_arrival_files_before/20261212T032013Z/run.json)
passed 817 assertions. The [scheduler test](../reports/coop_gameplay/s06_arrival_files_red/20261212T032117Z/run.json)
passed the existing 406 assertions and failed the two new inventory checks.
The [world runtime build](../reports/coop_gameplay/s06_regional_build/20261212T032238Z/run.json)
passed for both targets.

The receiver reuses digest names and the initial directory listing taken
under the cache lease. The request scheduler avoids opening both a missing
final file and a missing part when neither existed. Existing files and
partial records use the original probe. The first attempt to open a record
clears the hint on every matching digest. Write admission, hash checks,
atomic publication, byte limits and the public manifest remain unchanged.
Small record verification now sizes its read buffer to the actual payload
up to the same 64 KiB maximum.

The [six repeated suites](../reports/coop_gameplay/s06_arrival_files_after/20261212T032417Z/run.json)
passed 819 checks. The scheduler used the hint on more than 450 formerly
absent members in the interrupted batch fixture and zero on warm reuse.
The protected data, inputs and source matched.

The [combined verification](../reports/coop_gameplay/s06_presentation_closure/20261212T032504Z/run.json)
passed 1,918 scripts and all 16 native signatures with fresh API extraction.

The [integrated empty-cache repeat](../reports/coop_gameplay/s05_hud_scene/20261212T032814Z/run.json)
passed 37 host and 184 client checks. Both exited cleanly and the source,
render bake, inputs and all 11,732 protected entries matched. The client
reached play in **31.554 s**. Setup took 6.415 s, required transfer 7.557 s
and scene through admission 17.582 s. The first transfer sample at handoff
reported 2,039 known-absent products. The next reported 4,985 by the end
of its sampling interval. Fewer open attempts did not establish a faster
transfer. The earlier 30.786 s run had transferred the required bytes in
7.428 s.

Scene setup took 6.150 s, terrain and collision 3.906 s, landscape 5.172 s
and admission 1.873 s. The client reused 22 prepared terrain meshes,
published all 171 building regions and 1,027 meshes and overlapped 110
archive reads. It observed 451 covered and two restored loading frames.
The peak join interval was 1,220 ms. The short walk averaged 44.89 FPS
with a 34.124 ms worst interval, one correction and two replay steps.

The [in-memory key measurement](../reports/coop_gameplay/s06_arrival_keys_before/20261212T033315Z/run.json)
repeated 200 lookups each on unedited and edited fields from two generators.
All four groups produced consistent digests. The medians for 200 lookups
were 17.127–22.239 ms. This isolates an already resident field. It does
not explain the full integrated key time, which also includes first use
and contention. No key format or terrain digest changed.

The [unchanged-code repeat](../reports/coop_gameplay/s05_hud_scene/20261212T033631Z/run.json)
passed 37 host and 184 client checks again. Both processes exited cleanly.
All 11,732 protected entries, source, inputs and render bake matched their
pre-run guards. Only the two issue README files differed between the 624
entries of the two runs' input manifests. The first joined state arrived
in **31.082 s**. Setup took 6.329 s, transfer 7.231 s and the remaining
work 17.522 s. The first post-handoff sample again reported 2,039 known
absences. Scene setup took 6.237 s, nearby terrain 3.989 s, landscape
4.181 s and residents 1.439 s. All 171 regions and 1,027 distant meshes
arrived without a separate building wait. There were 23 terrain hits,
112 overlapped building reads, 388 covered and 53 restored loading frames.
The largest join interval was 1,176 ms. The short walk averaged 41.13 FPS,
with five corrections, 150 replay steps and a 91.339 ms worst interval.

Both runs of the inventory build missed 30 seconds. Their mean was 31.318 s.
The earlier 30.786 s run preceded the inventory change. The data does not
establish a gain from that change. A further timing experiment should
separate host checkpoint creation and manifest preparation from actual
connection time, and measure how much terrain worker time is spent waiting
for other owners. Timing here begins against an already running host.
The severe observer disconnect, frame pacing, image export warning and
physical checks remain open. No result here authorizes the final commit.

### Interleaved terrain reads and the GPU baseline

The [combined before run](../reports/coop_gameplay/s06_arrival_parallel_before/20261212T035101Z/run.json)
is invalid. Its last script printed 23 successes but the launcher stopped
it when the shader cache and the planning fixture exceeded their combined
16 MiB scratch allowance. [Startup alone](../reports/coop_gameplay/s06_arrival_scene_before/20261212T035413Z/run.json)
passed 23 checks. The limits remain unchanged.

A geometry dependency scan visits the same 64 m regions on consecutive
rows. Previously the store discarded each decoded region on crossing its
edge. [The regression on the previous library](../reports/coop_gameplay/s06_arrival_faults_red/20261212T035900Z/run.json)
failed the new read-count check. That build had no residency counter for
actual region reads, so there is no measured before count. The store now
retains complete authenticated regions in least-recently-used order under
the original combined 64-page limit (768 KiB of samples). Another
checkpoint, a new mount or close invalidates those entries. Missing
products still fail closed. No change to the file format, geometry keys,
dirty-page pins, disk quota or session protocol.

[Both native targets and API](../reports/coop_gameplay/s06_landscape_build/20261212T035955Z/run.json)
passed. [Nine controls](../reports/coop_gameplay/s06_arrival_faults_after/20261212T040127Z/run.json)
passed 1,002 checks. The 26-page fixture read exactly four regions in
2.059 ms and reproduced the resident digest and every saved byte.
[Residency, storage, session scheduler and catch-up](../reports/coop_gameplay/s06_arrival_storage_after/20261212T040235Z/run.json)
passed 23, 88, 408 and 49 checks, including eviction, checkpoint changes
and rejected reads of damaged data. [Managed scripts and native signatures](../reports/coop_gameplay/s06_presentation_closure/20261212T040328Z/run.json)
passed before the rendered repeat.

The first rendered attempt stopped before launch on scratch admission.
[Verified retention](../reports/coop_gameplay/s00_arrival_retention/20261212T040721Z/run.json)
archived 63,425,577 bytes of completed isolated arrival checks and
[the rendering lab](../reports/coop_gameplay/s00_arrival_retention/20261212T041100Z/run.json)
archived 31,042,036 bytes. No change to a storage limit.

The [normal join after the page change](../reports/coop_gameplay/s05_hud_scene/20261212T041126Z/run.json)
passed 37 host and 185 client checks with all guards intact. Setup took
7.110 s, transfer 7.624 s and remaining work 18.564 s, for **33.298 s**.
The terrain owner reported 2,378 faults, 548 region reads including
verification, 63 retained decoded pages and no storage failures.
The 256 m dependency-key total was 273.594 ms over nine jobs versus
517.884 ms over seven jobs on the previous repeat. Scene setup rose to
7.327 s, nearby terrain took 3.628 s and landscape 4.601 s. There was
no separate building delay. All 171 regions and 1,027 meshes arrived.
The largest join interval was 1,654 ms. The short walk averaged 28.74 FPS
with two corrections, 36 replay steps and a 55.889 ms worst frame.
This run did not show an end-to-end speedup. See the [frame budget and
optional GPU experiments](WORLD_RENDERING_CONTRACT.md#active-frame-budget-and-distance).

### Idle publication of content and template preparation

The [before control](../reports/coop_gameplay/s06_arrival_idle_red/20261212T041802Z/run.json)
detected the missing deferred write path. The terrain worker now queues up to
256 immutable, dependency-keyed startup packets under the smaller of 8 MiB
and the derived cache quota for this regional client. An input, save or queued
request preempts the next write. A full queue skips only the optional disk
copy. Shutdown drops unstarted copies. Content is checked on reuse and
lighting is refreshed. The read-only join avoids a duplicate snapshot write.
Ordinary edits, local save publication and the host's checkpoint are unchanged.

[Four controls passed 775 checks](../reports/coop_gameplay/s06_arrival_idle_after/20261212T041835Z/run.json),
including a fresh load of the saved packet, queue limits and preemption.
The verified scene can start terrain reconstruction before assembling the
building previews when its browser has retained the required inputs. A
[script type inference failure](../reports/coop_gameplay/s06_arrival_scene_overlap/20261212T041920Z/run.json)
blocked this change until the condition received an explicit boolean type.
[Startup and cancellation](../reports/coop_gameplay/s06_arrival_scene_typed/20261212T042327Z/run.json)
then passed 23 checks. The next join also checks that the prefab catalog,
refresh connection and preview mesh exist at admission.
[Archive verification](../reports/coop_gameplay/s00_telemetry_retention/20261212T042408Z/run.json)
recovered 1,065,915 bytes of duplicate telemetry while keeping exact
originals. The three storage control runs retained 49,001,128 bytes of
private scratch by hash.

The [compiler, API and binary check](../reports/coop_gameplay/s06_presentation_closure/20261212T042416Z/run.json)
passed. The [rendered trial](../reports/coop_gameplay/s05_hud_scene/20261212T042855Z/run.json)
passed 37 host and 186 client checks, with clean exits and all preservation
guards. Setup took 7.046 s, the transfer 8.217 s and remaining work 17.193 s,
for **32.456 s**. All 171 regions and 1,027 distant meshes arrived with no
separate wait or read failures. The largest join interval was 1,374 ms.
Scene setup took 6.855 s. Nearby terrain and landscape fell from a combined
8.229 to 4.895 s. Small terrain jobs logged 480 ms of total worker time
versus 4,354 ms previously. More background work fit before admission,
including 22 requests for 256 m coverage versus nine previously.
The derived cache recorded 155 writes, 29 evictions, 7,963,624 retained
bytes and no failed writes. Terrain reported 63 decoded pages and no
storage faults that failed. Nearby object collision then accounted for
3.318 s of waiting. The short walk averaged 26.94 FPS with 10 corrections,
116 replay steps and a 68.505 ms worst interval. These observations do
not establish a movement improvement or explain every slow frame.

### Nearby collision and the distant renderer

A [control against the earlier coordinator](../reports/coop_gameplay/s06_arrival_models_red/20261212T043449Z/run.json)
detected missing arrival prioritization. The next trial gives the nearby
physical models first access to the existing eight transfer slots. During
a regional join the load radius starts at 64 m and returns to 384 m
immediately after the departure collision check, after 120 attempts or
when loading ends. Per-asset minimums and navigation demand still apply.
The independent visual horizon, 512 m retention, collision checks and
shared scheduling budgets are unchanged. [The targeted checks](../reports/coop_gameplay/s06_arrival_models_after/20261212T043523Z/run.json)
passed 55 catch-up, 40 building and 93 model assertions, including the
fallback deadline and reset at the next checkpoint.

The [compilation and native checks](../reports/coop_gameplay/s06_presentation_closure/20261212T043537Z/run.json)
passed for 1,918 scripts and 16 native signatures. The [cold join](../reports/coop_gameplay/s05_hud_scene/20261212T043921Z/run.json)
passed 37 host and 186 client checks. The protected 11,732 entries, inputs,
working files and render bake were unchanged. Setup took 6.465 s, transfer
8.056 s and scene plus admission 16.871 s, totalling **31.392 s**. The
coordinator used 28 priority frames and 294 ordinary frames. Nearby object
collision no longer appeared as a separate wait. Scene setup took 7.453 s,
landscape coverage 3.662 s, and distant buildings required a final 1.841 s.
The peak join interval was 1,249 ms. All 171 regions and 1,027 meshes
arrived with 112 overlapping reads, one stale result and no read failures
or budget rejections. Terrain decoded 55 pages and reported no storage
failures. The short walk averaged 33.69 FPS with 3 corrections, 8 replay
steps and a 46.470 ms worst interval. This misses both targets.

### Distant building uploads behind the loading screen

The [before check](../reports/coop_gameplay/s06_arrival_cover_red/20261212T044750Z/run.json)
failed two new checks for covered and visible upload accounting. The first
attempt at 04:47:22 UTC lost the harness summary while an archive renamed
a pending file. The isolated harness now tolerates just that transient
absence during live enumeration and retains the final size checks.

The native uploader samples the viewport when work is pending. With 3D
disabled it can consume up to eight ready meshes, bounded by the existing
queue. The normal visible path still processes up to four. Both stop
after the same 1 ms soft slice. A single upload can overrun that slice.
No waits, extra worker, new graphics backend or reduced draw distance
were introduced. This rule applies to any 3D-disabled viewport with
pending distant building work. The regional join restores 3D before play.

The [paired build](../reports/coop_gameplay/s06_view_build/20261212T044823Z/run.json)
and [regressions](../reports/coop_gameplay/s06_arrival_cover_after/20261212T044936Z/run.json)
passed 44 building, 93 model and 55 catch-up checks. All 20 resident and
20 archived surface hashes matched the preceding build. The fixture
also rebuilt the same resident surfaces both under cover and after
reveal. [Compilation and API checks](../reports/coop_gameplay/s06_presentation_closure/20261212T044949Z/run.json)
passed for all 1,918 scripts and 16 native signatures.

The [first covered-upload join](../reports/coop_gameplay/s05_hud_scene/20261212T045235Z/run.json)
reached the first joined state in **28.292 s**. It passed 37 host and
187 client checks, including play and shutdown. Transfer and setup also
improved. The 3.100 s overall difference from the preceding trial cannot
be assigned to uploads alone. Scene setup took 6.093 s and the remaining
distant-building wait fell from 1.841 to 1.483 s. All 171 regions and
1,027 meshes arrived, including 949 uploads while covered. Peaks were
eight covered and four visible. There were no failed reads or budget
rejections, one stale result and 110 overlapped reads. The longest single
upload took 12.353 ms. The largest interval during entry was 1,205 ms.
The client view shows the street, buildings, foliage and HUD after reveal.
A single frame does not establish far-view continuity.

The short walk averaged 39.54 FPS, with one correction, 37 replay steps
and a 53.240 ms longest interval. Sampled private commit and dedicated GPU
allocations peaked at 4.747 and 1.641 GiB for the host, 4.084 and 1.639 GiB
for the client. Windows process samples every half second can miss spikes.
No measurement of total device usage or sustained 61 FPS follows.

The [unchanged repeat](../reports/coop_gameplay/s05_hud_scene/20261212T045728Z/run.json)
joined in **29.339 s** with the same 625 source entries and the same
11,732 protected entries. It passed 37 host and 187 client checks.
Setup took 6.368 s, transfer 7.875 s, and scene work plus admission
15.096 s. Scene setup took 6.086 s and the final wait for distant
buildings took 1.993 s. The peak join interval was 1,157 ms. Again all
171 regions, 1,027 meshes and 144 local water regions arrived. There
were 949 covered uploads, a peak of eight covered and four visible, 111
overlapped reads, one stale result and no read failures or budget
rejections. One upload took 11.306 ms. Both clients retained 61 decoded
pages. The repeat walk averaged 35.63 FPS with five corrections, 37 replay
steps and a 75.409 ms worst interval. Sampled private commit and dedicated
GPU peaks in GiB were 4.749 and 1.641 on the host, 4.067 and 1.639 on
the client. Both runs passed all protection checks and both processes
returned zero each time. The existing general_world.png export warning
remains open.

These two samples clear 30 s from Join to shared play on this fixture
with a running local host. The narrower margin is 661 ms. Host boot,
Internet delivery, the first response to an input, other saves, continuous
travel and sustained frame pacing require separate measurements. The
building wait varied across the two runs. Keep the 1 ms soft limit and
profile the long individual uploads and scene startup stalls before
considering any larger batch or alternative graphics backend.

[Verified retention](../reports/coop_gameplay/s00_arrival_retention/20261212T050025Z/run.json)
archived 37,827,060 bytes of scratch from four closed scene and GPU probes
before the longer travel check. Raw results remain available. No save,
source file or storage ceiling changed.

### Dedicated travel after covered uploads

The [moderately impaired 384 m route](../reports/coop_gameplay/s06_moving_views_far/20261212T050237Z/run.json)
used the same 625 source entries, one headless authority and two rendered
clients on this PC. Both used normal regional negotiation. It passed
351 functional checks (35 host, 279 moving client, 37 observer) with
three clean exits, the compound save and all preservation checks intact.
Loss and duplication affected both links. The writer lost 174 packets
during the simulated 2.7 s blackout. This is separate from the open
severe-link failure and the two-computer requirement.

| Same route | Moving join | Observer join | Walk FPS | Worst interval | Corrections | Replayed steps |
|---|---:|---:|---:|---:|---:|---:|
| [Grouped baseline](../reports/coop_gameplay/s06_moving_views_far/20261212T015253Z/run.json) | 46.244 s | 50.055 s | 41.72 | 325.327 ms | 192 | 5,373 |
| Covered upload build | 47.204 s | 43.770 s | 40.53 | 422.102 ms | 50 | 920 |

Each client restored 171 building regions and 1,027 meshes without read
failures. The moving client crossed seven terrain cells. The authority
measured 368.018 m at the far check and the return finished within
0.837 m of the start. The moving client logged 4,392 rendered frames
over 108.367 s in 36 movement samples. Three samples had a maximum
interval above 100 ms. The longest interval was in the segment aimed at
(901.1431, 45.00401, 892.0), with one correction, 21 replay steps and a
peak visual residual of 0.990 m in that segment. The earlier run had 35
samples. The traces establish neither a causal link to the upload policy
nor a repeatable reduction in corrections. Repeat the same return segment
with the existing CPU and GPU timing markers, then repeat without tracing.

The authority peaked at 1.543 GiB private commit. Its GPU counter was
unavailable, so overall telemetry is incomplete. Client private peaks were
4.300 and 4.111 GiB, with 1.641 and 1.639 GiB sampled dedicated GPU usage.
The functional route passed. Neither impaired join met 30 s, and the walk
missed the frame budget.

## Negotiated world entry · 2026-12-12

The normal browser can now select generated water by region. The host builds
both authenticated manifests from one sorted catalog and one set of pinned
readers. The ready acknowledgement chooses a digest before the first bulk
frame. Only one manifest crosses the network. A peer with no matching
capability keeps full delivery. The alternate changes only version-one
generated water body flags. The world root, index, edited water, unknown
versions and other critical records retain their original requirements.
The existing product hashes, budgets and cache handoff still apply.

The browser starts bounded loading of installed resources during connection.
It keeps the local packed scene and template inputs until handoff. No path
comes from the host. Player admission still requires verified local water,
terrain coverage, collision, visible buildings, residents and authority.
The transfer starts optional requests only after the scene has taken
ownership. Cancelling must release speculative work and any borrowed cache.

The [six baseline checks](../reports/coop_gameplay/s06_regional_before/20261211T234043Z/run.json)
passed 770 assertions. The [new test](../reports/coop_gameplay/s06_regional_red/20261211T234347Z/run.json)
failed on the missing offer before the change. After the
[world runtime builds](../reports/coop_gameplay/s06_regional_build/20261211T234446Z/run.json)
the [same checks](../reports/coop_gameplay/s06_regional_after/20261211T234813Z/run.json)
passed 792 assertions. They cover simultaneous full and regional receivers,
changed or malformed identities, late selection, exact background completion,
catch-up and water retirement. This compatibility proof exercises the old
handshake against the new runtime. It does not certify mixed game releases.

The [first compilation attempt](../reports/coop_gameplay/s06_presentation_closure/20261211T234859Z/run.json)
stopped at report admission. After verified retention the [retry](../reports/coop_gameplay/s06_presentation_closure/20261211T235116Z/run.json)
passed. The first rendered launch also stopped at scratch admission.
[Archiving nine completed test outputs](../reports/coop_gameplay/s00_exit_retention/20261211T235247Z/run.json)
recovered 68,651,378 ready bytes. Limits remained unchanged.

| Empty browser to shared play on one PC | Offer | Required transfer | Scene and admission | Total |
| --- | ---: | ---: | ---: | ---: |
| [Previous normal join](../reports/coop_gameplay/s05_hud_scene/20261211T233124Z/run.json) | 5.515 s | 27.551 s | 34.283 s | 67.349 s |
| [Regional negotiation and local scene overlap](../reports/coop_gameplay/s05_hud_scene/20261211T235258Z/run.json) | 6.656 s | 11.448 s | 25.310 s | 43.414 s |
| [After placement and cancellation repairs](../reports/coop_gameplay/s05_hud_scene/20261212T001208Z/run.json) | 6.931 s | 11.461 s | 23.865 s | 42.257 s |

The first negotiated join required 5,588,482 of 39,356,028 product bytes
before handoff, down from 32,941,526. Its 1,287,652-byte manifest and wire
framing are separate. On the scene clock the packed scene was ready at
9.910 s, the template inputs at 13.304 s and the verified cache at 18.088 s.
All 319 retained resources were released after handoff. There were 144
installed local water regions and 18,953,331 verified product bytes by play.
The host and client passed 196 checks and exited cleanly. The client walked
one short leg at 49.49 FPS, with a 30.89 ms maximum interval. The longest
observed join frame gap was 1,294 ms. Different gameplay routes exercise
different numbers of assertions.

### A faster state transition that failed gameplay

With CPU-only forest decoding in flight during download and dormant resident
preparation overlapping distant buildings, the [second local run](../reports/coop_gameplay/s05_hud_scene/20261212T000100Z/run.json)
reached the session's joined state at 40.753 s. Forest preparation hid
492.738 ms of worker time. The separate wait for residents disappeared.
That result **failed** the subsequent private inventory test. The host
confirmed the profile. All four private baselines were still absent at
the original 15 s deadline. The replay cursor was at 1, installing model
commit 2. All preservation checks passed.

The [isolated placement regression](../reports/coop_gameplay/s06_exit_join_model_red/20261212T000607Z/run.json)
failed one check and passed 92. A newly placed model in a previously empty
region was drawn but its readiness still depended on the collection's
last unrelated region. The renderer now uses one bit per pending storage
region in the existing visual page entry. Aligned pages span at most four
regions per axis. The bits fit in 64 bits, with no second index. A new
region can finish once its own page publishes. Unpublished changes,
pending siblings on the same page and collision still block readiness.
This reproduces a cause of delayed admission. The interrupted replay did
not record which of its visual and collision checks was waiting.

[Both structures targets](../reports/coop_gameplay/s06_view_build/20261212T000631Z/run.json)
built. [All 93 model and 35 building checks](../reports/coop_gameplay/s06_exit_join_model_after/20261212T000806Z/run.json)
passed. The startup control failed cancellation, independently of model
readiness. A [focused check](../reports/coop_gameplay/s06_exit_join_cancel_red/20261212T000922Z/run.json)
reproduced a cancellation accepted as success at the last callback.
The shared startup loader now checks cancellation after the final yield
and after reporting progress. The [combined rerun](../reports/coop_gameplay/s06_exit_join_cancel_after/20261212T001008Z/run.json)
passed 23 startup, 93 model and 35 building checks with no diagnostics.

[Final script and native verification](../reports/coop_gameplay/s06_presentation_closure/20261212T001050Z/run.json)
compiled 1,918 scripts with zero errors, regenerated the API and checked
all 16 native signatures. Local runs use isolated profiles and the existing
Island_1703_720fdf74 fixture with read-only base data and owned overlays.
The host's own loading clock and new-world generation are separate. The
existing general_world.png image export warning remains recorded.

### Regional join before grouping small records

The repaired host passed 37 checks and the empty client passed 181. Both
exited cleanly. The private baseline arrived within its unchanged deadline.
The local packed scene was ready at 9.869 s and templates at 13.261 s.
CPU forest decoding took 479.566 ms and finished before the renderer needed
it. At the verified cache handoff, the resource phase reused the preloaded
scene. It took 0.008 ms to acquire it. Scene setup still took 6.292 s.
The client entered with 144 nearby water regions installed, 14,763,017
verified product bytes and distant data still pending.

The measured reduction from the previous full join was **25.092 s**
(37.3%). These are individual runs. The 42.257 s is time to the first
joined state. Private profile and gameplay assertions run afterward.
That run missed the 30 s target by **12.257 s**.
The largest remaining visible waits were 8.671 s for distant buildings,
4.340 s for local terrain and collision, and 2.399 s for landscape coverage.
Even eliminating the whole distant-building wait would leave 33.586 s.
Further work also needs to reduce time to handoff. Preserve the existing
visibility, collision, cache integrity, credit and profile requirements.

Four short movement legs averaged 36.36 FPS with a maximum interval of
52.069 ms. The longest observed gap during joining was 1,353 ms. No
movement corrections or replay steps occurred in that sample. Neither
sustained 60 FPS nor responsiveness under impairment is qualified.

[Cancelling a real download](../reports/coop_gameplay/s01_production_session/20261212T001702Z/run.json)
after the first public bytes passed 22 host and 10 client checks. The browser
remained open. No delayed scene launch, cache ownership, forest job, personal
world or host save copy remained. Both processes exited cleanly.

### Dedicated host and two clients on the same PC

The [first impaired route](../reports/coop_gameplay/s06_moving_views_far/20261212T001928Z/run.json)
used the ordinary negotiated path from a cold start. Its raw UDP profile
applied 50 ms RTT, 20 ms jitter, 1% loss and 2% duplication. The two
clients joined after 57.884 s and 55.928 s. The moving client crossed seven
terrain cells on the 384 m route and returned within 0.671 m of its origin.
Its region count rose from 144 to 403. The observer passed 32 assertions.
The first mining press arrived while the game reported a world update.
Six gathering assertions failed, including wear, progression and sound.
The run failed before the blackout. All preservation checks matched.

The test used an input sequence captured before a possible view change.
Sequences restart at zero for each view. It could also click after its
15 s wait expired. The test now requires two acknowledged inputs in the
current view and the normal private profile and action readiness checks
within the same 15 s deadline. A timeout explicitly fails the test. The
single click, inventory, wear, progression and audio assertions remain.
No runtime input guard changed.

The [updated assertion compiled](../reports/coop_gameplay/s06_presentation_closure/20261212T002858Z/run.json)
and the [same moderate route](../reports/coop_gameplay/s06_moving_views_far/20261212T003015Z/run.json)
passed 338 assertions across the dedicated host (35), moving client (271)
and observer (32). All processes exited cleanly and the save and input
guards matched. The clients joined after 56.331 and 66.044 s. The moving
client crossed seven terrain cells and returned within 0.831 m of the
starting point with 402 water regions installed. The 2.7 s blackout dropped
153 writer datagrams. Recovery, gathering, private state and the host save
passed. Across 35 measured walking segments the client averaged 40.86 FPS,
with 274 corrections, 8,693 replay steps and a 432.704 ms worst frame.
This is functional evidence on one machine. Smooth motion remains open.

The [severe cold start](../reports/coop_gameplay/s06_fault_severe/20261212T012018Z/run.json)
failed before either client entered the scene. The link applied 100 ms RTT,
20 ms jitter, 5% loss, duplicates and bursts from connection. At 60 s the
writer had verified 1,415,522 of 5,588,482 required bytes and the observer
1,760,012. The writer disconnected at 70.938 s with 49.444 s left on the
existing admission clock. No planned blackout had begun. The runner stopped
the dependent processes. Input, source, bake and protected data matched.
In the last host sample the writer had 31 pending records covering just
8,606 bytes in flight. The other peer had 32 records covering 251,250 bytes.
Small products can fill request slots with very few bytes. It does not
establish why the transport disconnected. Keep the existing deadlines.

### Grouped transfer at fe42a8db

The [before test](../reports/coop_gameplay/s06_small_records_before/20261212T012919Z/run.json)
failed two new expectations for interrupted and coalesced downloads.
The [rebuilt native pair](../reports/coop_gameplay/s06_regional_build/20261212T013121Z/run.json)
advertises an optional request format tied to the selected regional digest.
A request can carry up to 16 product digests for a single response of at
most 4,096 payload bytes. The host checks membership and total size before
reading. The receiver opens one member at a time, verifies its full hash
and publishes it separately. The group has no disk format. Resume offsets,
manifest identities, large products, old clients and cache paths keep their
original behavior. The worker still accepts 64 jobs and 256 KiB, with up to
32 outstanding requests in this configuration.

The [six controls](../reports/coop_gameplay/s06_small_records_after/20261212T013319Z/run.json)
passed 817 assertions. The new cases include a corrupt last member followed by
restart, warm cache reuse, an absent capability and invalid member lists.
The warm control is a native fixture. It does not qualify whole-world rejoin.

The [rendered browser repeat](../reports/coop_gameplay/s05_hud_scene/20261212T013416Z/run.json)
passed 37 host and 182 client checks with clean exits and unchanged guards.
Elapsed time from requesting a join to the first joined state on a running
host was **39.863 s**, 9.863 s over target. The test used two processes on
one computer and an empty client cache. The test clock at the later entry
sample read 39.916 s. The last transfer sample before play showed 3,561
individually verified products delivered in 333 grouped frames, including
background transfers. By entry 19,400,346 bytes and 144 water regions were
available. The local packed scene was ready at 11.055 s and template inputs
at 14.953 s. Cache handoff was at 16.453 s.

| Normal browser measurement | Setup | Required transfer | Scene and admission | Total |
| --- | ---: | ---: | ---: | ---: |
| Full generated water | 5.515 s | 27.551 s | 34.283 s | 67.349 s |
| Regional, single requests | 6.931 s | 11.461 s | 23.865 s | 42.257 s |
| Regional, grouped requests | 7.674 s | 8.795 s | 23.394 s | 39.863 s |

Single observations cannot establish repeatability. Remaining waits include
6.983 s of scene setup, 4.734 s of nearby terrain and collision, 2.831 s of
landscape coverage and 6.557 s of distant buildings. The worst join gap was
1,298 ms. Four short walking segments averaged 36.91 FPS with 3 corrections,
63 replay steps and a 59.255 ms worst interval. Smooth play is still open.

In the [grouped severe repeat](../reports/coop_gameplay/s06_fault_severe/20261212T014101Z/run.json)
both clients passed admission under the original conditions. The writer
verified the required records by 44.381 s and joined at 69.346 s. The
observer had the records by 41.912 s and joined at 103.062 s. Gathering,
cover collection and a terrain edit ran. The observer lost the transport
32.903 s after joining. Three observer checks failed and the runner stopped
the dependent host and writer before the planned blackout. The writer link
dropped 2,996 of 37,588 datagrams and the observer link dropped 2,308 of
29,168, including burst loss. All four preservation guards passed.

This repeat advances the point of failure beyond download. It does not
prove a cause for the disconnect or qualify the severe route. Compare
per-peer transfer and transport state at the actual loss of connection.
Retain existing timeouts, final gameplay checks and the two-computer gate.
The earlier moderate route and cancellation evidence predates grouped delivery.

The [first compiler invocation](../reports/coop_gameplay/s06_presentation_closure/20261212T014535Z/run.json)
was denied by the report forecast. After [verified archive retention](../reports/coop_gameplay/s00_telemetry_retention/20261212T014643Z/run.json)
the [repeat](../reports/coop_gameplay/s06_presentation_closure/20261212T014654Z/run.json)
passed 1,918 scripts and 16 native signatures with the regenerated API.
No limit changed.

### Integrated checks after grouping

The [live cancellation repeat](../reports/coop_gameplay/s01_production_session/20261212T015028Z/run.json)
passed 22 host and 10 client checks. The browser went from downloading to
idle in 191 ms. No scene opened after cancellation. Both processes exited
cleanly and all four preservation guards matched.

The [grouped 384 m route](../reports/coop_gameplay/s06_moving_views_far/20261212T015253Z/run.json)
passed 335 assertions across the dedicated host (35), moving client (268)
and observer (32). Both clients were on the same physical machine. Required
data arrived by 21.986 and 21.685 s, with shared play at 46.244 and 50.055 s.
The moving client crossed seven terrain cells and returned within 0.831 m,
with 409 water regions installed. The planned 2.7 s input blackout dropped
262 datagrams. The client recovered on the original connection and authority
epoch. Gathering, paid block and addon placement, private isolation, host save
and all four guards passed with clean exits. Over 35 walking segments the
client averaged 41.72 FPS with 192 corrections, 5,373 replay steps and a
325.327 ms worst interval. This is a functional pass only.

### Cold start and warm rejoin after a host restart

The [two-session test](../reports/coop_gameplay/s06_warm_rejoin/20261212T020349Z/run.json)
passed 358 checks (37 host, 183 client, 38 restarted host, 100 returning
client). All four processes exited cleanly. The same world was admitted in
a new authority epoch. The saved inventory, earned XP, allocated skill
ranks and private player state survived the restart. All input, source,
bake and protected-file guards matched.

| Client cache | Setup | Required transfer | Scene and admission | Join to shared play | Received by entry sample |
| --- | ---: | ---: | ---: | ---: | ---: |
| Empty | 6.590 s | 7.853 s | 23.211 s | **37.654 s** | 22,196,913 B |
| Reused after restart | 4.151 s | 4.848 s | 18.409 s | **27.408 s** | 1,630,085 B |

Elapsed times use the same request and first joined events as the earlier
runs. The transfer counters include the manifest, frame overhead and
background traffic by the later entry samples at 37.678 s and 27.434 s.
Cache reuse reduced received bytes by 92.7% at those samples. This is
one local pair, with host startup outside the join clock. It does not
measure two computers or a fresh download over the internet.

Both grouped cold observations still need 7.654 to 9.863 s of improvement.
The new cold measurement includes 7.333 s of scene setup, 5.089 s of
nearby terrain and collision, 2.805 s of landscape coverage and 6.005 s
of distant building work. Eliminating that last wait alone would still
miss 30 s. Keep visible coverage and collision readiness mandatory.

## Native world entry · 2026-12-12

The browser timer starts at Join and ends at shared play on an already
running host. Both processes render on one Windows PC. Each run uses island
`Island_1703_720fdf74` and an empty client. At this earlier checkpoint the normal route required full
water delivery. The regional test used the experimental generated
water projection. These are single comparisons with the same readiness
rules, so they cannot establish a typical or worst-case speedup.

| Route | Connect and prepare offer | Required transfer | Scene and admission | Total |
| --- | ---: | ---: | ---: | ---: |
| [Full water before](../reports/coop_gameplay/s05_hud_scene/20261211T225153Z/run.json) | 5.880 s | 26.154 s | 40.826 s | 72.860 s |
| [Full water with building changes](../reports/coop_gameplay/s05_hud_scene/20261211T230722Z/run.json) | 6.496 s | 25.225 s | 32.466 s | 64.187 s |
| [Full water final](../reports/coop_gameplay/s05_hud_scene/20261211T233124Z/run.json) | 5.515 s | 27.551 s | 34.283 s | 67.349 s |
| [Regional before](../reports/coop_gameplay/s06_streamed_water_session/20261211T223829Z/run.json) | 5.802 s | 10.398 s | 38.549 s | 54.749 s |
| [Regional with building changes](../reports/coop_gameplay/s06_streamed_water_session/20261211T231415Z/run.json) | 5.711 s | 11.127 s | 39.264 s | 56.102 s |
| [Regional final](../reports/coop_gameplay/s06_streamed_water_session/20261211T232433Z/run.json) | 5.343 s | 10.488 s | 30.469 s | 46.300 s |

The first full-water repeat saved **8.673 s**. Its wait for all 171
building regions fell from 7.502 to 4.789 s. All 1,027 distant meshes were
available with 111 overlapping archive requests. Nearby object visuals had
held entry for another 8.111 s. They were ready by that check on the repeat.
World inhabitants then held entry for 2.319 s instead of 0.368 s. These
are successive visible waits. CPU, storage and GPU activity overlap, and
removing a wait can expose work already in progress.

The seven required terrain roots and nine collision probes were unchanged.
The full-water client completed 35 coarse terrain jobs before admission
instead of 64. Far terrain continues streaming. The short walk averaged
44.96 then 43.93 FPS. The host first reported hosting at 60.628 then
60.848 s on its own clock. The final normal run reported hosting at
54.209 s. These single observations cannot qualify sustained movement
or a repeatable reduction in host startup time.

The first regional repeat regressed from 54.749 to 56.102 s. At 6/7 landscape
regions and 9/9 collision probes, 144 nearby water regions were installed
and their readiness checks had passed. Landscape coverage held entry for
16.715 s. All 64 coarse roots finished before admission. This exposed
an ordering defect in the native planner.

The [initial 654 planner checks](../reports/coop_gameplay/s06_exit_frontier_before/20261211T231855Z/run.json) passed. A
[late-parent fixture](../reports/coop_gameplay/s06_exit_frontier_red/20261211T231929Z/run.json) then isolated the defect.
One child is already visible. The renderer must keep that child when its
coarse parent arrives. The missing siblings were treated as ordinary detail
and could wait behind every distant root. The planner now records occupied
ancestor paths in the existing flag array. Its ordering and the renderer
share this information. Missing siblings compete with other required
coverage by distance while physical activation retains higher priority.
The request set, replacement rule and readiness checks stay intact.
[Both native targets built](../reports/coop_gameplay/s06_landscape_build/20261211T232011Z/run.json). The updated planner
[passed all 657 checks](../reports/coop_gameplay/s06_exit_frontier_after/20261211T232123Z/run.json).

In the regional test, the landscape wait fell from 16.715 to 2.629 s.
The client finished 33 coarse roots before admission instead of 64.
The final normal run waited 3.224 s for landscape coverage and finished
31 coarse roots before admission. It took 3.162 s longer overall than the
intermediate normal run. These two normal runs do not establish an additional
speedup from the terrain change. All preservation checks matched 11,732 entries.

The final short walks averaged 43.12 FPS with full water and 40.2 FPS with
regional water. They lasted 2.48 and 2.94 s respectively. Both clients
remained below the 60 FPS goal. Sustained movement still needs testing.

### Representation and work scheduling

- The distant block worker reads contiguous spans from an 18³ neighborhood.
  It performs at most 27 sparse chunk lookups per mesh, down from 5,832.
  Missing spans remain empty. A separate ticket can fetch one following
  region while a worker bakes the current one. The consumer checks the
  world generation, region version and digest. Archive replacement or a
  different checkpoint discards the queued read. The eight-result, 32 MiB
  queue and four-upload, 1 ms display slice remain in place.
- Native model loading gives the player's 128 m visual bounds priority once
  at startup. It uses transformed mesh bounds, moves shared draw pages
  together and keeps storage order within each group. Both read slots,
  page limits, collision, persistence and whole-world completion still apply.
  The join test collects one summary from the existing terrain job signal.
  No new per-frame reporting runs in the game.
- In the matched regional test, landscape coverage waited 2.629 s,
  local terrain and collision 4.377 s and the remaining
  distant building wait 5.971 s. A zero wait means the gate
  was satisfied when polled. Neither path bypasses scene or authority checks.

### Evidence and next decisions

The [original renderer](../reports/coop_gameplay/s06_exit_view_baseline/20261211T225625Z/run.json) passed 122 checks.
[Both new controls failed](../reports/coop_gameplay/s06_exit_view_red/20261211T225726Z/run.json) before the change.
[Both structures targets and API](../reports/coop_gameplay/s06_view_build/20261211T225847Z/run.json) built.
[283 checks passed](../reports/coop_gameplay/s06_exit_view_after/20261211T230426Z/run.json) after the change, including the
last storage region becoming visible early and eventual delivery of all 64
pages. Twenty resident and twenty archive-only meshes matched their respective
baseline array hashes. The sorted set digest was
`9dee9b4a35d247800911d5b25037c1d3893555bc0694b907009c5e3dfec93ac3`.
The [final checks](../reports/coop_gameplay/s06_presentation_closure/20261211T233535Z/run.json)
compiled 1,918 scripts and verified the API and 16 native build signatures.
Earlier raw logs may be in the verified cold archive listed beside a receipt.

The [cold terrain probe](../reports/coop_gameplay/s06_exit_pipeline_baseline/20261211T224738Z/run.json) matched 192 CPU/GPU packets.
The initial fallback assertion incorrectly relied on a build feature. The
active headless display had no rendering device. The revised test verifies
exact CPU fallback with no device dispatch. The first reuse experiment
exceeded the world boundary and was rejected. With [one warm device](../reports/coop_gameplay/s06_exit_view_baseline/20261211T225625Z/reuse_render.log), 16
in-bounds roots took 0.971 s on GPU and 0.936 s on CPU. The device copied
285,529,088 bytes including warmup. Keep GPU reconstruction opt-in. Test
device-resident output before paying for another CPU readback path.

The full route required 32,941,526 bytes, including 27,353,044 bytes in
4,775 generated water regions. The regional route required 5,588,482 bytes
up front. The final client held 16,426,891 verified bytes by shared play.
It still transfers additional data in the background. The final full-water
run spent 33.066 s before scene preparation. The regional run spent 15.831 s
there and another 30.469 s in scene preparation and admission. Reaching
30 s requires cutting or safely overlapping work in both stages. Next qualify
region demand, catch-up, far travel and cancellation under impairment.
Preserve the complete fallback for peers without regional support. Overlap
independent scene resources with transfer while keeping scene publication
and collision validation ordered. Neither route qualifies 30 s or 60 FPS.

New-world creation has a different clock. The [cold generation control](COLD_GENERATION_REUSE.md)
took 72.354 s, including 14.450 s planning and 10.342 s initializing the
generation scene and data. It recorded seven terrain handoffs for 226
first-play builds. Measure reuse of immutable generated columns by content
and revision before rebuilding them for first play. No generator, world
format or personal save was changed or requalified in this comparison.

## Local join and shutdown · 2026-12-12

The normal local test starts its clock when the browser requests a join.
It stops at the first shared-play state. The host is already running. Both
processes render on the same computer, using a protected island and an
empty client. Both offers required 32,941,526 bytes with full water data.

| Run | Connect and prepare offer | Required transfer | Scene and admission | Total |
| --- | ---: | ---: | ---: | ---: |
| [Earlier](../reports/coop_gameplay/s05_hud_scene/20261211T192655Z/run.json) | 5.876 s | 24.017 s | 46.841 s | 76.734 s |
| [With local preloading](../reports/coop_gameplay/s05_hud_scene/20261211T222619Z/run.json) | 6.924 s | 26.199 s | 42.240 s | 75.363 s |

The [archived host log](../reports/coop_gameplay/s05_hud_scene/20261211T222619Z/run.json)
first recorded hosting at 61.808 s on its own process clock. Starting the
host first and then joining from another window therefore involved about
137 s of work, excluding client launch and time spent in the menus.

During download the client prepared 123 assets from the installed index.
The remaining resource step fell from 10.365 s to 4.216 s. The total fell
by 1.371 s in this pair. Several changes landed between runs, so the pair
cannot establish a repeatable overall gain. Connection and transfer alone
exceeded 30 s. Of the 42.240 s after transfer, scene startup consumed another
10.931 s. The remaining 27.093 s include waiting for play readiness, binding
and admission. Separate these costs before changing delivery or readiness.
Preserve collision, water and saved-world checks on the way to 30 s.

Both processes exited without leaks after 212 checks. A cold shader include
on a resource worker had reproduced the client leak in isolation. Startup
now loads shader sources on the main thread. The headless renderer also
needed serialized mesh and material creation. Rendered prefetch still allows
four requests. The existing general_world.png export warning is separate.
Earlier failed reports retain their original results.

In **Esc → Graphics**, the setting **Limit to 15 FPS when the game is in the
background** defaults off. Enabling it reduces redraws during multiplayer
without reducing simulation or loading updates. The [movement tests](../issues/multiplayer-movement-presentation/README.md)
still miss sustained 60 FPS. Opening a local save and joining a running host
have different clocks. The measurements below cover earlier saved-world work.

## Reported saved-world slowdown — 2026-12-11

Status: investigating, no optimization or speedup qualified. The maintainer
reports roughly 90 seconds to open a world versus roughly 40 seconds previously.
The normal Steam-launched process 1228 log records `World loaded` at 28,344 ms and
`Nearby terrain is ready` at 103,489 ms: a 75,145 ms gap after the load message.
These are process-relative timestamps, not a measured click-to-control duration.
The current personal world is Wild_Forest. The older 36.51/43.36-second warm/cold
records below used StartupBench_32ab05dbedc345b0 and are not matched baselines.

Read-only inspection verifies the current prepared object catalog and all 127
recorded inputs: key `e7d20aaac78cd7b63f7fca67b2e008e5f5637634f1d8e165d35fa5a90b89027c`,
6,669,202-byte artifact `d4d69087922cbba85ae4f4fc67f41ca6ddbd7ae1ccd22bba2588cae6680b9d7b`.
This establishes fingerprint validity, not that every runtime load uses it.

The existing controller applies its 15-FPS background cap during loading, while
terrain/model/water publication has frame-driven stages. Focus-dependent loading
throughput is a candidate to measure, not an attributed cause of this user's run.
The normal local-world readiness scope (including whole-world object visuals and
water) remains largely the same as M06; the public-session branch is separate.
Existing native workers, binary records and derived caches are already present.

Read-only attribution completed after both user games exited. The ordinary scene
loader opened Wild_Forest with isolated userdata, a cold private 64 MiB terrain
cache and no world/source copy. First readiness was **42.592 seconds**, with the
observed frame cap at60 throughout. Resource loading took7.437s, scene `_ready`
12.757s (including terrain attachment5.247s), then observed loading phases
included landscape coverage13.110s, nearby terrain/collision4.492s and world-wide
object visuals3.249s. These are nested/phase timings, not independent values to
sum indiscriminately. The prepared object bake reports110 hits and0 misses;
the private terrain cache reports0 hits and1695 misses.

[Receipt](../reports/coop_gameplay/s06_loading_attribution/20261211T152901Z/run.json):
functional check passes, with original saves and working changes hash-verified
unchanged. Strict verification remains failed on the existing image-import warning
for `general_world.png` and one ObjectDB exit leak; neither was fixed here.
This isolated read-only readiness result omits the normal mutable save/arrival
path and is not a matched before/after, two-instance, click-to-control or speedup
claim. It does not explain the maintainer's reported90s by itself.

The first launch was refused by the normal scratch budget. The completed failed
far-run scratch was then losslessly cold-retained using its existing receipt and
verification lifecycle; its original failure/report remains intact at
`reports/coop_gameplay/s06_streamed_water_far/20261211T133310Z/scratch.archive.link.json`.
The first actual trace,152658, stopped at its65MiB output forecast because isolated
Vulkan pipeline caching added roughly20MiB beyond the terrain cache. Its failure
and unchanged-save/work guards remain recorded. The repeated driver declared
96MiB scratch through normal admission (64MiB terrain plus pipeline/headroom),
used94,352,677 bytes, and left all shared quota limits unchanged. Reports remain
bounded to512KiB; there are two ready attempts. Keep at most two, then apply
verified receipt-owned cold retention after exit. No personal save is disposable.

Next: matched focused/unfocused and cold/warm controls, then optimize the measured
dominant work. The separate multiplayer clock probe proves burst scheduling at
15FPS, not its contribution to this loading report. Preserve full readiness and
measure actual control/entry timing before claiming a correction. Unrelated M07
failures remain recorded.

## Prepared object catalog — 2026-12-02

The object render bake reuses the existing native surface merge and Godot LOD
compiler. A content-addressed compressed native Resource contains prepared meshes,
material definitions and CPU texture-array layers. Runtime recreates texture RIDs;
ordinary saved-world registration skips editable-source mesh uploads and live
merge/LOD preparation. All editable definitions remain authoritative and versioned.
No canonical save format or world contents change.

Identity covers ordered model paths, transitive resources, importer settings and
their declared runtime payloads, pack manifests, engine version, native debug/release
libraries and compiler scripts. Timestamp-only touches reuse the artifact. Missing,
corrupt or incompatible data falls back to existing live preparation. Source
projects check the complete fingerprint; packaged catalogs verify certified payload,
schema, engine and available linked-library identities.

The enabled vegetation EditorPlugin hosts a debounced service. Resource saves,
filesystem changes and reimports schedule a separate headless compiler; inspector
geometry/material edits invalidate live preparation. Compiler ownership is exclusive,
private source loading preserves unsaved editor resources, and publication rechecks
inputs before atomically switching the receipt. Current and previous verified
receipt-owned artifacts remain ready; older regenerable outputs retire within that
ownership boundary. Generated catalogs are ignored by Git and editor imports under
`addons/structures/derived_render/`; fresh checkouts rebuild automatically.

Normal `tools/run.py` and `tools/export_pack.py` refresh the startup dependency index
and ensure the object bake. Export preparation then checks freshness again. Direct
editor exports reject stale/missing data; the hook injects exactly the selected
binary and receipt, excludes other generated outputs, and rechecks frozen inputs
and artifact bytes at export end. The sources and existing license notices remain
available; see the generated directory's provenance README.

### Bake and authoring checks

- Exact geometry, LODs, bounds, metadata, generated shader/texture bytes, zero live
  LOD preparation on admission, corruption/key rejection, importer payload closure
  and unsaved inspector invalidation pass all **14 assertions / 110 meshes** at
  `reports/checks/20261202T115957466888Z/run.json` (6,669,203-byte artifact).
- A minimal source-free PCK loads all **110 nonempty meshes** without editable
  models or native compiler at `reports/checks/20261202T120127848354Z/run.json`.
  This is catalog delivery proof, not an installed full-world export qualification.
- The real enabled editor rebuilds after both authored metadata and an actual
  embedded texture RGB-byte change. Timestamp-only reuse, stale/fresh CLI gates
  and exact source restoration pass at
  `reports/render_bake_refresh/20261202T115743916737Z/run.json`.
- Rejected GPU-array serialization, process-specific material-handle comparison,
  compiler cleanup and broken bundle external indexes remain in the check receipts
  `20261202T103246625064Z`, `103712752652Z`, `103958755028Z`, `105155600132Z`,
  `110413620962Z`, `110426286934Z`, `111053428785Z` and `111408746438Z`.
  Final serialization uses native deep duplication and ordinary compressed save.

### Full saved-world cold and warm measurements

The existing furnished fixture `StartupBench_32ab05dbedc345b0` is loaded read-only
through the normal saved-world browser, map/data readiness and player-control gates.
Entry presentation, collision, terrain, furniture and ordinary world content remain
enabled. Each trial uses a fresh source-engine process at 1920×1080 with isolated
rendering. Cold means an absent task-owned terrain cache; warm reuses that same
**64 MiB** bounded cache. OS/driver and certified world-map caches are not flushed.
This is not a reboot-cold, whole-landscape, new Generate or installed-export trial.

| Preparation | Cache | First ready | Map/data complete | Player control | Receipt under `reports/world_loading_bake/` |
| --- | --- | ---: | ---: | ---: | --- |
| Original live compiler | Cold | 44.37 s | 44.59 s | **52.40 s** | `20261202T121259033329Z/run.json` |
| Prepared catalog | Cold | 35.34 s | 35.54 s | **43.36 s** | `20261202T120748426052Z/run.json` |
| Prepared catalog | Warm | 28.50 s | 28.71 s | **36.51 s** | `20261202T121116794116Z/run.json` |

All three have identical source/native identity
`e415c3ca5305b724bf3b0ec55d281c9c426df1e1ff498047d959c4a8a89526c6`
and unchanged 2,795-file fixture identity
`9284432d7536dc5ef603256333bad451c1bae569bf2e86139f6be86ea4f9e729`.
Their driver hashes match and the 0.5-second process observer saw no competing
Godot/TerraForest process. The live path performs 109 LOD calls and 441 surface
reads; the baked path has 110 hits, zero LOD calls and zero surface reads. Peak
process private commit is approximately 4.14 GiB, above the provisional warning
threshold but below the unchanged hard limit.

In this single matched cold comparison, player-control latency is **9.04 s / 17.3%
lower**. The baked warm observation is 6.85 s lower than its cold partner. There is
no qualified original warm baseline, so no warm speedup or statistical/universal
claim follows. Existing cache-accounting diagnostics can keep warm cache writes
read-only; these are bounded-test-cache observations, not the production 512 MiB
cache envelope. Post-timing cold JPEGs were inspected: the furnished room's visible
geometry/materials agree, while streaming tree/cell counts differ. Exact compiler
checks, rather than those small captures, establish mesh/texture equivalence.

All three complete functional readiness/control and preserve source/fixture hashes,
but **strict results remain failed** because each emits the inherited single
ObjectDB instance shutdown-leak warning. Performance evidence does not close that
cleanup issue, full export qualification, normal UI visual review, stable-61-FPS,
world-quality acceptance or the sub-30-second cold Generate-to-control requirement.

Affected comparisons are preserved: `20261202T112316144123Z` and
`114121099330Z` include competing processes; `113057755502Z` changes sources.
The original-path warm continuation at `121628731590Z` is excluded because source
identity changed during admission/preparation after its initial continuation check.
The launcher now rechecks that relationship after preparation and while waiting.
A fresh original pair was refused by the report-storage budget before engine launch;
no limit was raised. Resume a matched original warm baseline when unchanged inputs
and normally admitted output headroom are available. Timing and clean exit remain
separate results.

Completed verbose logs and original receipt formatting are verified cold-retained
in `reports/render_bake_retention_20261202.json` (641,079 ready bytes reclaimed).
No save or regression evidence was discarded. `tools/measure_world_loading.py`
records input/fixture hashes, renderer isolation, explicit cold/warm cache ownership
and rejection reasons; failed receipts remain visible.

## Earlier forest preparation experiment — 2026-12-02

An opt-in `terraforest/early_forest_preparation` setting / session argument
`--early-forest-preparation` starts private forest CPU preparation at cooperative
scene startup. File reads, mesh buffer decoding and image/mipmap preparation can
overlap catalog registration, persistence wiring and UI preparation. GPU textures,
meshes and shaders are published on the owner thread at the original vegetation
attachment point. Every terrain/object/collision/readiness requirement remains.
The ordinary default retains late preparation until matched full-load evidence
supports adoption. There is one forest build and no new persistent cache, source
asset format, saved-world mutation or per-object generation loop.

A scene-owned preparation node joins its one worker before transferring private
assets once or discarding cancelled/failed work. It automatically drains at scene
exit. Metrics distinguish CPU/build time, overlap before the consumer, remaining
worker time after its request and owner publication. The late reference preserves
the original full worker build; the early candidate splits CPU decoding from GPU
publication. `--forest-schedule early|late` in `tools/measure_world_loading.py`
selects the variant. Warm continuation requires the same schedule, launcher,
benchmark driver, source identity, fixture and retained cache.

Final focused verification passes **15 assertions strictly** at
`reports/checks/20261202T125618556207Z/run.json`: real source and all five mesh
buffers/bounds match, material slots and texture-payload metadata agree, failed or
cancelled work cannot publish, and the actual scene-owned coordinator drains on
removal. The production world bridge compiles. The earlier 13-check pass is kept
at `20261202T124037513687Z`.

Rejected cancellation checks are retained. The initial whole-resource worker
hangs when a partially initialized scene exits (`20261202T124659304461Z`, 90-second
timeout). Splitting CPU decoding from GPU publication removes that hang and all
15 assertions finish, but directly freeing the partially initialized full-world
fixture leaves its unrelated preconstructed, not-yet-parented gameplay nodes
(`20261202T125247824485Z`, strict leak failure). The final strict fixture tests the
actual preparation owner without those orphan nodes. Full-world abrupt teardown
before initialization completes remains separate unfinished ownership work; verify
it through the normal host cancellation path before claiming universal cleanup.

### Matched full saved-world trials

All six trials below use the same source/native identity
`33fa1d2a1f9d38b5b12373f2b9c669acc8dc22eec4eee4562e9a883c89b37d9b`,
launcher `ea921cd3fc69d17de014e809a47b43314017e9b7e041c3df13b83adad4b61980`,
benchmark driver `8a728193a29211a6f52fe5cc0fee8610e22f076133a9c6c8410210c775feaddf`
and the unchanged 2,795-file fixture identity recorded above. Engine launch/exit
snapshots agree, no competing renderer is observed, and each measured run holds
the archive-writer lease. Every trial has 110 bake hits / zero live LOD calls and
passes functional map/data/readiness/control. Strict runs still fail the inherited
single ObjectDB shutdown leak. Peak private commit is 4.11–4.13 GiB, within the
hard limit and above the existing provisional warning threshold.

| Schedule | Cache | Resources before scene | Forest stage | Player control | Receipt under `reports/world_loading_bake/` |
| --- | --- | ---: | ---: | ---: | --- |
| Early CPU / owner publication | Cold | 6.129 s | 177 ms | 41.375 s | `20261202T132151386221Z/run.json` |
| Early CPU / owner publication | Warm | 5.903 s | 125 ms | 36.534 s | same |
| Original late full worker | Cold | 8.644 s | 650 ms | 47.140 s | `20261202T133020020918Z/run.json` |
| Original late full worker | Warm | 7.168 s | 882 ms | 42.317 s | same |
| Early CPU / owner publication, repeat | Cold | 6.072 s | 221 ms | 43.827 s | `20261202T134138821364Z/run.json` |
| Early CPU / owner publication, repeat | Warm | 6.881 s | 177 ms | 40.212 s | same |

Across the early runs, 340–612 ms of CPU preparation finishes before its consumer;
remaining worker wait is zero. Owner publication takes 124–220 ms. This establishes
safe overlap and a shorter forest stage (125–221 ms versus 650–882 ms). The larger
total-time differences include variation in resource loading **before the
intervention starts**. Repeating early preparation yields 43.827 / 40.212 s rather
than 41.375 / 36.534 s; an attributable or repeatable total speedup is unqualified.
The default therefore remains late. Before adoption, require comparable repeated
preloading and complete-readiness/control evidence, plus loading-frame cadence and
bounded publication: GPU creation still occupies one 124–220 ms owner call. Do not
equate shorter stage duration with smooth loading frames. A future improvement can
stage owner publication or load precompiled immutable forest resources through the
normal threaded resource pipeline, while retaining automatic authoring freshness
and cancellation checks. No new bake is implied by this experiment.

Cold/warm retains the same bounded 64 MiB cache and scope described above, with
OS/driver/world-map caches unflushed and ordinary entry enabled. No content,
collision, coverage or readiness gate is reduced. All six observations have stable
launch/exit and post-retention source identities, identical fixture and launcher,
archive-I/O exclusion and no competing renderer observed. This is a bounded
engineering experiment, not statistical performance or world-quality acceptance.

Post-timing cold JPEGs were inspected: the furnished room's visible geometry and
materials agree; streaming tree/cell counts differ. These room captures do not
qualify forest appearance, whole-world design or stable FPS. Buffer equivalence
comes from the focused original-build comparison.

Prior references `20261202T124247231876Z` and `125930123017Z` retain their full
cold/warm observations on other source revisions. Trial `131107598502Z` hides
631.262 ms but is rejected for source drift during admission/preflight; its timing
is excluded. Future snapshots run immediately before process launch, after storage
and idle waits, and again at process exit. The first cold trial can adopt a newer
pre-launch source identity; its warm partner must retain that exact identity. An
input-recheck test proves a changed-input refusal launches no process.

The storage suite passes all six checks under the bundled Python runtime. Native
Python 3.15 exposes an existing test-mock incompatibility: `Path.rglob()` delegates
to the test's forbidden `Path.glob` mock. The accounting implementation is unchanged;
the loading-only report headroom selector is checked separately.

Godot editor import generated both new source UID sidecars with unchanged runtime
source identity; `reports/forest_startup_import/20261202/run.json` passes. It uses
one receipt-owned ready log set and reuses the sidecars instead of repeating import.

After archive admission refused verification at 11 KiB over its cap, the user
explicitly approved **+8 MiB reports and +8 MiB archive** on 2026-12-02. Reports
use process-local headroom only for the forest check/full loading experiment;
normal families keep the 4 GiB report cap. The shared archive cap is now
10 GiB + 440 MiB. All other storage and gameplay limits remain unchanged.

## Landscape reconstruction pipeline experiment — 2026-12-02

Normal startup reconstructs cold coverage roots with up to four native geometry
lanes. Set `terraforest/pipeline_landscape=false` to retain the batch reference;
`--pipeline-landscape` explicitly enables the pipeline. One immutable root snapshot pins authored
pages/blocks; each lane owns mutable geometry caches. The terrain authority shades
and encodes completed columns in their original order while remaining geometry
continues. Snapshot capture is capped at 256 edited pages / 8,192 blocks within a
256 m footprint; at most 16 columns are accepted, with 16 MiB geometry per column
and 128 MiB encoded output acceptance limits. Cancellation joins all submitted
lanes, checks the authority epoch/revision and discards stale output. Boundary
roots clip the snapshot to the existing playable extent.

Lighting stays on the authority because shadow rays leave the snapshot and probe
cache order affects exact output. The outer terrain queue, 2.5 ms scene publication
budget, collision policy, save format and authoring workflow are unchanged. Fully
cold roots use the pipeline; warm/mixed roots keep the established visibility/cache
path, and refused snapshots fall back to bounded four-column batches. This is CPU
pipelining, not GPU compute reconstruction.

All 70 focused assertions pass strictly at
`reports/checks/20261202T165729195269Z/run.json`, including the normal default and
the batch-reference opt-out. The earlier 68-check run is retained at
`reports/checks/20261202T143300301925Z/run.json`: twelve edited-field combinations
cover generators 19/36/38, two seeds, both coarse steps and both world boundaries.
Complete encoded mesh bytes match the existing four-column path, including
geometry, materials, lighting and collision; authored snapshots are unchanged.
Four geometry workers and 380,202 us of actual shading/geometry overlap are
recorded. Invalid/duplicate/oversized requests, stale epochs, mid-flight cancellation
and subsequent reuse pass. The initial prototype rejected the clipped far boundary;
its failed 18-assertion run `20261202T142954051870Z` is preserved. Debug and release
native builds use the pinned existing SDK; no new dependencies are introduced.

### Measurement isolation and retention

The loading launcher reserves profiling and archive ownership across cold/warm;
nested executions borrow both reservations. Canonical native builds and their API
capture use the same profiling gate. Archive ownership is acquired after profiling,
released on refusal/exception, and held through process exit. Source drift refuses
launch through the normal failed-trial/cache-retention lifecycle. Half-second
process snapshots reject competing engines and native compilers.

Launch/monitor helpers are imported before queuing and their fingerprints remain
bound to that controller. Later on-disk Python edits are recorded separately;
they do not alter already loaded modules. Authored/runtime resource and DLL hashes
are still checked at actual launch and exit. A shared-controller comparison keeps
one reservation across both schedules and launches four fresh game processes.

Shared archive admission counts sibling/nested recovery data and in-category
manifest bytes, refreshing usage when an archive begins after writer wait. Cached
directory-entry metadata avoids a filesystem query per chunk. Private-store quotas,
storage caps and all retained content stay intact. Interrupted captures and the
initial accounting/guard failures remain available. The focused launcher, native
build exclusion and archive regression suites cover these paths.

### Full saved-world comparison and default

One matched shared-controller comparison uses the same source, fixture, baked
render catalog, late forest schedule, readiness, entry and publication policy.
Each schedule launches a fresh cold process and a fresh warm process against its
own bounded 64 MiB terrain mesh cache; OS and GPU driver caches are not flushed.
"Cold" therefore means empty terrain mesh cache, not a post-reboot machine.

| Complete source-world load | Four-column batches | Pipeline |
| --- | ---: | ---: |
| Cold, through player control | 42.961 s | 38.997 s |
| Warm, through player control | 36.723 s | 36.023 s |
| Cold landscape coverage | 13.949 s | 10.553 s |

The pipeline records four active geometry lanes and 1.433 s of actual overlap
between geometry and ordered lighting. Cold total improves by 9.2% and cold
coverage by 24.3% in this comparison. Warm improves by 1.9%. Cached/mixed roots keep
the established cache path; a warm process can still reconstruct evicted roots.
Cache-write timing also varies; these samples do not establish a universal gain.
All four loads pass functional, fixture, source and interference gates. Strict
full-load checks still fail the inherited single ObjectDB instance leak at exit.
Room captures were inspected for geometry/material agreement; differing daylight
and streaming counts prevent pixel equivalence or world-quality acceptance.

The shared source is
`4c17b414dd16ce3ca3aadb4d6676b6e03b77b0425838bbbcfdcfa6850d2dd3b3`;
fixture `StartupBench_32ab05dbedc345b0` hashes to
`9284432d7536dc5ef603256333bad451c1bae569bf2e86139f6be86ea4f9e729`.
The exact comparison launcher and both receipts are recorded in
`reports/landscape_pipeline_comparison.json`; batch receipt
`reports/world_loading_bake/20261202T164513976742Z/run.json`, pipeline receipt
`reports/world_loading_bake/20261202T165041880775Z/run.json`.

Normal startup now enables the bounded pipeline. A second matched comparison runs
the production default first, followed by the batch reference, with the same
reservations and unchanged inputs across all four loads:

| Complete source-world load, reverse order | Four-column batches | Normal default |
| --- | ---: | ---: |
| Cold, through player control | 41.128 s | 37.042 s |
| Warm, through player control | 36.313 s | 35.607 s |
| Cold landscape coverage | 11.916 s | 10.978 s |

Cold total improves by 9.9%; coverage improves by 7.9% in this repeat. Other stage
costs vary, including resource preparation and final readiness, so the complete
gain cannot all be attributed to geometry. The 64 coarse roots record 59 pipeline
roots, four active workers, 1.356 s of shading/geometry overlap and 10.064 s of
summed worker wall time versus 11.124 s for batches. Both cold runs have zero
geometry cache hits. With the deliberately bounded cache, warm runs have zero
root geometry hits for the pipeline and six for batches; this is a retained-cache
repeat, not proof of an entirely cached world. All four functional, source,
fixture, render-bake and interference gates pass; all four strict checks still
fail only the inherited one-instance ObjectDB exit warning. Each load uses all
110 prepared object meshes without a bake miss.

The shared repeat source is
`f82ed176d1c8067537807612cc45e5ae49aa421c993e1a456582613fbef8cb40`.
The exact reverse-order launcher, analysis and final verification are recorded in
`reports/landscape_pipeline_comparison_default.json`; default receipt
`reports/world_loading_bake/20261202T174207251525Z/run.json`, batch receipt
`reports/world_loading_bake/20261202T174640965471Z/run.json`. Source-drift attempts
at `20261202T171116765716Z`, `20261202T172418897528Z` and
`20261202T173826236866Z` remain retained and excluded from comparisons.
The final Python regression run completes 68 tests with one skip and no failures;
canonical terrain debug/release build freshness checks both pass.

`tools/measure_world_loading.py --landscape-schedule batches|pipeline` explicitly
disables the pipeline for the reference and clears that override for the default.
A bounded 96-root profile records worker cost, cache hits, snapshot/wait/shade/encode
costs, actual worker peak and actual shading/geometry overlap. No world-quality,
GPU, installed-export, new-generation or frame-cadence acceptance follows from
these checks; broader partial-world teardown ownership remains open.

## GPU reconstruction and additional startup overlap — 2026-12-02

The experimental `terraforest/gpu_landscape` setting / `--gpu-landscape` reconstructs
density-cell representatives on a local RenderingDevice. CPU lanes capture the
ordinary quantized authored/procedural density samples and exact double-precision
face decisions. The GLSL kernel finds crossing-edge components, reconstructs and
refines positions, and calculates normals. Native connectivity, simplification,
block geometry, ordered lighting, collision and scene publication retain their
existing owners. This is vertex reconstruction on the GPU, not an all-GPU terrain
authority or a change to the saved density field.

One dedicated device thread serves at most four waiting geometry lanes. Buffers
are reused, and already-queued columns can share one dispatch without an extra
collection delay. This transport refinement awaits its final-source rerun. A batch
contains at most 65,536 cells: 4 MiB input and 9 MiB output. The device is reused
between roots and destroyed on its owning thread; all submitted work completes
before private input/output storage is released. Missing devices, failed dispatch
or invalid output fall back to scalar reconstruction. Failure counters include
validation refusals. Epoch/revision barriers still discard cancelled/stale roots.
GPU geometry has its own cache namespace, and the existing binary/codec fingerprint
automatically invalidates it when the embedded shader/native build changes.

The first shader compile failed on a reserved identifier; its receipt is
`reports/checks/20261202T183443819029Z/run.json`. The next dispatch preserved all
topology but exceeded the initial 2 micrometre position bound (2.448 micrometres),
retained at `20261202T183723251894Z`. Correcting reciprocal/square-root rounding
with an explicit FMA residual preserves the existing scalar operation order.
`20261202T183927529367Z` then passes all four GPU checks across 2,032 cells and
2,740 reconstructed representatives with exact positions, normals and masks.
`20261202T184016099596Z` passes 82 complete-root checks: all 192 encoded packets
match byte for byte, including geometry, materials, lighting and collision.
Final-source fallback-accounting/compatibility checks and full-load measurements
remain in progress; these earlier receipts are not replaced.

The separate `terraforest/parallel_startup` setting / `--parallel-world-startup`
allows Godot-managed subthreads for heavy GLB/RES decoding inside the existing
four-request window. Once resources are ready, the persistent session starts
private forest CPU preparation before scene construction. Its sole consumer takes
the running job without cancelling it during synchronous same-tree reparenting;
GPU publication stays at the original forest initialization stage. Failed launch,
abandoned scene, ordinary scene exit and unclaimed-job cancellation join the
worker. The 19-check forest result at `20261202T184100480222Z` passes its engine
checks, while post-check maintenance was refused by the normal report cap; that
retention remains explicitly pending. The launcher now records that refusal in
its receipt instead of losing the completed engine result.

Checkpoint update, 2026-12-03: admission is available under the existing limits.
The earlier report/archive refusals remain historical evidence. No quota increase
was applied; the pending additional 32 MiB request is not needed for this source
checkpoint. `reports/loading_checkpoint/20261203T115111Z/run.json` records its
256 KiB report / 1 MiB temporary-work admission and preservation checks.
Both canonical terrain DLLs match current source/build fingerprints. The focused
Python suite passes 70 tests, with one skipped. The exact compiler input identity
still matches the prior native-Godot compilation of all 1,813 managed scripts at
`reports/project_script_compilation/13cf3b2b11cf107ccec5c5852b750c1f982f661fbc8512ef0e5bccbb73bfe369/run.json`.
No Godot compiler process or gameplay test body was run to reuse that compilation proof.

This is an explicitly unqualified GPU/startup experiment checkpoint. The earlier
GPU receipts predate buffer reuse, combined dispatches and validation-failure
accounting. Required next gates: rerun GPU cell/root, headless fallback, CPU
reference and forest ownership checks against the final binaries, then measure
all four CPU/GPU and serial/overlapped startup combinations through player control
under matched source/cache/isolation conditions. No new full-load timing or GPU
speedup is claimed.

`reports/gpu_loading_receipt_compaction.json` journals 2,376,917 bytes recovered
from receipt whitespace and another 3,795,466 bytes from older duplicate results
and archived bulk telemetry. Exact originals are verified in the manifests under
`reports/retained_artifacts/manifests/loading_receipt_whitespace_20261202.json` and
`loading_result_bulk_20261202.json`; status, diagnostics, complete loading totals,
source/fixture identities and the latest two comparisons remain ready. Original
images, pins and saved worlds are intact. The scalar-metadata resume failure and
subsequent admission refusal are recorded in the existing bounded journal.
The final Python run completes 70 tests, with one skipped and no failures.

Both new settings remain off by default and experimental pending a matching CPU/GPU and
serial/overlapped startup comparison through map readiness and player control.
`tools/measure_world_loading.py --landscape-schedule batches|pipeline|gpu
--startup-schedule serial|overlap` binds both settings to cold/warm continuation
identity. Transfer, synchronization and device creation are part of complete load
time; local-device counters are CPU wall clocks, not GPU timestamp queries.
The [Godot compute documentation](https://docs.godotengine.org/en/stable/tutorials/shaders/compute_shaders.html)
and [RenderingDevice API](https://docs.godotengine.org/en/stable/classes/class_renderingdevice.html)
describe the local-device and submit/sync boundary used here. No new dependency,
shader import, source copy, saved world or export is introduced.

## Forest ownership handoff checkpoint - 2026-12-03

The session can transfer one running private forest preparation to the world
without cancelling it during synchronous reparenting. Ordinary removal, session
exit and startup failure still cancel and join unclaimed work. The world retains
its existing preparation fallback when no session-owned job is available.

This checkpoint includes ownership helpers, the four-line world consumer and
the 19-check forest regression. Engine exit was zero with 19 checks and no
failures in `reports/checks/20261202T184100480222Z/run.json`; subsequent
report-retention admission failed, so the wrapper invocation was not a clean
end-to-end pass. The checked test source hash still matches. No GPU code, native
binaries, resource-decoding opt-in or earlier scheduling activation is included
in this checkpoint. Full cold/warm timing and those experimental paths remain
unverified and off by default; resume after admitted storage and an idle runtime
window. This is ownership verification, not a measured loading improvement.

## Operation clock

Generate, verification, publication, resource loading, scene initialization and
the existing playable-world readiness gate form one operation. Last World also
starts its operation before looking up the slot. Same-process presentation
handoffs share one `loading_timer.gd` object, including its monotonic origin,
elapsed carry and bounded recent rate samples. Changing panel or stage must not
reset the clock or restart ETA estimation. A later reload/destination after
readiness starts a new operation; repeated initialization while already loading
continues that operation. ETA may change with throughput, and a real stall still
withdraws an unsupported estimate. It is not a guaranteed countdown.

The legacy external CLI path carries elapsed through `--loading-started-ms`;
monotonic samples are process-local and are not comparable across processes.
The player path uses the persistent host in one process. Completion remains the
existing loading-readiness gate, not the end of the optional entry presentation;
performance measurements must separately retain Generate-to-control, as required
by [COLD_GENERATION_REUSE.md](COLD_GENERATION_REUSE.md).

UI authors inherit `loading_panel.gd` or its themed adapter. A replacement must
provide `timer` and `continue_timing(previous, baseline)` along with the existing
panel API. Registry validation rejects missing handoff support before activation.
No author supplies per-stage stopwatch or ETA code.

## Scheduling boundaries

| Work | Current overlap / dependency |
| --- | --- |
| Authored presentation asset I/O and building-input I/O | Tested early overlap, rejected as the default after a slower matched trial. `--early-resource-overlap` on the generation task is diagnostic only. The experiment reserves two slots for each branch within the existing combined four-request limit; cancellation/failure drains submitted handles. |
| Native planning and presentation asset I/O | Already overlap. After authoring preparation, the presentation branch may use the four slots while the worker plans. It excludes scripts and planner-owned prefab resources. |
| Native planning and object render preparation | Already overlap through cooperative owner-thread preparation of retained read-only sources. Worker code must not mutate render caches or RIDs. |
| Forest CPU preparation and scene setup | Opt-in private CPU decoding starts at cooperative scene startup; GPU resources publish at the original consumer. The original late full-worker default remains pending comparable end-to-end and loading-cadence qualification. |
| Terrain, objects and landscape readiness | Existing runtime jobs overlap where their data is available. Readiness counters describe concurrent work; do not sum overlapping durations into an alternative total. |
| Final terrain edits, support validation and object placement | Ordered by captured terrain revision and contact dependencies. Running against unfinished terrain would change results or force retries. Parallel native computation requires immutable snapshots and deterministic publication order. |
| Durable save, verification and publication | Keep the dependency chain. Publish only verified saved data. Sharing a mutable owner lock between workers does not improve throughput. |

The early I/O overlap removes a scheduling wait but competes for authoring slots.
It remains off by default. Compare complete Generate-to-control and ordinary
saved-world loads on identical content/native inputs, with cold/warm caches and
memory recorded. Do not reduce coverage, collision, content or entry behavior to
improve the number. Coordinate measured runs with other chats using the checkout.

## Existing reuse and next candidates

| Data | Present behavior | Next requirement |
| --- | --- | --- |
| Placement plan | Versioned checksummed binary cache; recipe/seed/generator, native-library identities and authored prefab fingerprints participate in the ordinary custom-plan key. | Retain exact equivalence and corruption recovery. Audit script/compiler identity coverage before extending reuse; a manual version bump alone must not become the author's invalidation workflow. |
| Authored art and rigs | Export already runs block, first-person, vehicle, debris and zombie bakes plus automatic item-icon freshness. Startup dependency index has an export freshness gate. | Unify added bakes under automatic import/save and pre-export freshness, including package install/enable/disable and transitive dependencies. Preserve editable sources and provenance. |
| Object render meshes / LODs | Delivered content-addressed prepared catalog with automatic editor/launch/export freshness; see the measured scope above. | Broaden installed-export and new-generation qualification; obtain a matching original warm baseline and resolve the inherited shutdown leak. |
| Terrain meshes and landscape probes | Bounded checkpoint/signature-validated generation mesh handoff exists. Prior integrated evidence still rebuilt substantial first-play landscape work. | First identify misses by region, LOD, focus and final terrain identity. Reuse matching native results; never widen signatures to make a stale result appear valid. Include water, exclusion/harvest changes where they affect the result. |
| Vegetation render definitions | Built during startup; a worker already prepares forest assets. | Candidate for immutable shared/baked definitions with source/compiler/native keys. Keep seed-specific placement, terrain revisions and mutable harvest state separate. |

The object catalog is delivered within the measured scope above; the other new
reuse proposals remain candidates. Repeated landscape work and the complete
sub-30-second cold Generate-to-control requirement
remain open under [COLD_GENERATION_REUSE.md](COLD_GENERATION_REUSE.md).

## Automatic authoring and delivery contract

New derived content must have all of the following before admission:

1. Authored source remains authoritative and editable. Hash the transitive source
   content, package versions, settings and compiler/native schema; timestamp-only
   changes must not invalidate identical content. Source, recipe, geometry,
   material, dependency removal and tool changes must invalidate affected output.
2. The normal authoring save/import path schedules bounded native preparation
   automatically. Keep the prior complete artifact while rebuilding; cancel or
   reject a result for a superseded source revision. No manual bake step or
   per-asset code change is required from content authors.
3. Use explicit versioned binary records, checksums and atomic replacement.
   Missing/corrupt/incompatible derived data rebuilds from source in development.
   Runtime must use an allowed bounded fallback or report the unavailable asset;
   it must not silently display stale content. Never migrate player saves merely
   because a cache changed.
4. Pre-export/package preparation ensures freshness and includes every required
   artifact and dependency. A verification gate rejects stale or missing output.
   Fresh-process installed-package tests cover edits, removal/reinstall, and
   source-free runtime use. Optional sources need not be shipped to decode a bake.
5. Account for memory, disk, request count, rebuild latency and cancellation.
   Keep developer artifacts under storage admission and receipt-owned retention.
   Compare cold build, warm reuse, changed-input rebuild, corruption recovery and
   exact runtime results against the source path, then measure end-to-end benefit.

## Verification record

2026-12-02: deterministic clocks and real panel handoffs pass strictly in
`reports/checks/20261202T095752795796Z/run.json`. The original restricted-process
run passed assertions but failed the engine certificate-store diagnostic;
`20261202T095619173745Z` retains that failure. The first attempt's generic output
forecast was refused by storage admission (`20261202T095428785153Z`); the narrow
in-memory forecast now declares 512 KiB reports and zero worlds without increasing
any limit. The resource-overlap/cancellation check passes all seven assertions at
`20261202T095836855206Z/run.json`: 84 presentation resources completed during
authoring, combined peak four requests. This proves overlap, not total speedup.

Matched fresh-process input trials load the same 114 authoring inputs and 84
presentation resources, with identical retained source-path digest
`b55d9f6a2da8e36bf60beadc356d300f68b291d3550d11b1f953eeea57339578`:

| Schedule | Authoring ready | All inputs ready | Evidence |
| --- | ---: | ---: | --- |
| Original: authoring first, presentation alongside planning | 2,023 ms | 2,673 ms | `20261202T100839458588Z/run.json` |
| Experimental early overlap, same four slots | 2,995 ms | 2,995 ms | `20261202T101023956020Z/run.json` |

Both trials pass strictly. This single pair is a scheduling microbenchmark,
not a statistical end-to-end benchmark or a post-reboot cold-cache result.
It provides no case for enabling the experiment: total input preparation is
322 ms slower, and the authoring dependency delaying planning is 972 ms slower.
The ordinary route retains its original schedule; the experiment remains
available for a better future scheduler and full-workflow measurements.

Final-source overlap/cancellation and production generation-bridge compilation
pass all eight checks at `20261202T101658313356Z/run.json`. Log archival may defer
while the shared archive writer is busy; the runner records the pending lifecycle
in its receipt and retries through normal capture maintenance.

Final-source timer checks, including validation of all five bundled loading
adapters, pass strictly at `20261202T100617379643Z/run.json`. Actual Last World
cover -> world startup -> readiness -> subsequent destination assertions pass
strictly at `20261202T100333627531Z/run.json`; its native-library hashes remain
current. The preceding actual-world run `20261202T100111364998Z` passed functional
assertions but reproduced the intermittent ObjectDB shutdown leak and remains a
strict failure. A clean rerun does not establish a universal leak fix.

End-to-end performance qualification and rendered handoff review remain open.
Visual layout and player world-quality acceptance are not implied by these
engineering checks.

Installed/export qualification was not performed. The startup dependency index
freshness check is stale in the combined working checkout; this change adds no
runtime dependency edges. Refresh and verify that generated index with the
owning source changes before an export. Preserve the existing export gate.


Background-policy repair evidence (2026-12-11, uncommitted): the same read-only
Wild_Forest save reached full readiness in101.220s with the old15Hz update cap and
55.605s with60Hz updates /15Hz redraws. Both private-cache runs preserve all
personal saves and existing changes. This is one controlled pair, not universal
40s loading or normal mutable-entry acceptance. Existing image-import and shutdown
leak warnings remain. See receipts`reports/coop_gameplay/s06_loading_attribution/20261211T161750Z/run.json`
and`20261211T162058Z/run.json`. Earlier161254/161515 controls did not hold the15Hz
policy and are excluded, with their exact evidence retained.

Output-control limitation for the161750 baseline: the final receipt duplicated
its raw result and exceeded the512KiB report forecast after the live guard had
finished. Exact evidence was preserved/cold-retained; functional readiness and
save guards passed, but this output-control failure is not counted as a pass.
The wrapper must check its final receipt size before another comparison. Normal
storage quotas remain unchanged. Current cold joined-world repeats also fail
before full private gameplay readiness; see the linked multiplayer issue. The
loading improvement does not close that gate.

## Shared template preparation — 2026-12-11

Cooperative scene startup now retains existing shared recipe resources while the18 prefab factories run, then releases those inputs. The existing bounded threaded resource loader is reused. Isolated original/retained comparison preserves every native cell/attachment output and measures total factory preparation4.380→2.077s, including1.642s preload (`reports/coop_gameplay/s06_prefab_probe/20261211T183311Z/run.json`).

In one dedicated-host/rendered-client comparison, the formerly grouped23.067s terrain-attachment stage separates into81.679ms terrain attachment,2466.649ms template input load and409.775ms construction (`s05_dedicated_scene/20261211T184144Z`). This is one scoped comparison, not a five-pair whole-loading or30-second target qualification. That run completes197 functional assertions and owned Save; its known client exit leak remains. The later185124 startup and185325 pre-session Save failures remain recorded without a speculative repair.

Full1918-script compilation and16 current native signatures pass183940, with automatic API f3d72289 at that source checkpoint. Later transport/avatar changes require refreshed closure. All original saves are guarded. Earlier loading receipt details161750/162058 are exactly cold-retained with hashes and restoration manifests; their ready summaries preserve headline measurements and failures.
