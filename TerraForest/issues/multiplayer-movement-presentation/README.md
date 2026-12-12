# Multiplayer movement pacing and player presentation

## Remote facing and visibility during edits

2026-12-12 · Fixed for the reproduced world update in `3144d9b7`.
Live two-player review remains open.

The host saw the other player blink or turn when clearing grass. The
[ground edit source](../../addons/addon_coop_gameplay/world_source.gd)
signals a change on capture and again on publication. Each notification
can advance the [session view](../../addons/addon_game_session/session_service.gd).
The host reset the remote player's look to zero while waiting for fresh
input. The client hid remote avatars when discarding old movement samples.

The [native player owner](../../addons/player_runtime/native/player_replica.cpp)
now clears movement and actions while preserving yaw and pitch. The client
discards all old samples and briefly holds the last visible pose. The
[presentation clock](../../addons/addon_game_session/player_bridge.gd)
keeps running so a missing update still expires after 12 ticks. A fresh
input acknowledgement remains necessary for actions.

The [baseline](../../reports/checks/20261212T173348362266Z/run.json)
failed four assertions after two successive edit notifications. The
[replication test](../../tests/player_replication.gd) then passed
[68 checks](../../reports/checks/20261212T173535689940Z/run.json).
[Resynchronization](../../reports/checks/20261212T173547742990Z/run.json),
[prediction](../../reports/checks/20261212T173555309880Z/run.json) and
[presentation](../../reports/checks/20261212T173606692544Z/run.json)
passed 11, 24 and 45 checks. Both Windows player libraries were rebuilt
and verified by signature. Runtime checks used debug.

These are transform and visibility assertions. No live images were captured.
On the next local join, have each player face away from the default direction,
clear grass in turn and watch the other avatar on both screens. Record the
build, any disappearance or turn, and the interval to the next motion update.
The test starts at the change notification, so live grass removal and player
visual approval remain open.

