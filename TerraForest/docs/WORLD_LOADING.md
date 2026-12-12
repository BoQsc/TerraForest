# World loading, concurrency and derived content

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

### Current delivery with grouped requests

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