- Terrain and character setup work reduced. Stable 61 FPS remains open.
- [Terrain reuse and character entry](../../docs/WORLD_RENDERING_CONTRACT.md#terrain-reuse-and-character-entry) · Wild Forest averaged 58.53 FPS with the 60 FPS cap. Uncapped, 570 of 2,123 frames exceeded 16.39 ms. No matched FPS gain.

- Terrain visibility now rechecks installed surfaces after changes. Stable 61 FPS remains open.
- [Saved-world measurements and remaining work](../../docs/WORLD_RENDERING_CONTRACT.md#terrain-visibility-and-distant-buildings) · Wild Forest averaged 59.01 FPS in normal play. Uncapped, 538 of 2,178 frames exceeded 16.39 ms. No quality, shadow or distance changes.

- Structure readiness queries took 33% less time per call on the saved route. Stable 61 FPS remains open.
- [Structure collision results](../../docs/WORLD_RENDERING_CONTRACT.md#movement-and-structure-collision) · At the normal 60 FPS cap the run averaged 59.96 FPS, with 57.34 across its slowest 60 frames. Uncapped, 171 of 2,912 frames exceeded 16.39 ms. GPU clocks differed between tests.

- Performance lab ready for local movement checks. The lightweight route averaged 55.1 FPS and missed the 61 FPS target.
- [Open the performance lab guide](../../docs/WORLD_RENDERING_CONTRACT.md#performance-lab) · The slowest 60 frames averaged 44.0 FPS. Both diagnostic views returned to identical pixels, draw calls and primitive counts. The local host and client passed the 128 m route. Movement stalls remain.

- The player route did not reproduce the extra 549 ground-cover draws. Stable 61 FPS remains open.
- [Live ground cover and rendering checks](../../docs/WORLD_RENDERING_CONTRACT.md#ground-cover-during-physical-movement) · Preselected instances matched both views and saved 0.15–0.20 ms of GPU time under the 60 FPS cap. Combining distant groups changed pixels. No game change was accepted.

- Stable 61 FPS remains open. Per-object culling gained 6.46 then 0.31 FPS in the slowest window and changed the image. No default change.
- [Saved-world prop comparison](../../docs/WORLD_RENDERING_CONTRACT.md#per-object-culling-at-the-apartments) · The second run missed the repeatability target. A separate ground-cover prototype matched both views pixel for pixel but took longer. CPU affinity did not help.

- Shadow grouping rejected for normal play. The saved route averaged 63.11 FPS by default and 56.29 with grouping. Stable 61 FPS, impaired joins and two computers remain open.
- [Optional model shadows and movement checks](../../docs/WORLD_RENDERING_CONTRACT.md#optional-model-shadow-batches) · Both camera views matched pixel for pixel. The grouped option stays off by default. The unprofiled default averaged 63.11 FPS. Neither run held 61 FPS.

- The saved building route averaged 56.89 FPS with the 60 cap. The slowest 60 frames averaged 45.61. Uncapped, 732 of 1,847 frames missed 61 FPS. Impaired joins and two-computer validation remain open.
- [Landing, movement and shadow measurements](../../docs/WORLD_RENDERING_CONTRACT.md#running-and-landing-at-the-saved-building) · Three local changes preserve the existing distances and shadows. Protected files matched. Desktop free movement remains unverified.

- Wild_Forest reloaded in 26.63 and 27.27 s. During repeated sprints and jumps, the slowest 60 frames averaged 49.43 FPS before and 54.62 after. GPU clocks varied. Stable 61 FPS, impaired joins and two-computer validation remain open.
- [Saved building sprint and jump measurements](../../docs/WORLD_RENDERING_CONTRACT.md#sprinting-and-jumping-near-buildings) · Native building checks fell from 29.83 to 19.75 µs per call during movement. Worst frame rose from 34.97 to 40.86 ms. No quality or distance reductions.

- Inhabited island is the default for new worlds. Wild_Forest loaded in 26.0 and 27.0 s, down from 56.6 s. Stable 61 FPS, impaired joins and two-PC checks remain open.
- [Last World, spawn and building routes](../../docs/WORLD_RENDERING_CONTRACT.md#last-world-and-spawn-on-wild-forest) · Read-only session and map ready in 28.17 s. Steam click to control remains unverified. Spawn fell to 43.71 FPS over 60 consecutive frames. Original vegetation shaders restored after image mismatches.
- Earlier uncapped comparison on a different island · 61 FPS remains open. 143 of 9,076 frames exceeded 16.39 ms in three solo walks. 229 of 247 slow draws used over 30% more CPU cycles. Multiplayer and two PCs pending.
- Updated 2026-12-12. The loading, island default and earlier frame work is committed at f685c1ca. The admission and collision follow-up is pending.
- [CPU scheduling and GPU timings](../../docs/WORLD_RENDERING_CONTRACT.md#cpu-scheduling-and-rendering-waits) · The three ordinary repeats averaged 101.51, 102.65 and 98.22 FPS. Worst intervals were 24.286, 22.757 and 33.734 ms. No quality, draw distance or renderer changes. Both saved interaction repeats failed. Outdoor interactions completed above budget.
- [Terrain and town sign timings](../../docs/WORLD_RENDERING_CONTRACT.md#terrain-delivery-and-town-signs) · Three solo walks with profiling off averaged 101.19, 99.79 and 97.69 FPS. Worst frames took 26.093, 28.307 and 36.056 ms. All missed the 16.3934 ms limit. No multiplayer gain has been measured for these changes.
- [Measured character entry and frame intervals](../../docs/WORLD_RENDERING_CONTRACT.md#character-entry-and-frame-pacing) · With extra timing off, the worst gap on the return toward the other player went from 422.102 to 37.022 ms. Both completed walks failed addon placement afterwards. Another attempt lost the observer during transfer. Both failures remain open.
- [Measurements and regressions](../../docs/WORLD_LOADING.md#cold-regional-entry-after-the-grouped-transfer-checkpoint) separate local cold joins from warm restarts and impaired sessions. The previous severe test lost the observer 32.903 s after admission. The earlier 384 m route passed 351 functional checks. Its two moderately impaired clients joined in 47.204 and 43.770 s. The walk averaged 40.53 FPS with a 422.102 ms worst interval.
- Local results cover two empty-cache joins against a running host. Check the Internet join time, first input, 61 FPS under movement, severe link, image export warning and PC01–PC12 separately.
- User review: Maintainer reports poor connected-player feel, uneven remote movement and capsule avatars during local two-instance play. Not accepted.
- Symptom: Joining works within its tested scope, but movement/presentation does not yet feel like normal solo gameplay.

## Pre-repair findings

1. `demo/controller.gd` requests a 15 FPS cap when the application loses focus.
   `addons/presentation/fullscreen_policy.gd` applies it to `Engine.max_fps`.
   There is no active-session exception. Both session polling and native player
   simulation run through main-thread physics callbacks; counting 60 steps per
   second does not guarantee evenly spaced delivery.
2. The production shared-clock diagnostic at caps 60 / 15 / 60 measured maximum
   callback gaps of **17.750 / 66.675 / 17.748 ms**. At 15, 81 of 107 intervals
   were shorter than 1 ms: catch-up bursts, with 108 steps in 1.800 seconds.
   This proves the scheduling defect in isolation. It does not attribute every
   hitch in the maintainer's full-world session or measure its network RTT.
3. `addons/addon_game_session/player_bridge.gd::_make_avatar` looks for a
   `player.avatar` provider, then creates the colored capsule fallback. No
   provider implementation is installed. The capsule is unfinished presentation,
   not evidence of packet corruption or a failed character-asset download.
4. Native prediction and authority reuse `NativePlayerMovement`. Inputs use
   32-byte binary samples, up to three recent samples per packet; the session
   submits them at 60 physics Hz. Player state records are 104 bytes and are
   published at 20 Hz with spatial interest filtering. Motion and inputs use
   unreliable lanes; control and bulk transfer use separate reliable lanes.
5. This is not yet a minimum-traffic or smoothness qualification. Player records
   advance revision even at rest. Every applied state packet receives a reliable
   control acknowledgement. Local reconciliation restores corrected motion and
   replays history without a separate visual correction offset. Remote visuals
   use a fixed six-tick (100 ms) interpolation delay, with their presentation
   clock re-anchored on received local-player state. These require measurement
   under real arrival jitter; code inspection alone does not identify which
   dominates the reported experience.

Theoretical player-only traffic, excluding receipts and transport overhead:
three samples plus the 32-byte session header are 128 bytes × 60 = **7,680 B/s**
client-to-host. Two visible player records plus the header are 240 bytes × 20 =
**4,800 B/s** host-to-client. These are format/rate calculations, not a capture of
all gameplay, inventory, terrain, water, joining or ENet traffic. Do not describe
them as measured total bandwidth or proof of negligible CPU cost.

## Baseline verification

[Receipt](../../reports/coop_gameplay/s06_multiplayer_audit/20261211T151556Z/run.json):
53 existing native player-replication checks, 163 existing session-transport
checks, and 4 shared-clock diagnostic controls pass without engine diagnostics.
The existing synchronous trajectory control reports zero position/velocity
error; it does not reproduce real two-process scheduling. The clock diagnostic
is a headless single-process test of the actual world-context clock, not a
rendered multiplayer performance result. Its driver is retained with the receipt.

No saved world was opened; isolated userdata and all existing working changes
were preserved. No production networking/movement code, native binaries or
continuous telemetry were changed for this investigation. No completion commit.

## Candidate repairs and scoped verification

Uncommitted source now separates background redraws from live simulation, carries
small authoritative corrections in a decaying native visual residual, clips that
camera residual against world geometry, and slews the remote timeline instead of
rewinding on packet arrivals. Existing binary wire formats/rates are unchanged.
The default avatar reuses the admitted character, animations and held-item catalog;
explicit mod avatar providers still take priority. No skeleton packets or second
physical bodies were added. Local character defaults remain unchanged.

The rendered shared-clock receipt
`reports/coop_gameplay/s06_session_pacing/20261211T153748Z/run.json` passes11
controls plus53 native checks: max gap66.741ms before /18.318ms after; draws23/20
in1.5s. This is a focused clock result, not full-world CPU/GPU acceptance.

`reports/coop_gameplay/s06_player_presentation/20261211T160153Z/run.json` passes
22 presentation,53 native,22 unarmed and9 compilation controls. Standing/crouched
captures show the human holding the pickaxe; inspected, not user approved. Actual
capture size was1920x1080 despite the intended640x360 setup; the test now asserts
its viewport. Three placement assertions fail; the prior-source comparison below reproduces all three.
The temporary placement scene exceeded its48MiB scratch forecast; exact125,887,694
bytes were cold-retained with its failure receipt, without raising quotas. No
personal saved world was opened; one temporary generated scene was used. The
receipt's zero-world label does not mean zero temporary scene generation.

Latest focused closure:161 assertions pass in
`reports/coop_gameplay/s06_player_presentation/20261211T165851Z/run.json`, including
bounded replay completion, collision-safe visual camera offset, addon override,
native prediction/resync and unchanged local unarmed presentation. Latest pacing
repeat161154 passes71 assertions including minimized60Hz/zero redraws; max gap
66.718ms→17.181ms. Current prior/after human-source placement comparison160814
(the receipt is`reports/coop_gameplay/s06_placement_attribution/20261211T160814Z/run.json`)
has the same49 passes/3 failures and exact save/work preservation. Those failures
remain open, not fixed as part of this work.

## Actual-world integration gate

Cold host/client163058 failed before gameplay after a15s client main-thread gap.
Repeat164506 reached the actual joined scene and passed13 client assertions, then
failed private profile/inventory admission and connection continuity. The host
stopped after20 passes. Neither qualifies multiplayer feel or total bandwidth.
Both retained all11,732 protected files and exact source/working hashes. Receipts:
`reports/coop_gameplay/s05_hud_scene/20261211T163058Z/run.json` and
`reports/coop_gameplay/s05_hud_scene/20261211T164506Z/run.json`; raw evidence is
cold-recoverable through their archive manifests. Root-cause attribution remains
open. The client held-tool test now inspects the character's authored tool. No deadline
was extended. Repeat170508 passes207 functional assertions (37 host/170 client),
including real gathering, inventory, both held tools/action cues, paid building
and addon placement, and host Save. All11,732 guards and exact source/work hashes
pass. Strict verification still fails on the existing client ObjectDB exit leak.
The two earlier disconnects remain unattributed; the successful repeat does not
close intermittent cold-join reliability.

The remote character now explicitly uses the world render layer, including its
clothing and lazily created handgun. Local first-person visibility is preserved.
Focused captures below were inspected on2026-12-11; they show a human holding the
pickaxe, but cannot establish full-world smoothness or user approval.

Current-source closure passes1918 managed scripts, automatic API generation,
all16 native binary signatures and startup-index freshness. Receipt:
`reports/coop_gameplay/s06_presentation_closure/20261211T170156Z/run.json`.

Actual gameplay payloads over28.767s:262,699B sent /250,497B received (~8.92/8.50KiB/s),
836 received packets. These are endpoint totals including gameplay/control,
excluding ENet/IP overhead, not a per-lane or minimum-bandwidth qualification.
Native motion counted100 position corrections and1675 replayed steps, with a
2.659m maximum correction, zero rejected inputs and no resync request. Admission,
view transitions and normal locomotion still need separate attribution before
claiming solo-like feel. Each rendered process peaked near4.96GB private commit;
combined resource/frame cost remains unqualified. Source of these observations:
`reports/coop_gameplay/s05_hud_scene/20261211T170508Z/run.json` and`client.log`.

Actual host view, protected seed1703,1280x720 diagnostic camera, current candidate:
![Remote character during accepted gathering](../../reports/coop_gameplay/s05_hud_scene/20261211T172952Z/host.remote.jpg)
The character and accepted action posture are visible in the real world. The
side angle partly occludes the held tool; native identity/visibility assertions
also pass. This single frame cannot establish smooth movement or frame rate.

## Remaining / resume here

- Qualify the implemented scheduling correction. Compare actual host/client
  callback gaps, packet arrival gaps,
  CPU/GPU cost and frame times with each window focused in turn.
- Measure local correction distance/frequency, replay work, input backlog,
  interpolation underruns and per-lane byte/packet totals during the same short
  idle/walk/turn/stop/jump route. Use bounded diagnostic captures and existing
  counters; keep ordinary action logs discrete.
- Qualify the implemented remote character and held-item provider. Animation,
  crouch, facing and interest exit/re-entry need rendered inspection. No skeleton
  poses or meshes need continuous transmission.
- Reduce stationary traffic and receipt/replay overhead only with measured
  attribution and regression coverage for loss, stop-input recovery, views,
  reconnect and accepted gameplay actions. Do not remove input redundancy or
  correctness fences merely to make packet counts smaller.
- Re-run actual saved-island local and remote-computer checks, with saves guarded,
  before claiming normal multiplayer feel or final M07 acceptance. Existing
  severe-join, impaired-route and broader M07 gates remain open.

## Reproduce / images

Launch normally through the Steam-linked shortcut, host a world, and use the
Multiplayer tab's local-client action. Join with a fresh invitation, then switch
focus while walking, turning, stopping and jumping. Compare both views and repeat
with the peer on the second physical computer. Use a protected read-only fixture
for automated diagnosis; never overwrite a personal world.

Rendered candidate captures (original development captures using existing project
assets, no imported art): ![standing](../../reports/coop_gameplay/s06_player_presentation/20261211T163607Z/standing_pickaxe.jpg)
and ![crouched](../../reports/coop_gameplay/s06_player_presentation/20261211T163607Z/crouched_pickaxe.jpg).
Both were inspected for visible rig/item posture. This is a simple fixture, not
normal-world movement acceptance or user approval. Earlier failed runs remain
recoverable through their exact archive manifests.

## Cache read continuation — 2026-12-11

The diagnostic join208 functional checks preserve all11,732 guarded files, but
still reports one bare RefCounted leaked at exit. Its verbose final report
exceeded the original forecast; complete evidence and original receipt are
retained under`s05_hud_scene/20261211T172952Z/evidence.archive.json`.
Matched local PDBs identify147/2007 sampled main-thread stacks waiting on
NativeSessionWorld::has_product. Background read_product held the shared
metadata mutex across filesystem and hashing work. This is one attributed stall,
not a complete explanation of all disconnects or the9.7s prefab/startup segment.

The candidate reads immutable products outside that mutex, drains readers before
close, and uses publication versions to protect newer repairs from stale failed
reads. Original controls pass612; post-change controls pass617, including
concurrent exact reads and close/reopen. The62 metadata-query samples peak55us.
See`reports/coop_gameplay/s06_cache_read_verified/20261211T174756Z/run.json`.
Matched native pair, automatic API b14d376e and full script compilation pass.
A post-change real-world join and test-only walking summaries are next; no
foreground, physical-device or smooth-movement acceptance is claimed.
The runner now admits verbose overhead and checks output limits after finalization.

## Transport starvation and cue repair — 2026-12-11

The installed engine's [server creation](https://github.com/godotengine/godot/blob/ed1daf0bf/modules/enet/enet_multiplayer_peer.cpp#L61) forwards channel count as incoming bandwidth. The four-channel session advertises6B/s instead of the requested budget. Explicitly applying the same limits before connection preserves ENet congestion control and native bounded scheduling. Production transport regression fails at20/180 inputs before and passes180/180 after, with164 assertions. See `s06_transport_limits_before/20261211T190607Z` and `s06_transport_limits_after/20261211T190714Z` under `reports/coop_gameplay`.

Actual repeat `s05_hud_scene/20261211T190931Z` has210 passing assertions but fails the host remote action cue; the known client exit leak remains. Four walks record one correction/two replay steps and0.09166m peak visual residual versus46/705/1.832m in185809. The same normal route is not an identical timed performance workload: frame p99 samples still reach41.523ms. Owned shutdown Save and all11732 save/source/work guards match.

The avatar consumed cues even when its rig refused a busy action or the render clock had not reached the event. The corrected pending cue uses no extra queue or gameplay owner. Focused191547 reproduces two failures;191623 passes167 checks. The first191509 prototype test was confounded by an equipment animation and remains retained. Actual cue repeat and user visual approval are pending.

Cache controls617 and current matched native binaries remain valid. Template input retention preserves18 exact factory outputs; total factory preparation4.380→2.077s in one isolated comparison. No universal loading, frame-time, impaired-network or two-device completion claim. Dedicated185124 startup and185325 pre-session Save failures remain unattributed; original roots and guards were preserved.

## Actual cue repeat — 2026-12-11

Actual repeat192655 completes211 functional assertions(host37/client174),
including the formerly failing remote action cues and ordinary owned Save.
All11732 protected/input/work guards match. Only the known client exit leak
fails strict status. Four walks: one correction/one replay step,0.09166m peak
visual residual; p99 frame samples19.431/34.513/55.891/28.457ms remain unqualified.
Remote character scene inspected for visible presence; held-tool posture,
animation/user approval and performance are not inferred from one still.
Receipt:reports/coop_gameplay/s05_hud_scene/20261211T192655Z/run.json.
Full current-source compiler/API and severe admission repeat are next.



<!-- M07-RELIABILITY-RECHECK-START -->
## Reliability rechecks — 2026-12-11

Fresh-process reconnect completed **343 functional checks**. Both hosts and
both clients exited with code 0. The restarted client recovered inventory,
clothing, mined terrain and paid normal and addon buildings with collision.
The world identity stayed the same across different session epochs. First join
received 41,668,960 bytes in 81.668 s and reconnect received 1,630,085 bytes
in 49.112 s. A single pair cannot establish a typical load time. Both rounds
and final verification preserved 11,732 protected files, inputs and work.
**Strict verification failed** on one ObjectDB leak per client at shutdown.
[Completed reconnect](../../reports/coop_gameplay/s06_warm_rejoin/20261211T202110Z/run.json).

The [earlier run](../../reports/coop_gameplay/s06_warm_rejoin/20261211T200422Z/run.json)
stopped at 333 checks when archiving before the second host finished hit the
2 GiB free-space reserve. The runner now lets the host finish before retiring
the renderer cache on reconnect, still before reuse. An image import warning
remains recorded. The next runner revision uses directory metadata during live
budget checks. The old and new scans agreed on 46,979,225 cache bytes in 644 ms
and 25 ms respectively, with an independent post-exit check. This measures
test overhead only.

Canonical severe cold join remains failed: both clients hit the original 120 s
world-admission deadline while downloading; neither reaches shared play or the
later blackout. 100 ms RTT, 20 ms jitter, 5% loss, 2% duplicates and bursts were exercised.
Transport throttle stays at its intended limit; this does not solve full-world
bulk transfer. The required 32.94 MB includes 27.35 MB of generated-water bodies.
No watchdog, water-readiness, credit or storage limit was relaxed. All 11,732
protected/source/work checks match. This does not replace the separate opt-in
regional-water severe-admission and combined far-route requirements.
[Failure receipt](../../reports/coop_gameplay/s06_fault_severe/20261211T195831Z/run.json).

Current 1918-script compilation, all 16 native signatures and automatic API pass
at 19:41:38 UTC, API `c41a5ea30078cca3166fe417a884e71abd3e2e984e5cc7c931440e96d6920150`.
The earlier sandbox certificate-store error is retained; normal Windows access
passes without a game change. Another report admission refusal was resolved by
compacting 11 already byte-exact archived telemetry receipts, recovering 1,070,188
ready bytes at `s00_telemetry_retention/20261211T195810Z`; full originals survive.
Frame/cost, exit leak, severe/impaired routes and PC01–PC12 remain open.
No staging, commit, push, production-default promotion or personal-save edit.
<!-- M07-RELIABILITY-RECHECK-END -->

<!-- M07-JOIN-DIAGNOSTICS-START -->
## Impaired joining — 2026-12-11

The [regional water pair](../../reports/coop_gameplay/s06_streamed_water_session/20261211T203330Z/run.json)
reached scene preparation on both clients. Windows paging left 1.34 GiB free.
The 2 GiB reserve stopped the run after 25 checks and before admission. This
result cannot establish whether the earlier five-second timeout is resolved.
All 11,732 protected files, inputs, work and render catalog matched.
The separate writer diagnostic uses a dedicated authority, one normal rendered
client and the same raw UDP impairment and blackout. Only the full pair can
verify independent observers and private state isolation.

The [single-client attempt](../../reports/coop_gameplay/s06_writer_probe_severe/20261211T204021Z/run.json)
also hit the reserve at 1.84 GiB. After cleanup, a separate 26,537-byte report
quota shortfall was resolved by [retaining eight complete archived receipts](../../reports/coop_gameplay/s00_telemetry_retention/20261211T210613Z/run.json)
and compacting redundant sampling arrays in their ready summaries.

In the [new two-client baseline](../../reports/coop_gameplay/s06_streamed_water_session/20261211T210635Z/run.json),
both clients downloaded mandatory data. The observer reached shared play. The
writer stayed at 7,432,723 received bytes from 120 to 150 s, then disconnected
at 158.35 s during scene preparation. The host received no mount message from
that client. This failure occurred before the five-second catalog exchange.
All preservation checks passed. The planned input blackout never started.

After [665 baseline checks](../../reports/coop_gameplay/s06_admission_window_before/20261211T204348Z/run.json),
a [focused test](../../reports/coop_gameplay/s06_scene_stream_red/20261211T211157Z/run.json)
showed the receiver fetched an optional product while the scene was still
initializing. The receiver now hands over the verified mandatory cache first.
The bound scene starts optional delivery once before waiting for terrain, water
and collision. The connection, manifests, byte limits and deadlines stay the same.
[All 668 checks passed](../../reports/coop_gameplay/s06_scene_stream_after/20261211T211247Z/run.json),
including exact optional bytes after the handoff. This isolates the sequencing
change without assigning the network disconnect to a single cause.

In the [regional repeat](../../reports/coop_gameplay/s06_streamed_water_session/20261211T211535Z/run.json),
both clients entered shared play in 140.743 and 182.692 seconds. Both finished
the catalog exchange within five seconds. The writer lost transport 48.3 seconds
after entering play while waiting for the observer. The host logged the peer
leaving. The later private inventory and observer failures followed the loss.
60 assertions passed across three processes. No gameplay blackout occurred.
All 11,732 preservation entries matched. M07-T158 remains open. This test uses
opt-in regional water on one computer and does not qualify full-water delivery.

### Moderate impairment and the 384 m return

In the [three-process repeat](../../reports/coop_gameplay/s06_streamed_water_far/20261211T212359Z/run.json),
entry took 79.329 and 86.632 seconds. Both players used the same dedicated host.
The moving player reached the far view, crossed seven cells and returned within
0.666 m of the start. The authority observed both endpoints. Gathering, paid
building and addon mutations reached the observer. The 2.7 s input blackout
dropped 220 datagrams. The client recovered with the same identity and private
state. All 11,732 preservation entries matched.

The run failed after 312 passing assertions. The observer checked the fallback
mesh table even when the animated avatar handled the tool directly. That check
now follows the remote generation, equipped item and action. The failed run
stopped the host before normal Save. Both clients reported the known exit leak.
Across the 32 travel legs there were 149 corrections, 6,872 replay steps, a
1.98 m peak residual and a 594.076 ms frame. No smoothness claim is warranted.

Final hashing took the receipt to 2,414,268 bytes against a 2 MiB forecast.
The ready reports exceeded their shared cap by 195,214 bytes. Complete originals
were verified in cold storage before compacting duplicate telemetry. Large
scratch manifests now use lossless XZ after exit. The same 5,788,074 JSON bytes
round-trip with their original SHA-256. The startup dependency generator also
restored the missing building-template preload edge. All limits remain unchanged.

[All 1,918 scripts compiled](../../reports/coop_gameplay/s06_presentation_closure/20261211T213607Z/run.json), the reflected API was regenerated
and 16 debug/release signatures matched. The [full repeat](../../reports/coop_gameplay/s06_streamed_water_far/20261211T213801Z/run.json)
passed all 333 functional assertions (35 host, 270 writer, 28 observer). Both
remote tools and an animated action were observed. The host saved exactly the
two admitted profiles. The 2.7 s blackout dropped 177 uplink datagrams.
All processes exited zero and all preservation guards matched. The report
totalled 1,754,814 bytes within 2 MiB. Both clients leaked one ObjectDB
instance, so strict verification failed. Across 32 travel legs the writer had
57 corrections, 1,154 replay steps, 1.9184 m peak residual
and a 377.245 ms worst main-frame interval. A successful return and Save
do not qualify responsiveness or the severe profile.

### Shutdown and the background window setting

The [initial probes](../../reports/coop_gameplay/s06_exit_before/20261211T214826Z/run.json) exited cleanly after browser
startup, scene changes and cancelled connects. Direct scene loading was clean.
The [startup prefetch](../../reports/coop_gameplay/s06_exit_loading/20261211T214923Z/run.json) reproduced the single
ObjectDB leak without joining or opening a world. Freeing a test instance
that never entered the tree produced separate resource warnings and cannot
stand in for normal game shutdown. A [cold shader alone](../../reports/coop_gameplay/s06_exit_shader_include/20261211T215218Z/run.json)
leaked one object. Resolving its shared include first eliminated the warning.

The [new regression](../../reports/coop_gameplay/s06_exit_shader_red/20261211T215342Z/run.json) failed before the
correction. Shader sources now resolve on the main thread while other resources
remain eligible for the four-request window. [The same shader and all 212 resources](../../reports/coop_gameplay/s06_exit_shader_after/20261211T215421Z/run.json)
exited cleanly in the isolated probes. Headless loading took 4.983 s versus
5.179 s in the single earlier sample. The combined test exceeded its 16 MiB
scratch estimate during planning and is invalid for final exit. The
[standalone repeat](../../reports/coop_gameplay/s06_exit_startup_only/20261211T215517Z/run.json) passed 21 assertions
without the ObjectDB leak. The separate dummy material RID error occurred
[before](../../reports/coop_gameplay/s06_exit_standard_before/20261211T215257Z/run.json) and after. Neither test
establishes the 30 s download-to-play or 60 FPS gameplay target.

Graphics now offers a 15 FPS limit when another window has focus. It defaults
off and preserves the active cap. The [old behavior failed two expectations](../../reports/coop_gameplay/s06_exit_pacing_red/20261211T215638Z/run.json).
[All 21 rendered pacing checks and 6 boot settings checks passed](../../reports/coop_gameplay/s06_exit_pacing_after/20261211T215718Z/run.json).
With limiting enabled, the isolated live update loop ran 91 ticks in 1.5 s
with a 16.756 ms p95 interval. Network simulation stays independent of redraws.

### Movement under jitter

The [baseline](../../reports/coop_gameplay/s06_input_jitter_recheck/20261211T215800Z/run.json) passed 88 controls. A focused [delayed input test](../../reports/coop_gameplay/s06_input_jitter_red/20261211T215837Z/run.json)
reproduced the host advancing the same held direction twice before applying
a real release. A late change in direction also waited behind those copies.
The host now consumes only a contiguous identical prefix that it already
simulated while waiting, up to the original six held ticks. A received successor
is required. Input changes keep their order and the physical clock still
advances once per tick. Both [native builds](../../reports/coop_gameplay/s06_input_jitter_build/20261211T215906Z/run.json) and [671 controls](../../reports/coop_gameplay/s06_input_jitter_after/20261211T220046Z/run.json)
passed, including all 56 replication checks. Save contents and all 11,732
protected files matched. Gameplay, cost and device checks remain separate.

### Local work during download

The [before control](../../reports/coop_gameplay/s06_exit_warmup_red/20261211T220526Z/run.json) showed no asset loading during an
authenticated transfer. [Cancellation and both preload controls passed](../../reports/coop_gameplay/s06_exit_warmup_after/20261211T220547Z/run.json)
after the change. The installed dependency index supplied 124 non-script
resources with four pending at most. The usual scene pass retained the other
88. No remote resource names, local world creation or early scene mounting
were involved. The remaining rendered resource step took 3.019 seconds versus
6.113 seconds for all 212 resources in isolation. This is a phase measurement.

### Integrated shutdown and entry repeat

The [one-computer repeat](../../reports/coop_gameplay/s06_streamed_water_far/20261211T220715Z/run.json) passed strict verification.
The dedicated host passed 35 checks, the writer 263 and the observer 29.
All three exited cleanly. The 32 legs covered 384 m out and back, the observer
saw both tools and an action, and Save completed after a 2.7 s interruption
that dropped 186 datagrams. Protected files, saves and source identities matched.

The moderate link used 50 ms delay, 20 ms jitter, 1% loss and 2% duplication
with opt-in regional water. The writer joined in 72.685 s and the observer
in 89.127 s. Their mandatory transfers took 26.164 and 24.350 s. Work after
transfer still dominates. The writer rendered 4,115 frames over 97.357 s
of movement (42.3 FPS) with 5,835 physics ticks. The worst frame interval
was 323.276 ms. Corrections rose from 149 to 264 and replay steps from 6,872
to 8,699 across the two runs. Background rendering load also changed. No
improvement in play smoothness is established. The 30 s entry, 60 FPS,
default full-water admission, severe transport and PC01–PC12 gates stay open.

### Headless cleanup and source verification

An [intermittently clean rerun](../../reports/coop_gameplay/s06_exit_startup_recheck/20261211T221452Z/run.json) and six
small groups initially missed the dummy renderer error. A repeated eight-mesh
load reproduced it. An incorrectly typed serial probe was discarded and repeated.
The [corrected control](../../reports/coop_gameplay/s06_exit_material_sequence/20261211T221802Z/run.json) reproduced the
error with four workers and exited cleanly with one model at a time. The
[new startup check](../../reports/coop_gameplay/s06_exit_material_red/20261211T221828Z/run.json) failed before the fix.

The headless loader now admits at most one model at a time while textures and
audio can overlap. That trades some headless throughput for correct allocation.
[Three headless stress runs and one rendered run](../../reports/coop_gameplay/s06_exit_material_after/20261211T221909Z/run.json)
each completed 90 batches of eight meshes with no warnings. The rendered
window still reached four pending requests. [Startup and cancellation](../../reports/coop_gameplay/s06_exit_material_full/20261211T222002Z/run.json)
passed all 22 checks and generation inputs passed eight. The [compilation and
identity check](../../reports/coop_gameplay/s06_presentation_closure/20261211T222057Z/run.json) verified 1,918 scripts, the reflected API and all 16
debug/release signatures. The prior 327-check integrated test predates the
headless-only scheduling fix.

### Normal local host and one client

The same test island ran with the normal full water source, the browser
and a rendered game host on one computer. Measurements start when the client
requests the join and end on the first shared-play state. Test preparation
and opening the host are outside this interval.

| Run | Setup | Transfer | Preparation and admission | Join to play |
| --- | ---: | ---: | ---: | ---: |
| [Earlier](../../reports/coop_gameplay/s05_hud_scene/20261211T192655Z/run.json) | 5.876 s | 24.017 s | 46.841 s | 76.734 s |
| [Current](../../reports/coop_gameplay/s05_hud_scene/20261211T222619Z/run.json) | 6.924 s | 26.199 s | 42.240 s | 75.363 s |

Both offers required 32,941,526 bytes. During the repeat 123 local assets
were prepared during download. The remaining resource step went from
10.365 s to 4.216 s, but setup and transfer together took 33.123 s and
the total only fell by 1.371 s. Scene startup used 10.931 s, leaving
another 27.093 s for readiness, binding, admission and transition overhead.
These stages still need independent timing before further changes.

The earlier client leaked one ObjectDB entry. The current run passed 212
checks (37 host and 175 client) with clean
shutdown. Both clients issued the separate existing general_world.png
export warning. Save, source, render catalog and working-tree checks matched.
Across 4 short movement samples lasting
2.517 s in total, the client rendered
89 frames (35.36 FPS), with 2
corrections and 29 replay steps. These samples
include starts and stops. Neither steady performance nor a repeatable
speedup follows from one comparison. Severe admission, connection loss,
30 s entry, sustained 60 FPS and physical PC01–PC12 remain unresolved.
<!-- M07-JOIN-DIAGNOSTICS-END -->
