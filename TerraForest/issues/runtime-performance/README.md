# Runtime performance

**20 December 2026 · [M2.6 shared world step](../../docs/RUNTIME_M2_SHARED_STEP.md).**
The disabled host prevented a second authority update and rejected a
stale worker result. Keep the separate clock result, the nearby actor
divergence and every timing miss. No new time credited on either route.

**16 December 2026 · [Five milestones and starting measurements](../../docs/RUNTIME_MILESTONES.md).**
The [architecture review](../../docs/RUNTIME_DECISIONS.md) is complete.
The [first simulation comparison](../../docs/RUNTIME_SIMULATION_STEP.md)
stopped at the controls. Both routes exceeded the 3 ms step budget,
including seven and five steps over budget outside the actor update
and boundary probes. The source change and apartment clocks prevented
a comparison. [Reopened physics diagnosis](../../docs/RUNTIME_SIMULATION_ATTRIBUTION.md)
held inputs steady under Legion Quiet Mode. GPU clocks still crossed
the 10% limit on both routes. Resident retirement, model collision
and engine work require separate cost checks inside the complete
step. One final comparison remains conditional on a supported solution
and comparable controls. Neither route qualifies. No runtime promotion.

[Deterministic follow-up](../../docs/RUNTIME_SIMULATION_FIXED_COSTS.md)
measured 8,112 headless steps under the same power plan. The
[local diagnostic and receipts](../../docs/RUNTIME_SIMULATION_FIXED_COSTS.md#reproduction-and-limits)
separate saved-body preparation from first contacts, profile the
worker pool and bracket actual queued deletion. Timing remained
variable on matching live outcomes. The original gaps cannot all be
assigned. Keep M2 at 1/2 and require a complete ordered-step solution.

The [step design review](../../docs/RUNTIME_SIMULATION_DESIGN.md)
found 81 repeat overruns in 1,701 closely matched direct pairs.
A [budget calculation](../../docs/RUNTIME_SIMULATION_DESIGN.md#one-conditional-budget-and-its-failure-points)
that credits large hypothetical gains still misses five lighter
walking steps with unassigned callbacks held. The [offline check](../../docs/RUNTIME_SIMULATION_DESIGN.md#reproduce)
includes the separate heavy surveys, full fixture runs and all
three original overruns. No candidate or new attempt.

The [physics timing study](../../docs/RUNTIME_SERVER_BOUNDS.md)
recorded 4,056 further steps on the same engine. Matching work
sometimes spent much longer before physics completion. A separate
delay occurred during handoff. The [saved evidence and verifier](../../docs/RUNTIME_SERVER_BOUNDS.md#reproduction)
keep all original overruns. No reliable maximum or gameplay fix.
The diagnostic stopped after its two planned observations.

The [joint timeline](../../docs/RUNTIME_SIMULATION_TIMELINE.md)
measured engine return, worker counter changes, handoff and scene
completion on one clock. Seven steps miss with project work free.
The 16.1753 ms closing window, 3.5085 ms deletion span and a separate
3.2317 ms deferred span occurred on different ticks. Exact engine job
and scheduler ownership remain open. [Inspect individual steps](../../docs/RUNTIME_SIMULATION_TIMELINE.md#reproduction)
without launching the game. Stop at 1/2 pending a complete remedy.

The [engine job calibration](../../docs/RUNTIME_ENGINE_JOB_CLOCK.md)
found waits both inside job submission and after the body returned.
Main also executed a collision job longer than 3 ms. Outside direct
controls and their outstanding tasks, 150 of 981 steps still miss
with all measured main semaphore calls removed. Two control checks
failed, actor outcomes differed from Steam and no pair ran.
[Inspect jobs offline](../../docs/RUNTIME_ENGINE_JOB_CLOCK.md#reproduction).
Keep the original route causes open and M2 at 1/2.

The [actor witness](../../docs/RUNTIME_ACTOR_DIVERGENCE.md) found an
unequal spawn coordinate, then different orientation and velocity for
the same input yaw. The third worker delay still lacks enough Waiting
evidence after following its task across ticks. Preserve the final
comparison and all three original overruns. No route qualification.

The [implementation plan](../../docs/RUNTIME_IMPLEMENTATION_PLAN.md)
closes research. The saved-shape prototype matched all six rigs in
12 fresh processes. No pair lowered live fitting beyond both control
spreads. Keep it disabled. [Physics completion](../../docs/RUNTIME_IMPLEMENTATION_PLAN.md#before-the-last-attempt)
still needs to fit alongside the rest of the 3 ms step. M2 stays at 1/2.

[Removing idle bodies](../../docs/RUNTIME_IMPLEMENTATION_PLAN.md#physics-ownership-evidence)
reversed overlap order and changed recovery at step 196. [Keeping the bodies
and deferring joints](../../docs/RUNTIME_IMPLEMENTATION_PLAN.md#ordered-rig-registration)
restored movement and cleanup. All five pairs saved setup time. The
[combined owner](../../docs/RUNTIME_M2_INTEGRATION.md) now matches the
first physical solve and the last turn at retirement. Later contacts and
service timing differ between controls. The candidate missed 330 of
2,028 steps. Live shape installation alone took at least 7.4 ms. Keep
normal play unchanged and charge all 3,014 µs at settlement tick 2360.

The [world step](../../docs/RUNTIME_IMPLEMENTATION_PLAN.md#world-step)
separates simulation state, physical participation and the visible model.
[Deterministic service](../../docs/RUNTIME_M2_INTEGRATION.md#deterministic-work-and-exact-reuse)
repeated delivery in the fixture, but changed the ordinary schedule.
Repeated shapes can be reused. A new pose and the scene and physics
handoff each exceeded the step budget independently. Wake contacts differ
even between controls. Reject the current path for delivery. Preserve
the local work disabled, with the final comparison still reserved.

The [game integration check](../../docs/RUNTIME_M2_INTEGRATION.md#resident-lifecycle-in-the-game)
now covers two actual residents, model replacement, death, save, canceled
admission and reload. Preserving original joint registration recovered
the first pose and save bytes. Admission, first-use cost, natural restore
delivery and post-wake contacts still prevent adoption.
No route ran. The final comparison stays reserved.

The entries below preserve open issues and evidence for the relevant milestone.

## Repeated ground checks after a local change

**Open, 15 December 2026.** The [fixed support test](../../docs/RUNTIME_SUPPORT_REPLAY.md#fixed-work-with-real-physics)
cut physical queries by 35.64% with a 16-edit history. Blocking reuse
on every policy change recovered zero requests on both saved routes.
Keep the [diagnostic](../../docs/RUNTIME_SUPPORT_REPLAY.md#reproduce)
local. Before enabling reuse, prove bounds, freshness, identical paths
and live motion through streaming, door changes and restored sessions.
Measure response age and deadlines separately.

The [fresh physics comparison](../../docs/RUNTIME_LIVE_SUPPORT.md)
found zero wrong answers across both observed walks. Excluded bodies
were missing from their publisher on 99 and 334 steps. On the fault
control, two agreeing tables hid 120 stale answers. Record retirements
at the collision owner and require gap-free coverage before testing
reuse that can affect a path. Keep the [observer](../../docs/RUNTIME_LIVE_SUPPORT.md#reproduce)
disabled outside diagnostics.

## Recurring resident work

**Open, 15 December 2026.** The [actor decision replay](../../docs/RUNTIME_ACTOR_DECISIONS.md)
reduced publication cycles by 91.8–92.8% with 16 residents and one
reader. Full inspection was mixed and a no-reader peak increased.
Keep the [debug replay](../../docs/RUNTIME_ACTOR_DECISIONS.md#reproduce)
local. The [remaining tick costs](../../docs/RUNTIME_ACTOR_DECISIONS.md#how-large-a-change-is-needed)
require a full host and body comparison. Keep gameplay unchanged
until event, contact, movement, memory and frame comparisons pass.

## Binding changes during turns

**Open, 15 December 2026.** The [fixed page comparisons](../../docs/RUNTIME_PAGE_BINDINGS.md)
reduced the cycles spent restoring and rebinding pages by 52–72%.
The [local reproduction commands](../../docs/RUNTIME_PAGE_BINDINGS.md#reproduce)
keep both planners and the full restoration path available. The
grouped renderer still misses deadlines. Keep it off in normal play.
The [visibility replay](../../docs/RUNTIME_PAGE_BINDINGS.md#decision-on-group-visibility)
beat control variation in six of six pairs on the final settlement turn
and zero of six at the apartments. Reconsider only in a complete M3
comparison including the consuming draw, recovery and moving image parity.

## Settlement movement and turns

**Open, 14 December 2026.** The [settlement replay and trials](WALKING_LAB.md#settlement-turn-in-wild-forest)
record every sprint, the return through the building and a full turn.
The [shadow texture trial](WALKING_LAB.md#tree-shadow-mask-at-the-16-m-crossing)
reduced missed frames around mask updates on both routes. The full saved
route missed more frames under variable GPU clocks. Keep normal rendering
unchanged pending matched comparisons. [Four-turn replays](WALKING_LAB.md#repeated-turns-and-straight-travel)
found the same long CPU interval during a straight sprint. Changing the
worker count gave mixed results. The [point light trial](WALKING_LAB.md#local-shadow-costs)
reduced frozen prop submissions. [Frame accounting and the native trial](FRAME_PATH.md)
show where the first miss occurs and what changes when lights move.
Buffer reuse cut late frames from 156 to 79 in one settlement comparison.
The control clocks varied and reserve misses increased.
Check moving images, edits, worker waits and timing on both routes.

## Last World frame pacing

14 December 2026. **Open.** [Record another session](../../docs/PLAY_SPIKES.md)
or inspect the [Wild Forest run](../../reports/play_spikes/20261214T115428858270Z/run.json)
on source d06f4007 with the standalone recorder. The player loaded Last
World, changed tools, moved through populated areas and saved normally.
This is timing evidence from the player session. No screen captures were
taken. Live reads and the instrumented build limit causal inference.

At 1920 by 1080 with the 60 FPS cap and VSync, 17,237 post-draw timestamps
were saved. The 559 repeated engine draw IDs were confined to loading.
There were no forward gaps, backward jumps or incomplete gameplay phases.
The 15,167 focused gameplay intervals averaged 58.54 FPS, with p95 21.214 ms,
p99 25.733 ms and a 44.942 ms worst interval. 1,200 exceeded 20 ms, 188
exceeded 25 ms and 12 exceeded two 60 Hz refresh periods. Exit code was 0.
The late post-draw observer section measured 83 microseconds at p99.

* Investigate travel first. Draws 11961 to 12020 averaged 41.85 FPS near
  X 1107, Z 1110. There were 15 to 16 residents and 7,192 draw calls on
  average. Each frame averaged 7.59 ms before process (including 5.95 ms
  of physics callbacks), 3.66 ms processing, 0.54 ms to pre-draw and
  12.10 ms drawing. The separate delayed GPU reading averaged 9.27 ms.
  A second slow stretch near X 929, Z 1277 averaged 47.91 FPS.
* Draw 9036 at 169.205 seconds near X 971, Z 1281 spent 36.253 ms between
  draw callbacks with no new draw or specialization pipelines. Inspect
  renderer waits and work separately before attributing the pause.
* Local action timestamps place tool changes in draws 2297 and 2321.
  The frames lasted 35.659 and 33.727 ms, including 24.755 and 21.953 ms
  before process. Repeat the wheel sequence under measured input dispatch
  to distinguish equipment setup, hints, physics, frame limiting and waits.

### Every focused interval over two refresh periods

Time is seconds since engine startup. The longest interval column shows
where most of the elapsed time appeared, including any waits. Each row
reports one complete frame. The binary stream preserves shorter frames too.

| Draw | Seconds | Frame ms | X, Z in metres | Longest interval | Interval ms |
| ---: | ---: | ---: | ---: | --- | ---: |
| 2297 | 55.279 | 35.659 | 775.35, 1252.04 | Before process | 24.755 |
| 2321 | 55.673 | 33.727 | 775.15, 1256.16 | Before process | 21.953 |
| 9036 | 169.205 | 44.942 | 971.44, 1281.21 | Drawing | 36.253 |
| 10101 | 187.241 | 38.538 | 971.40, 1295.51 | Drawing | 25.832 |
| 11251 | 206.469 | 33.456 | 1056.11, 1202.19 | Drawing | 24.962 |
| 11746 | 214.919 | 34.713 | 1095.04, 1133.94 | Before process | 19.097 |
| 12017 | 220.205 | 34.141 | 1106.37, 1107.22 | Drawing | 14.339 |
| 12019 | 220.266 | 33.416 | 1106.37, 1107.22 | Before process | 11.998 |
| 12450 | 227.978 | 39.365 | 1106.26, 1106.57 | Before process | 24.191 |
| 13267 | 242.653 | 34.497 | 1107.41, 1106.93 | Drawing | 25.012 |
| 13409 | 245.251 | 34.158 | 1106.40, 1108.00 | Before process | 19.592 |
| 14730 | 267.882 | 36.680 | 1108.03, 1111.86 | Before process | 23.999 |

### Uncapped follow-up

The same Wild Forest save opened through the lab's temporary read-only path
at X 1108, Z 1109. The [first walk](../../reports/checks/20261214T120036071826Z/walking_analysis.json)
covered only 23.66 m, below the 40 m minimum. Its 2,116 intervals cannot
qualify the route. Reproduce the [valid out-and-back test](../../reports/checks/20261214T120258777261Z/walking_analysis.json)
from TerraForest with

```powershell
py -3 -B tools/run_walking_lab.py --source Wild_Forest --start saved --seconds 30 --pacing uncapped --sprint-jump
```

With VSync off on the isolated desktop, this covered 122.80 m in six legs.
The 2,448 frames averaged 81.51 FPS. The slowest rolling 60 averaged
69.40 FPS. Frame times reached 15.158 ms at p95, 17.797 ms at p99 and
38.981 ms at worst. There were 51 misses at 61 FPS, at least seven per
leg, and 1,107 misses at the reserve threshold. The test passed coverage
but failed both frame budgets. It starts near the slowest human stretch
and uses a different path, camera and pacing. Do not compare the two as a
before and after measurement.

The [instrumented repeat](../../reports/checks/20261214T120446114702Z/walking_analysis.json)
added `--diagnostic --actor-body-profile`. It covered 122.87 m and missed
61 FPS on 334 of 2,123 frames. All 53 frames with two physics steps in
this sample missed the budget. The longest frame spent 14.408 ms in
physics callbacks and 16.681 ms drawing. Across the 24 worst frames the
median reported zombie update was 4.466 ms. The timers overlap. Profiled
and unprofiled results differ substantially, and the measurements cannot
separate observer cost from workload, clock changes or scheduling.

The three lab runs issued private-memory warnings, with a peak of 4.41 GiB
across runs, within the sampled hard limits. The saved world file SHA-256
was unchanged after the checks. No change to rendering or simulation
was tested. Next isolate drawing waits and the cost per physics step on
the same dense approach, repeat at comparable clocks, and verify any
candidate against [both full routes](../../docs/FRAME_HEADROOM.md#delivery-order-and-return-criteria)
and real controls before adoption. Keep the 60 Hz presentation check separate.

## Active zombie crowds

13 December 2026 · Open. The [island reproduction and measurements](../../docs/FRAME_HEADROOM.md#active-zombie-crowds)
from `bee63990` show simulation falling behind at 50 and 100 additional
active zombies. The slowest 60-frame windows averaged 6.45 and 3.53 FPS.
The inactive ragdoll experiment missed every frame at 50 in the saved
scene. It was removed. The linked report includes the controls, failed
formation checks and raw intervals. These are local timing runs without
image capture. Moving visual review, multiplayer parity, the full route
comparisons and stable 58–61 FPS remain open.

The [50-body trials](../../docs/FRAME_HEADROOM.md#first-50-zombie-optimization-trials)
reached 20.54 FPS with the normal cap in one island run. The version
with damage transitions missed 102 of 720 arena frames versus 73 in
the original. Nine sampled poses matched. The experimental changes
were removed. `8e72b036` retains frame and pose diagnostics only.

The [next trials](../../docs/FRAME_HEADROOM.md#capsule-movement-and-skinned-rendering)
averaged 28.12 and 28.53 FPS while matching the nine sampled arena images.
All 681 island frames missed 58 FPS and late arena frames increased. The
31.32 FPS version altered three walking images. The game and library were
restored. `f84b7558` adds [movement checks](../../docs/FRAME_HEADROOM.md#comparing-movement)
for stair collisions and pursuit. Live crowd behavior still needs comparison
under controlled inputs before any change can be accepted.

The [parallel animation trial](../../docs/FRAME_HEADROOM.md#parallel-animation-and-island-movement)
reached 43.16 FPS at the normal cap and 28.49 on repeat. Restoring the
original surfaces during shape changes matched all nine sampled images.
The [animated replay](../../docs/FRAME_HEADROOM.md#animated-stair-replay)
in `e33d47ce` checks body motion and poses during stair contact. A lost
actor and a one-second stall in separate trials are unresolved. Keep
the default runtime unchanged pending repeatable island results, live
contact, moving visuals and full travel and multiplayer comparisons.

[Clock and CPU measurements](../../docs/FRAME_HEADROOM.md#island-repeat-variability)
show wide variation even after GPU clocks recovered. The optional
[crowd timeline](../../docs/FRAME_HEADROOM.md#capturing-a-crowd-timeline)
checks tick and draw totals against raw samples. Use separate runs
without telemetry for the absolute frame gates.

The [held pose and collision trials](../../docs/FRAME_HEADROOM.md#blocked-walkers-and-animation-timing)
improved island averages but missed stable 58 FPS. One slowest window
regressed. The [50-actor replay](../../docs/FRAME_HEADROOM.md#compression-replay)
compares wall and peer contacts, gait restart and target damage over
410 ticks. Check moving targets, changing contacts, live pursuit and the
full routes before reconsidering the archived changes.

[12 December 2026 · Streaming occlusion and frame time](../../docs/WORLD_RENDERING_CONTRACT.md#streaming-occlusion-and-frame-time)

World startup respects the host viewport instead of forcing dynamic
occlusion. Three uncapped pairs recorded a lower game CPU share and
shorter slow windows. Drawing hidden surfaces costs more on the GPU.
See the linked route receipts, pixel comparisons, clock limitations and
closure criteria. 90–120 FPS and stable 61 FPS remain open.

[Apartment street and town sign paging](../../docs/WORLD_RENDERING_CONTRACT.md#apartment-street-and-town-sign-paging)
records the repeated stall and the expanded title preparation check.

Full task checkpoint: all task-owned source and tooling, including unfinished
renderer experiments (`9aa070c7`, `4b6dfca3`), are saved in focused commits.
Readiness envelopes and renderer experiments remain opt-in/off by default.
Stable 61 FPS remains unresolved, and the broadened GPU candidate fails its
active near/far appearance check. [Evidence and return gates](WALKING_LAB.md#full-task-checkpoint--2026-12-02).

## Latest saved-world walking and interactions — 2026-12-01

The clean lightweight tower action repeat still fails: 4,801 frames, p99
26.145 ms, maximum 41.522 ms and 715 critical frames. Walking, four terrain
contacts and one settled blast complete. The 32 MiB spatial prop-merge control
removes only one visible draw in the heavy view and is rejected for adoption.
Internal actor timing and render-owner attribution continue; stable 61 FPS
remains open. See the [walking lab](WALKING_LAB.md).

[Current investigation](WALKING_LAB.md#latest-saved-world-investigation--2026-12-01)
uses the latest island save read-only, full-resolution desktop walking and ordinary
explosions, bucket transfers and mining. **Stable 61 FPS remains unqualified**.
The newer Crystal Ridge apartment trials retain 226/279 critical frames
before/after terrain retirement changes; no whole-route improvement is established.
Budgeted nested cleanup passes 654 planner/lifecycle assertions. Native exact
model geometry reuse passes 244 placement and 34 door assertions. The latest
ordinary action route completes five mining contacts and a settled blast but
still has 49 critical frames, maximum 31.22 ms. Low-health/survey death cases stay
invalid; source revisions and preparation are kept separate in the linked lab.
A subsequent readiness shortcut is 257× faster in the dense synthetic fixture,
but real apartment structure-readiness time is unchanged; it is **not** a proved
fix for that bottleneck. Its strict route still has 136 critical frames, maximum
42.895 ms. Narrower block/model/dispatch and process-callback attribution is the
prerequisite for the next behavioral optimization.
On the newer save revision, the detailed diagnostic still fails (162 critical
frames, maximum 45.748 ms). Native counters reveal 4.10 million model-readiness
calls across 138 families; physics callbacks occupy 29.49 ms of its worst frame.
Both callback probes pass native-internal Timer calibration. Observer overhead
is now measured by matched replay: full queries cost 25.37 µs, instrumented
39.89 µs; bypassing model checks changes real answers. The less intrusive route
still has 88 critical frames, maximum 28.207 ms. A separate building-facing
frontage route addresses the earlier route's tendency to walk away from the
reported heavy view; root-cause attribution and 61 FPS remain open.
Normal 60-cap/VSync gameplay now has separate valid frontage runs: apartments
average 59.77 FPS but reach 44.773 ms; the tower averages 58.22 FPS and reaches
62.261 ms. Both CPU-heavy frames and draw waits remain. Frozen pacing holds
about 60 FPS, so it does not explain the reported sustained 40–55 FPS alone.
The next prerequisite is narrower CPU/scheduling attribution, not an engine-limit
claim. Full evidence and failed hypotheses remain in the linked lab.
The renderer-marker follow-up remains valid but failing (40.092 ms maximum).
Its worst frame spends 28.425 ms before process; 5.081 ms of structure readiness
is nested in that work. The previous tower run includes a 45.57 FPS one-second
segment. Windows rejected the bounded scheduling recorder before capture;
the fallback renderer markers narrow scene setup but do not explain all spikes.
Shared coordinate preparation now has matched repeated evidence: 13.8% lower
median query time, identical answers across 24,576 candidate queries. The repeat
also exposes a separate 179.337 ms walking hitch, including 152.239 ms of character
population admission in one physics step. That exact suboperation is the next
attribution priority; stable 61 FPS remains failed.
The first post-adoption tower diagnostic is valid but still reaches 27.927 ms;
the 179 ms admission hitch does not recur and is not considered fixed. Frozen
tower controls localize about 1.8 ms renderer CPU to model submissions and about
1.9 ms GPU to ground cover. Those are diagnostic costs, not permission to remove
geometry or a claim that the remaining frame budget is solved.
The latest action diagnostic completes mining and a settled explosion but still
retains eight critical frames (35.173 ms maximum). Independent cold actor probes
isolate 222–237 ms of first-use render preparation, split between texture arrays
and merged surfaces. A bake candidate preserves the existing render data and
moves that work before actor admission. All 246 render, 19 anatomy and 12 cold
admission assertions pass; final cold render preparation is 1.652 ms instead of
222–237 ms. Whole-world gameplay qualification remains open. The earlier 179 ms tower admission hitch is not yet causally matched.
See the [walking lab](WALKING_LAB.md) for exact evidence and remaining gates.

Lightweight qualification after `d7b9dcfd` still fails: the latest tower route
has 100 frames above the 61 FPS budget (49.458 ms maximum), and the completed
mining/explosion route has eight (103.236 ms maximum during walking). The worst
frames spend 47.811/99.466 ms drawing. Completed GPU/CPU attribution is next;
these measurements establish neither universal resolution nor an engine ceiling.

Completed-frame GPU profiling now separates a measurement artifact: suppressing
profiler stdout removes 29 periodic 14–19 ms gaps. The quiet diagnostic still
fails (43.021 ms maximum), combining CPU scene preparation and catch-up physics;
retained GPU spans reach 6.011 ms. The lightweight 49/103 ms drawing stalls remain
unresolved. Details and the unchanged strict acceptance gate are in the walking lab.


Owned-process stack sampling now distinguishes CPU occlusion task waits, render
command recording and GPU frame-fence waits. Decoding was moved after measurement
because the first implementation added substantial CPU overhead. The corrected
latest-save tower still fails: 118/2,958 frames exceed 16.3934 ms, maximum
40.434 ms. The sampled action route completes five mining contacts and one
settled explosion but retains 14 violations, maximum 22.678 ms. The earlier
103 ms stall did not recur and is not considered fixed. New save revisions stay
separate. These are diagnostic samples, not inclusive operation timings or an
engine-limit claim. Matched cost controls and direct attribution of the rare
long drawing stalls remain required; see the walking lab.


Model pages now prepare their CPU transform cache before the full GPU upload,
addressing first-edit readbacks during prop deletion and door/rig hiding. All
88 rendered model-horizon assertions pass, including the previously failing
bounded deletion and the unchanged dense memory gate. Whole-world verification
is pending in the combined tower walking/mining/explosion capture. Finer spatial
pages alone remain rejected as a solution (61.139 ms maximum); sparse mesh
batching remains diagnostic until its matched cost and visual checks complete.
Stable 61 FPS remains unqualified; see the walking lab for the retained failures.


The model-cache counterfactual now measures first edits at 8.1–8.7 ms without
the CPU copy versus 4–5 microseconds with it, with identical resulting buffers.
Sparse automatic-instancing controls show no reliable CPU gain and remain
unadopted. Completed integrated repeats remain invalidated by changing sources;
all failures stay recorded. Runtime identity now follows loaded harness test
dependencies while retaining every production source/resource/binary. Clean
whole-route 61 FPS qualification and sustained building draw costs remain open.

The terrain publication batch passes 643 equivalence assertions and halves the
measured bookkeeping median (1.027 to 0.493 ms for 1,028 identical owners).
This is subsystem evidence, not a whole-frame or universal performance claim.
The baseline's lake waterline failure and missing legacy mine fixture remain
visible alongside the retained timing failures and reproduction commands.

The callback follow-up finds that catch-up ticks multiply background character
preparation. A per-render-frame admission/restoration slice passes 30 lifecycle
checks with clean shutdown; whole-frame improvement is still under test. The
lightweight lab now measures ordinary mining and projectile-triggered blasts
continuously and rejects incomplete actions. Preparing and retaining one dormant
handgun presentation passes 87 assertions and reduces measured first equip from
67.4 to 12.8 ms. Its first gameplay frame still takes 30.4 ms, and the complete
route still fails (p99 21.9 ms, maximum 42.0 ms). Expensive rendering during the
barrel retreat is under investigation. Exact terrain occlusion removes 1,638
draw calls in a frozen view with a pixel-identical measured image region. Its
bounded streaming candidate passes 649 lifecycle/equivalence assertions, but
the first strict integrated route still fails: p99 18.29 ms, maximum 37.52 ms,
126 critical frames. The new 60-flat building walk also fails: p99 23.52 ms,
maximum 40.46 ms and 146 critical frames. Its slow walking clusters expose
per-model collision work multiplying across collections, alongside character
and terrain publication work. Large-island buildings are the current priority;
no unavoidable Godot limitation has been demonstrated. Stable 61 FPS remains open.


## First-play publication and actual control release — 2026-11-28

A native-null Dictionary-key mismatch is reproduced in the material atlas:
untextured props missed the existing shared white layer. Normalizing the key
reduces the optional conversion diagnostic from 180 to 52 materials; all 241
assertions and near pixel gates pass. Production tower walking/mining/blast
and frozen shared/private material comparisons are in progress. Stable 61 FPS
remains unqualified; see the [retained evidence](WALKING_LAB.md#shared-material-lookup-defect--2026-12-02).

[Current evidence](../../docs/COLD_GENERATION_REUSE.md#native-first-play-publication-and-corrected-control-release-timer--2026-11-28)
records **72.354 s cold Generate-to-control**, including the ordinary entry
presentation, with vegetation enabled. The **30 s requirement remains failed**;
there is no demonstrated overall speedup in this iteration. Earlier measurements
labeled Generate-to-play ended at loading readiness, before controls unblocked.
The corrected test retains both boundaries; historical raw evidence is preserved.

Native model queues avoid scanning unstarted archive regions, upload each finished
page once and use a bounded startup allowance. Native tree/boulder batches reuse
bounds, water roots and road probes. First-play loading is 15.100 s versus the
prior 16.526 s, but generation alone is 46.791 s. Planning, scene/data preparation
and reused landscape packets still need work. Native equivalence and archive
pressure checks pass; all 130 full functional
assertions pass, but the known interaction shutdown leak rejects strict integration.

Remaining closure needs the corrected full clock below 30 s across broader seeds,
clean creation/save/reload, unchanged vegetation/content/readiness and native
ownership/cancellation checks. The intermittent RefCounted exit warning, broad
plain terrain, repetitive towns, human visual approval and whole-frame performance
remain open. Original compiled-plan bytes and the user's saved world are protected.

## Planning and startup overlap — 2026-11-28

[Full evidence](../../docs/COLD_GENERATION_REUSE.md#planning-and-startup-overlap--2026-11-28)
measures **64.241 s cold Generate-to-play**, down from 70.772 s with vegetation
enabled. All 129 creation/interaction/fresh-restore checks pass and all three
processes exit cleanly in this run. The **30 s gate remains failed**. Scene/data
initialization improves 14.744 → 9.172 s; first-play loading remains about 16.5 s,
with a longer object-visual tail after landscape readiness. The earlier sporadic
zero-reference warning, broader world quality and 60 FPS remain open.

## Cold generation startup — 2026-11-28

[Native startup batch evidence](../../docs/COLD_GENERATION_REUSE.md#startup-native-batches--2026-11-28)
reduces the full cold Generate-to-play measurement from 84.627 to **70.772 s**.
Parallel terrain packets and model LODs remain byte-identical to their serial
references; water preparation no longer restarts for unrelated construction.
Vegetation remains enabled. The **30 s gate remains failed**, and the known
zero-reference shutdown warning remains open. Scene initialization, planning,
first-load object visuals and broader performance/visual acceptance still need
work. This result does not qualify walking p99 or whole-world 60 FPS.


## Strict walking lab — 2026-11-28

Positive model-coverage reuse now passes 53 combined native readiness checks,
including the default path. Actual-world frozen replay reduces median query
cost 14.622 to 6.770 us (53.7%), with identical oracle answers and collision state.
The encompassing route changed runtime inputs, so it is not an FPS qualification.
Corrected final-camera controls localize 2,400 model draws and roughly 3 ms of CPU
rendering in the heavy building view; larger pages do not prove an improvement.
Default-cache walking/mining/explosions and the complete 61 FPS/headroom matrix
remain open. [Evidence and limitations](WALKING_LAB.md#verified-positive-model-coverage-reuse---2026-12-02).

The [new lab contract](WALKING_LAB.md) treats every frame below 60 FPS as critical,
with a 61 FPS budget and an initial 20% headroom target. Lightweight qualification
and richer diagnostics are separate. The lab proved a 17–20 ms GPU readback in native vegetation LOD mesh switches.
A local CPU-cache fix passes byte-identity and nearby-pixel controls and improves
the walking tail, but critical frames remain. The user authorized commit/push of
this source checkpoint on 2026-11-28; whole-world headroom and human acceptance
remain open.

## Corpse restoration and terrain publication - 2026-11-26

The [latest investigation](corpse-publication-2026-11-26.md) removes discarded
rest-pose corpse physics, shares placement exclusion work across collections,
prunes existing spatial indexes and removes exactly duplicate collision positions.
Admission now waits for the complete support footprint. The replay compares
resident/corpse identities and pauses simulation during focus setup; the final
run completed Hidden Meadow's six legs and its gameplay image was inspected.

**Overall p99 did not improve: 21.200 to 21.633 ms.** Component regressions prove
less construction/query work; the route does not show a net whole-frame CPU gain.
The final repeat overlapped another Godot check and remains excluded from timing
claims. Unfocused runs, startup failures and a rejected population-drift run are
preserved. Process/draw bursts and engine waits remain open, with a stable build,
exclusive test window and repeated matched/uncapped evidence required to close
the performance gate. Full human-input replay remains unqualified.

## Frame tail and render ownership — 2026-11-26

The [frame-tail investigation](frame-tail-2026-11-26.md) separates actual CPU work
from presentation waits and corrects the replay comparison criteria. Water's 4 m
simulation owners now share bounded 16 m draw pages (`c41183eb`), with exact
geometry and immediate individual-mesh fallback on edits. A valid replay followed
by a frozen-scene comparison in both orders reduces 4,974 submissions to 3,928 and
main-thread draw cycles by 12.5–19.0%. Geometry, stale-job, reload, water-edit and
publication checks pass. Extra retained mesh memory is bounded and documented.

**Overall p99 is still open.** A matched isolated pair shows less CPU work without
a p99 gain. That investigation's normal-desktop replays measured about 21–22 ms
p99; its focused fullscreen controls had no intervals over 33.333 ms, whereas
later isolated-desktop runs had repeated 50–120 ms stalls. Removing presentation
also removes those large stalls
in a diagnostic. This is a test-environment finding, not a game-side stall fix.
The earlier normal before/after route pairs had population drift and remain
rejected as matched timing comparisons; the follow-up above fixes the observed
admission/setup causes and obtains matching identity checkpoints. Corpse
restoration and terrain surface publication remain contributors to the normal
frame tail.

Stable persistent actor random streams (`8d5f4bd1`) remove scene-allocation order
from awareness decisions. The [corpse/publication follow-up](corpse-publication-2026-11-26.md)
traces population drift to mismatched admission coverage (`da6e5837`), and
distinguishes a human session changing the source save from replay drift. Full
world-state determinism remains unqualified.
The replay now blocks physical-input interference and checks movement; the
analyzer distinguishes desktop, window mode, focus and diagnostic settings.
Failed and adverse controls remain linked in the report. Return with deterministic
state checks, normal-desktop equivalent timing and uncapped headroom evidence
before closing overall performance or arbitrary human replay.

## Physics and corpse residency — 2026-11-26

The [collision construction follow-up](physics-residency-2026-11-26.md#collision-work-reduction-follow-up)
removes proven interior points before native convex construction, preserving the
convex boundary. Two repeats compare 163 exact posed inputs each: construction
CPU including filtering falls 20.5–22.8%, with heads down 31.7–34.9%. Observed
maximum preparation slices fall from 11.982 to 4.322–5.234 ms. One repeat matches
all route outcomes; the other is flagged for one population mismatch. Frame p99
does not improve consistently, so overall frame pacing remains open. Geometry,
contact, residency and support checks cover the scoped change.

The [systemic residency fix and repeatable route](physics-residency-2026-11-26.md)
separate deferred ragdoll construction from engine stepping, remove repeated
scene searches through explicit physics ownership, and reject removed native
bodies before spatial queries. Commit `271e577f` preserves population caps,
collision geometry and live combat behavior. The matched saved-world comparison
reduced frame p99 from 27.204 to 22.272 ms and intervals over 33.333 ms from 29
to 1. Lifecycle, geometry, support and reactivation regressions pass. The route
retains source hashes, inputs through the driver receipt, endpoints, population
checks and bounded timing evidence. See the report for repetitions and limits.
Global 60 FPS headroom, arbitrary human input replay and the capture exit
handshake remain open.

## Human Hidden Meadow capture — 2026-11-25

Historical baseline captured and analyzed; the residency follow-up is above and
60 FPS headroom remains open. That checkout (`36b626ce` plus recorded local changes) opened the
existing `Hidden_Meadow` save, with normal saving and no clone/export. Godot 4.7.2,
Forward+, RTX 4050 Laptop, 1920×1080, VSync and a 60 FPS cap. The human chose the
route and actions; no camera/input automation ran. [Run identity and logs](../../reports/performance_changes/20261125T201749487221Z_human_latest/run.json)

The full cadence contains 13,122 focused gameplay intervals (227.94 seconds),
excluding loading, menus, inventory, entry and focus-transition intervals.
Median was 16.737 ms, p95 23.751 ms, p99 32.672 ms and maximum 126.027 ms.
1,666 intervals exceeded 20 ms, 124 exceeded 33.33 ms, 16 exceeded 50 ms and two
exceeded 100 ms. These are frame-post-draw intervals with recorder overhead, not
physical display measurements. A capped run does not establish headroom.
[Full analysis, clusters and route positions](../../reports/performance_changes/20261125T201749487221Z_human_latest/human_analysis.json)

The eight rotating detailed windows retain 31 of the 124 slow focused intervals.
The worst retained frame (14470) took 58.592 ms: 43.397 ms before the process
signal, including 10.301 ms of physics callbacks and 32.583 ms in the subsequent
engine interval. The latter includes stepping, queues and synchronization; it is
not an isolated Jolt measurement and overlaps the before-process interval. Its
thread-CPU counter increased by 31.25 ms, at Windows' coarse counter resolution.
Zombie update was 8.757 ms, including 7.696 ms labelled residency (corpse update,
readiness checks and actor state updates). Terrain receiving/staging also occurred.
The GPU timer reported 5.878 ms. Another 47.679 ms interval had a 29.419 ms physics
tail and no queued terrain work. These observations prioritize CPU physics and
actor-lifecycle investigation; they do not prove one causal subsystem.
[Detailed spike analysis](../../reports/performance_changes/20261125T201749487221Z_human_latest/spike_analysis.json)

The earliest 126.027 and 102.523 ms hitches were overwritten by trace rotation;
their full cadence and positions survive, but detailed causes are unknown. Later
CPU draw intervals also reached about 27 ms despite low reported GPU times. GPU
timers can lag, so do not equate those intervals directly with GPU execution.
The retained slow-frame recorder callback costs about 0.3–0.6 ms, excluding GPU
query costs and worker contention. A recorder-off equivalent route is still needed.

The process exited normally and the engine logged a verified world save, but the
driver's finish handshake was not reached (`shutdown_saved=false`). The harness
therefore correctly remains failed, not a clean regression pass. It also recorded
one `!is_inside_tree()` transform error in `zombie_world.gd:563`, reached through
projectile hit testing. The log lacks a matching per-frame timestamp, so correlation
with any hitch is unknown. Peak sampled private commit was 4.57 GiB (warning,
below the existing hard limit). [Console log](../../reports/performance_changes/20261125T201749487221Z_human_latest/console.log)

Remaining: retain the worst and manually marked windows independently of rotation
and add normal-exit capture acknowledgement. Hotspot reproduction, physics-tail
subdivision and detached-actor queries are covered by the residency follow-up.
Record a replay from a retained initial world with tick-indexed actions and state
checks only after selecting the useful human route. Existing position samples are
breadcrumbs, not an input replay. Closure requires repeated equivalent runs with
improved p95/p99/worst clusters, preserved gameplay and an uncapped headroom check.

## Exploring Cedar Vale at 60 FPS

The extended grounded route uses two 30-second laps with ordinary player
movement and turning. Each lap covers approximately 160 m. Run
`tools/run_godot_check.py water_player_world --pack --isolated-render --timeout 240 --require failures=0 -- --water-source-slot=Cedar_Vale --grounded-pacing --exploration-profile --water-load-only`
with and without `--exploration-trader`. The read-only run records intervals
at the game process-frame signal, including the count above 16.67 ms,
p99, maximum and consecutive frames over 20 ms. These intervals include cap
pacing and do not measure display presentation. A successful traversal and
unchanged save hash establish functional completion only.

The native boulder renderer skips distance checks on groups whose nearest
detail transition cannot have been crossed since inspection. On 120 camera
moves with 2,048 rocks it checked 10,016 rows against 245,760 in the exhaustive
reference and matched both detail counts every step (093018316273Z).
The ordinary packaged route before this change (092349479136Z) recorded
p99 of 17.80 and 17.66 ms. With it installed (093409576848Z), p99 was
25.33 and 17.51 ms. This establishes a reduction in rock-selection work,
while whole-game walking performance varies and remains above budget.
A trial sharing a time budget between terrain dispatch and staging recorded
a 36 ms frame (092609600100Z) and was reverted.

In the trader district (093229249929Z), four frames exceeded 50 ms across
two laps. The worst took 236.43 ms, including 215.54 ms in process callbacks.
Two hitches near x=1843 exceeded 200 ms on separate laps. Neither cap changes
nor rendering quality reductions were used.

A repeat with timings between scene subtrees (093749948921Z) attributed
187 to 233 ms to the trader on three slow frames. Leaving and returning to
the shop destroyed and rebuilt its dressed human model. During world loading
the shop now prepares one visual, then keeps it hidden with processing disabled
while the trader is away. The character body is still created only with a valid
floor and collision readiness. Save restoration and ordinary departure use the
same retirement path. This trades one retained character visual and its initial
loading cost for predictable re-entry. In the source replay (094108616917Z),
worst frames were 37.12 and 36.12 ms with no frames above 50 ms.

Packaged Cedar Vale verification (094838318372Z) crossed the residency boundary
in both directions, reactivated a visible, animated and dressed merchant, and
verified the input save hash. Per lap the maximum trader-subtree cost was 6.04
and 5.93 ms. Whole-frame maxima were 34.20 and 31.54 ms, p99 was 22.50 and
22.22 ms, and 53/1786 and 29/1796 intervals exceeded 20 ms. No frame exceeded
50 ms. The worst interval included 24.95 ms between pre-draw and post-draw.
The latest available viewport GPU timer at that sample was 6.53 ms and the
viewport CPU timer was 6.19 ms. These asynchronous counters cannot attribute
the entire draw interval to either the GPU or the driver. Record presentation
intervals and correlate render-thread work on a repeated walk before changing
world detail or adding a global streaming scheduler.

The final ordinary-terrain package replay (095033983749Z) recorded p99 of
19.98 and 17.83 ms, maxima of 32.04 and 24.05 ms, and 18 and 5 intervals above
20 ms. The ordinary route also remains above the 16.67 ms target.

The installed November 20 package (`091617996922Z`) reduces first PX9 equip
from 134.332 to 31.763 ms on the same saved-world sea encounter. The old and
new packages use the same no-capture driver with `--grounded-pacing`,
`--blast-only-timing`, `--water-edit-response` and `--water-no-captures`.
On the new package the first and second grounded laps contain 4/602 and 3/602
frames over 20 ms. Each late frame occurs alone, and neither lap has a frame
over 33 ms. Both versions traverse 26.7 m each way with a turning view. Walking
precedes equip, so the between-run variation does not establish a causal walking
improvement. Sea / lake / pickaxe water response takes 155.545 / 214.212 /
172.746 ms from terrain publication. Lake-blast p99 is 17.840 ms in this run.
All 74 PX9 behavior checks pass (`091351428429Z`). The avatar retains its own
corrected mesh during play, and the load/duplicate cost moves into world setup.

`091739281463Z` records a separate instrumented package run. A read-only Windows
process-thread observer sampled the owned process's earliest-created thread
2,286 times (10 ms requested interval) into `main_thread_samples.csv`. Matching
the wall clock to the four longest lake frames, all 15 samples inside them show
Running. Each frame includes 30.8–37.2 ms of conservation snapshot work, with
31.25 ms of main-thread CPU accumulation at the OS counter resolution. These
samples cannot reconstruct every scheduling transition. Buckets publish in
38.3–48.7 ms, but this run **fails** one of 22 lake contact probes after bucket
interruption, at (688.191, 44.14063, 770.5733). Keep that geometry result open
independently of equip timing. The explosion-only run and full source run passed
their probes. No contact tolerances or water runtime code changed in this fix.

An unobserved full repeat (`091856930220Z`) confirms the same missing contact
at the same coordinate. First handgun equip takes 29.191 ms, buckets 34.597–
49.897 ms and sea/lake/mining response 145.119 / 227.484 / 145.525 ms. On the
two grounded laps, 3/602 and 2/602 frames exceed 20 ms, with zero over 33 ms.
The repeated contact failure keeps overall water acceptance open.

The November 20 frame-pacing investigation uses Cedar_Vale, an isolated render
desktop and a read-only game session. On the original package (`090919214690Z`),
the 60 FPS grounded turn-and-walk route crosses x=1856 and returns to within a
metre of its starting point. The first and second ten-second laps respectively
have 44 and 7 frames over 20 ms, none over 33 ms, and longest runs of 5 and 2
consecutive frames over 20 ms. First handgun equip takes 134.332 ms. The old
package also misses the 250 ms lake response target in this run (291.527 ms).

The candidate prepares the player-specific corrected hand skin during world
loading, retaining the ordinary material, animation, attachment and restoration
paths. In the instrumented source comparison the first equip drops from 171.872
to 33.317 ms. The timed preparation/adapter portion drops from 124.696 to 2.335 ms.
In that same candidate run the four slowest lake frames include 28–33 ms each
of test-only save serialization for conservation assertions. The separate
`--blast-only-timing` measurement excludes the four intervening bucket actions
and their assertions. Full correctness runs retain them. Windows denied the
kernel scheduling trace (`CPU.Light`, `0xc5585011`), so wait versus runnable
time in the remaining hitches is still unassigned. Evidence is under
`reports/checks/20261120T090454969528Z`, `090725457603Z`, and `090919214690Z`.

[Combat CPU work after the human playtest](combat-cpu-2026-11-13.md) records native
skin baking from exact offline packets, removal of redundant animated hit areas,
and debris-free corpse restoration. Median controlled arm severing falls from
8.605 to 3.852 ms; combat p99 remains 19.434 ms. The original large process stalls
and sustained 60 FPS headroom remain open.

[Next-tick destruction implementation](next-tick-destruction.md) records the
accepted 25% headroom / 256-barrel deadline and the first measured failure:
all triggers accepted, only one explosion started by the next tick, terrain still
pending. Bounded event tracing, verified trace archival and a native block/damage
store boundary are implemented. Building compound retirement is about four times
cheaper in the dense slice comparison; normal gameplay still misses frame-tail
targets. The full terrain/building publication redesign remains in progress.
The 96-slot debris pool is implemented and headless-tested but remains opt-in;
the user deferred foreground qualification. The expanded coalesced publication
test fails at 59.100 ms, dominated by field editing and mesh work. Bounded GPU
stage gaps now extend the existing opt-in rolling trace; GPU and overall FPS
acceptance remain open.
Native cohort preparation and exact mesh-shading height reuse now preserve 14
byte-level output hashes. Field-only median falls to 8.477 ms; actual Jolt
publication improves to 27.738 ms but still fails the next-tick gate. These paths
remain qualification-only; ordinary scheduling and installed gameplay are unchanged.

[World/player headroom and terrain retirement](world-player-headroom-2026-11-10.md)
records the valid installed baseline, renderer gap, rejected detached-preparation
experiments and the retained retirement-only fix. Component/publication checks
and installed gameplay pass. Walking p99/max is 20.525/22.202 ms, but a
39.991 ms renderer stall remains; stable headroom is not achieved.

[Ground-cover render selection](render-selection-2026-11-10.md) accounts for
3.287 ms in a valid slow walking frame. Direct native layout traversal reduces
the isolated debug median 772 to 478 us with unchanged visible page counts,
payloads and limits. Debug/release regressions pass and native DLLs are installed.
The first world attempt lost focus and remains rejected; the subsequent installed
walking/destruction/save check passes. Remaining draw/physics stalls and stable-FPS
acceptance are still open. See the comparison record before claiming whole-game gains.

[Storage audit](storage-audit-2026-11-10.md) confirms accumulated development
outputs: 22.67 GiB reports and 5.41 GiB across 113 FPS fixture slots. The launcher
now reserves clone/report space before writing anything and retains the approved
2 GiB floor. [Verified retention](../../docs/DEVELOPMENT_RETENTION.md) archives
receipt-owned captures/builds and bounds new output. Completed cleanup covers
161 worlds, 11 frozen builds, 12 regional caches and four worktrees: 49.749 GiB
net logical file bytes reclaimed, 50.490 GiB volume free, all development budgets
passing. The project-only GitHub backup has 55 remotely verified volumes and a
complete-world download/reconstruction check. [Final receipts and safeguards](../../docs/DEVELOPMENT_RETENTION.md)
preserve saves/evidence; the remaining renderer stalls are still open.

[Canopy snapshot stalls](canopy-snapshot-2026-11-10.md) are confirmed in normal
fullscreen walking: main-thread snapshot preparation reaches 5.333 ms. A native
buffer removes repeated dictionary traversal while preserving exact shadow-mask
bytes. Debug/release checks and foreground 88 m walking/destruction pass; snapshot
median falls 4.872→0.074 ms. Whole walking max remains 22.989 ms, so stable FPS is
not achieved. Installed foreground gameplay and recorder-off checks pass, with
0.061 ms median canopy preparation in the packaged trace. Remaining 42–43 ms
frames include a 31.262 ms draw interval with little additional main-thread work;
renderer wait attribution and terrain staging/LOD costs are the next targets.
The subsequent diagnostic narrows one stall to a 14.670 ms early-scene marker gap
with unchanged occluder state. It does not isolate the exact call or establish a
fix; verbose profiling also introduces an unresolved larger-delay observation.

[Shared animation cache correction](animation-cache-2026-11-10.md) removes
same-value writes that invalidated all residents' animation caches. The old/new
capped world pair reduces settled physics median 2.612→1.929 ms; behavior,
pose, grounded walking and destruction checks pass in source and the installed
package. A separate 49.358 ms source rendering-heavy frame remains unresolved;
the installed walking capture reaches 25.243 ms. A recorder-off control still
reaches 24.462 ms walking and 26.749 ms after destruction. This is not stable-FPS
acceptance; the later canopy checks add verified fullscreen and 88 m movement.

[Rendering API diagnostic](render-api-diagnostic-2026-11-10.md) adds explicit
driver selection to the test launcher with runtime verification. Its first D3D12
capture does not establish a driver advantage; production remains Vulkan.

[Approved pacing policy, 2026-11-10](approved-pacing-2026-11-10.md): the user
reaffirmed the foreground cap, VSync and background cap. The uncommitted limiter
experiment and its changed test expectations were reverted; it never entered
the installed package. Remaining draft optimizations need normal-policy world
validation. Uncapped capacity measurements do not establish stable gameplay.

Latest source correction: [terrain publication budget boundary](terrain-publication-budget-2026-11-09.md)
prevents a completed collision-preparation unit from immediately starting the
atomic swap after its slice is exhausted. The old complete surface stays live;
an ample-budget batch still publishes in the same call. The new regression fails
on old source and all 50 assertions pass with the correction; coverage and recovery
checks also pass. The correction is now installed and the normal-world three-barrel
fixture passes; isolated edit latency and broader rendered continuity remain open.

Latest world fix: [native forest/boulder invalidation](destruction-owner-bounds-2026-11-09.md)
replaces repeated owner scans during local destruction with exact native bounds
queries. The same-package control reduces forest/boulder callback medians from
1.036/0.852 ms to 0.011/0.012 ms while preserving all damage, 96 physical debris
bodies and normal retirement. The real three-barrel default-world fixture and
native/adapter parity checks pass. Whole-frame stalls, collapse, terrain publication,
rendering waits, pursuit and endurance remain open; the report retains rejected
pacing controls and separates test setup from gameplay timing.

Earlier rendering fix: [skip unchanged shadow updates](shadow-updates-2026-11-09.md)
removes redundant native state submissions that queued later renderer work.
Nearby candidate/old/candidate controls reduce selected-frame drawing median
from 13.890 to 6.449/5.311 ms, with geometry, coverage and shadow policy retained.
Debug/release shadow and rendered-partition checks pass; sixteen source/package
views were inspected. A new trace interval separates physics callbacks from
subsequent engine/queue/synchronization work. Both packaged save/shutdown runs
are clean, and all 2,980 traced physics segments close. The recorder-off package
still reaches 24.696 ms outdoors; source arrival/settled tails do not establish
general nonregression. Hardware clocks differ, so total recorder overhead remains
unisolated. Rendering, physics, destruction, pursuit and endurance remain open.

Latest diagnosis: [terrain collision publication](terrain-collision-publication-2026-11-09.md)
measures actual live-body attachment, which the old resource-setup timer omitted.
The 144-check fixture preserves all triangles and distinguishes cold/reused
shapes. A four-run 1024/512/512/1024 default-world comparison now rejects a size
change: shorter typical attachments do not establish improved frame tails, and
resident shape counts increase. All four save/shutdown checks pass without leak
diagnostics; eight views were inspected. A default repeat still reaches 25.081 ms
outdoors while terrain staging stays below 0.139 ms. Production remains at 1024;
physics, rendering/draw waits and total recorder overhead are the next targets.

Latest source follow-up: [native world callback attribution](native-world-process-2026-11-09.md)
separates block residency/upload/collision/occlusion, distant model pages and
pooled lights. The real-world run exposed and fixed late block-owner attachment;
all three providers then capture 6,061 current gameplay frames. Source fixtures,
save/shutdown and eight inspected views pass their scoped checks. A 34.638 ms
frame spends just 0.056 ms in these callbacks; physics, terrain publication and
rendering remain the next targets. Contended timing is not an FPS comparison.
The merged export now passes installed provider/save/shutdown gates across 5,226
frames. A clean sequential recorder-off control still has outdoor p99/max
17.169/27.356 ms. All eight installed images were inspected; bake outputs remain
unchanged. Total recorder overhead, endurance and stable 60 FPS remain unqualified.

Latest: [render-stage attribution](render-stage-attribution-2026-11-09.md) adds
shared render-setup timing and optional bounded device CPU markers in source.
The analyzer correctly maps delayed markers to earlier draw intervals. A 9.409 ms
ordinary-view gap narrows one cost to 3D scene setup; independent draw/before-process
stalls remain. Source recorder/analyzer checks and the installed marker-availability,
save and shutdown gate pass. The matching package includes all 14 native DLLs;
no FPS improvement is claimed for instrumentation itself.

Whole-world follow-up of that ordinary control also isolates travel selection
(cover native p99/max 2.092/2.881 ms) and synchronous surface-result handling
(p99/max 1.988/2.833 ms). Rendering, native streaming/publication and remaining
physics work are the immediate investigation targets; pursuit is one workstream.
These overlapping timers are not an additive budget. Dense destruction and
long-session memory remain required acceptance gates, not deferred successes.

Native cover selection now replaces temporary per-page trees with contiguous
membership arrays. Debug/release placement and rendered partition-continuity
checks pass. One clean old/new pair changes active-selection median 2.058→1.699 ms
and sweep p99 22.346→18.641 ms. All six outdoor comparisons and four installed
captures were inspected. Arrival p99 slightly worsens and final residency differs
by 61 of roughly 68,000 records; general frame-time nonregression remains open.
The first contended sample is excluded. The change is installed and still leaves
independent ~30 ms process/draw stalls, destruction and endurance work.

[Native building occlusion](block-occlusion-2026-11-09.md) reduces the
indoor rendering CPU median from about 5.2 to 2.7 ms in the installed package,
with unchanged visible room geometry. Native lifecycle, destruction, paging,
release and three installed save/shutdown checks pass. Outdoor CPU overhead is
0.18–0.26 ms in installed comparisons; uncapped sweep median/p99/max is
7.647/17.792/34.616 ms. Typical capacity does not establish stable 60 FPS. The
report retains corrected visual-reading and screenshot timing errors. World/player
physics, draw waits, outdoor policy and long-session stability remain open.

[Native structures save capture](structures-save-capture-2026-11-09.md)
moves encoding to the ordered worker. Two packaged captures take 0.782/0.790 ms
versus 7.068–11.572 ms for the legacy provider; exact-data, partial-region and
shutdown checks pass. Whole-frame tails remain variable, including substantial
physics/draw costs and a long wait; the final control overlaps another checkout's
import. Broader world/player pacing and long-session stability remain open.

[Frame-phase CPU work and hardware controls](phase-work-2026-11-09.md)
separate CPU-heavy physics from long draw intervals. Recorder-off gameplay still
has >32 ms frames and ~15 ms GPU work; NVIDIA reports software power/thermal
limiting during that control. Save, physics, rendering and cold pursuit remain
open; no stable-60-FPS claim is made.

[Native route-water footprints](navigation-water-batch-2026-11-09.md)
retain every hazard sample while removing repeated engine-call crossings. The
release comparison preserves all paths and uses 38% fewer thread cycles; saved
tower hazard time falls about 84%. Cold pursuit still takes seconds, and waits,
rendering and an existing cut-cell fixture failure remain open.

[Bounded model and door updates](navigation-model-invalidation-2026-11-09.md)
preserve the graph through actual door destruction and reduce the selected
same-path replan work by 65%. The saved tower passes with all 200 files unchanged;
cold planning, broad/unbounded owner events and frame tails remain open. Per-pass
thread CPU/cycle evidence now accompanies profiled navigation. This extends
[local graph invalidation](navigation-local-invalidation-2026-11-09.md).
[Native cover draw partitions](native-cover-partitions-2026-11-09.md)
retain 74,320 instances while the first integrated arrival GPU median falls from
12.456 to 7.459 ms. Outdoor views, native ownership/continuity and packaged
save/shutdown have scoped verification. Increased travel selection cost, a failed
legacy interaction fixture, slow pursuit and intermittent stalls remain open.

- Status: Improved-partial; 60 FPS with headroom remains open.
- Updated: 2026-11-09. Initial baseline: `5bfe87f4`; maintenance: `304206cc`; readiness: `87afcdfe`.
- User review: Not reviewed. No visual quality reduction intended.

Resource follow-up: [4 GiB GPU / 5 GB content targets and cache policy](../../docs/RESOURCE_BUDGETS.md).

Latest [implemented world/player foundation](foundation-2026-11-09.md): native
destruction batches, exact baked debris collision, native water snapshot sharing,
first-person preparation and worker resource validation are implemented. Actual
64-block destructive calls now cost 0.8–2.1 ms per batch; default-world arrival
223.6 → 26.6 ms. Rendering, later physics/draw stalls and zombie route latency
remain open. The audio export boundary is repaired; package validation is recorded
in the linked evidence. Follow-up fixes the tower's aligned-riser rejection and
native map-decoder worker ownership. A remaining packaged leak was traced to
Dictionary move assignment in the pinned bindings; all native modules now use
the repair, with zero of 80 wrappers retained versus 48 before and four clean
serial packaged save/shutdown runs. Cold planning
still takes about 18 s in the fixture and 35–45 s in the host; point-light shadows
cost about 5 ms and independent draw/scheduling stalls remain. The final ordinary
long control has p99 27.096 ms; a 480 ms interval in the profiled run has no proven
cause and did not recur in that control. No graphics or gameplay limit was reduced.

The [zombie geometry follow-up](anatomy-geometry-2026-11-09.md) removes a measured
46.603 ms first-admission mesh readback using the exact inherited mesh data in a
compressed binary cache. Source anatomy setup is now 2.307 ms in the first repeat;
first-use hit areas and later rendering/planning stalls remain open. Independent
geometry, combat, rest and release checks guard visual/gameplay parity.

[Navigation query profiling and support reuse](navigation-query-cache-2026-11-09.md)
now preserve exact ray answers in a bounded 3 MiB native cache. The fixture avoids
50.36% of rays with all eight paths unchanged; the saved tower still passes its
round trip, but return planning remains about 50 seconds and full-host timing is
mixed. Rolling captures retain every navigation tick before a rendered frame.

[Ground-cover render partition diagnostics](cover-render-partitions-2026-11-09.md)
identify a major rendering cost: whole 32 m cover batches participate in nearby
light shadows. Exact 16 m prototype partitions reduce stationary GPU medians
from about 12 to 7.5 ms and point-shadow buckets from 4.3–4.5 to 1.36 ms.
A full-detail control also improves. This report records the test-only prototype;
the native follow-up above implements its production counterpart. Broader
walking/driving visual checks and draw waits remain open; stable 60 FPS is not
established.

Earlier [fresh-default-world / rolling-trace investigation](rolling-trace-2026-11-09.md):
normal Frontier expedition generation completed; first-person depth activation,
arrival PNG decoding, first zombie admission, parked-prototype preparation and
save capture are now localized. Opt-in [rolling capture](../../docs/FRAME_TRACE.md)
is implemented in source; stable 60 FPS/headroom and independent presentation waits
remain open. Its audio package blocker and old-pack limitation are historical;
the implementation report tracks the repaired boundary and new checks.

Earlier [diagnostic playtest, 2026-11-09](playtest-2026-11-09.md): current source
still fails pacing gates on a populated road fixture. Capped walking/sprinting/
jumping p99: 21.70 / 23.10 / 22.25 ms; maximum 48.08 ms. Uncapped movement
improves but retains an early-idle 68.10 ms outlier. Rendering/presentation waits,
first-use shader/contact work and main-thread streaming/NPC bursts need separate
attribution. Diagnosis only; no runtime/settings change or universal fix claimed.

Cleanup recovered 53.3 GiB net, leaving 54.2 GiB free; the 100 GB goal is not met.
The original 2 GiB recognized-cache quota, 423 MB content and walking-memory gates
pass. World data/history/evidence remain intact. [Resource evidence](resource-budget-evidence.json).
The user raised the provisional terrain-cache quota to 3 GiB on 2026-10-28;
historical receipts are unchanged. Other resource thresholds stay the same.
RAM thresholds remain provisional and physical 4 GiB hardware remains unqualified.

## Movement stall isolation — 2026-11-01

### Async save completion versus optional cache work

The quest integration fixture exposed save-return delay: four five-second waiting
reports despite 1.7–1.8 s durable publication. Idle cache accounting admitted its
next slice while an asynchronous save remained reserved, postponing the worker's
completion delivery. One guard now gives that reservation priority; accounting
resumes after publication. No timeout, data validation or cache-budget reduction.
The deterministic regression fails before and passes after
(`reports/checks/20261101T162058530655Z`, `20261101T162121166420Z`); all 15 async
save barriers pass (`20261101T162123590207Z`). On the same owned world, completion
now measures 2.332 s including 2.070 s publication and 10.409 ms main capture;
the new 620-byte quest component contributes 11 microseconds. Source evidence:
`reports/quests_world/20261101T162547622901Z`, 10 checks. Matching package generation/
fresh-process restore passes 25 + 10 checks at
`reports/quests_world/20261101T165251331454Z`: three save completions 1.844–2.200 s.
The guard is installed. This fixes the reproduced priority defect, not all storage latency
or the separately retained gameplay frame-pacing failures.

- Kept the user's Legion Quiet Mode, graphics, vegetation density, physics solver
  and production 60 FPS/VSync settings unchanged. The user explicitly declined
  removing the FPS cap after the diagnostic comparison. Saves remain read-only.
- Confirmed synchronous zombie-ready logging costs up to **9.644 ms** per call.
  Lifecycle chatter and terrain-hitch console output now require `--verbose`;
  errors, warnings, stage signals and optional interaction traces remain available.
  Measured zombie admission falls from **13.475 ms** in that control to
  **4.071 ms** in the first installed check.
- Terrain delivery previously drained every completed vegetation callback in one
  frame. Background surface replies now share a **1 ms soft gameplay budget**,
  retain FIFO/revision identities, and count toward query admission backpressure.
  Mining, targeting and other non-surface replies go first. Initial loading uses
  the existing terrain-build budget. A single callback is not preemptible.
- Surface-reply frame cost falls from **5.950 ms** in the instrumented control to
  **2.870 ms** in the first installed check. Backlog peaks at six; recovery has
  **100/100 requested cover cells**, with no density/range reduction.
- A repeat caught a **272.535 ms** mining contact, including **243.289 ms** of
  worker queueing behind a background mesh with a **163.668 ms cache write**.
  Gameplay previously cleared the worker input-priority flag. Windup/recovery
  now defers optional writes without pausing vegetation streaming; completion
  and cancellation release priority. Already-started OS I/O is not preempted.
- The focused installed check completes **24 contacts at 22.671–29.497 ms**, with
  worker queueing at most **0.113 ms**, 22 physical jumps and **6,218/6,218 focused
  frames**. It still fails the strict frame-pacing gates; this is not a universal
  mining-latency guarantee.
- Hidden, collision-disabled terrain roots now enter the scene before bounded
  piece preparation, rather than attaching a populated subtree all at once.
  Source comparison: attachment peak **4.520 → 1.535 ms**, staging-frame peak
  **6.298 → 3.868 ms**. Publication remains atomic. That run has 24 successful
  contacts at **23.016–56.123 ms**, so the slower contact is retained too.
- Added opt-in native main-thread work counters and callback timings. Raw CPU
  cycles are not elapsed time; Windows CPU-time readings are quantized. Uncapped,
  mailbox, cap-only and VSync-only runs are diagnostics, not production settings.
- Regression checks: 24 delivery/priority/hidden-preparation assertions, 71 resource
  checks, 33 population checks, 24 actual mining/building vegetation checks,
  74 terrain-tool checks, six Python timing-gate tests, native debug/release builds
  and the export/building-standard checks pass.
- Final updated pack: **6,217 frames, 24 changed contacts at 22.352–34.203 ms,
  22 jumps, 100/100 requested cover cells**; attachment peak 0.237 ms, sampled
  private RAM 3.62 GiB / dedicated GPU 1.40 GiB. This final check is off-screen,
  not another user visual review, and still fails the strict timing gates.

Still **not universally stutter-free**. At the retained 60 FPS cap, focused
walking/sprinting/jumping p99 is **22.741 / 27.526 / 25.385 ms**. The longest focused
interval is 37.686 ms, including 21.948 ms in the drawing interval; GPU time is
6.27 ms with no pipeline-compilation count change. This is not enough to identify
the driver/OS/engine wait. Process-start cadence is steadier than draw-end cadence;
do not claim that the software limiter itself is proven faulty.

Removing only the software cap passes every timing gate in a separate **11,863-frame,
fully focused** installed diagnostic. The user did not watch the comparison and
prefers 60 FPS to avoid extra GPU power, so **that mode is not shipped as a fix**.
Mailbox and disabling VSync with the cap retained do not solve the gates either.
Historical 80–370 ms stalls remain unexplained by mere non-recurrence. Dense
settlements, caves, driving/endurance and subjective movement remain unqualified.

Retained non-passes: an initial harness naming error; a preparation fixture invoked
before SceneTree startup (corrected and rerun); the legacy input suite cannot
capture a mouse in headless mode; the legacy partition probe assumes an admitted
single-mesh partition, but current brick containers reject it. Paired source and
pre-incremental-attachment pack probes confirm that rejection in both builds.
These old fixtures need adaptation before use as regression gates, not assertions
silently removed from passing tests.

Return with 60 FPS presentation/CPU-wait attribution, repeated focused runs and
dense/cave workloads. Preserve failures; do not substitute average FPS or an
uncapped result. [Comparisons, exact builds and retained failures](movement-stutter-evidence.json).

## Mining contact and ordinary movement — 2026-11-01

- Reproduced first-hit presentation blocking ready terrain publication. In the
  uncontended original-effects control, effect construction takes **62.407 ms**;
  first contact-to-draw is **88.438 ms**. The initial 219.940 ms exploratory hit
  overlapped another test workload and is not a clean speedup baseline.
- Prepare the selected effect meshes and motion materials during existing world
  initialization, not on the first impact. Emitters remain lazy and bounded;
  no fake hits, early damage, extra particles or visual-quality reductions.
- First installed run: effect dispatch **0.238 ms**, first contact-to-draw
  **42.493 ms**, all 24 changed contacts **20.892–42.493 ms**, 22 physical jumps.
  A prepared source run also completes 24 strikes at **22.92–31.52 ms**.
  These are contact/publication timings, not mouse-click-to-photon latency.
- The new repeatable workload retains ordinary physical walking, sprinting,
  jumping, AI, foliage and authored pickaxe contact. Its test-only initiation
  bypasses mouse capture/input debounce; production targeting, edits, collision
  publication and rewards still execute. Fixture saves are read-only.
- **Movement is not fully fixed.** Installed walking p99 is 23.513 ms; sprinting
  27.170 ms; jumping 25.432 ms. A 370.927 ms sprint interval spends 357.876 ms
  before the process callback; measured GPU time is 8.219 ms and there is no
  shader-compilation counter change. Its cause is not established. Another
  63.871 ms walking frame includes a 42.225 ms zombie-population update.

All timing failures remain failures: the command prints functional and performance
results separately; `--require-gameplay-performance` also fails its exit status.
The first installed trace reaches the old 6,000-frame cap during recovery; the
driver now allows 12,000 and fails explicitly on truncation. Full repeats retain
6,193 and 6,219 frames, including all eight recovery seconds. Across three pack
runs, **72/72 hits change terrain** and **65 physical jumps** complete. First-hit
latency is **25.967–42.493 ms**. The second run still catches **107.783 ms**
sprinting (87.702 ms in population update) and **80.405 ms** jumping. The final
callback-instrumented run peaks at 37.492 ms without a production change: that
non-recurrence does not fix or explain earlier spikes. Complete results,
exact hashes, retained harness failures and resource checks are recorded in
[gameplay evidence](gameplay-evidence.json). No universal 60 FPS claim.

Reproduce: `python tools/profile_runtime.py --slot recipe_generated_4644d8cfc8f97e43 --gameplay --pack --require-resource-budget`.
Run without competing Godot processes; it does not capture the desktop pointer.
The source/packaging checks preserve pre-existing editor import settings and the
icon receipt byte-for-byte; the export uses verified BG5 import settings.

Six Python timing-gate checks, 171 cover assertions, native page compaction,
both effect styles, 24 rendered block/mining continuity checks and 74 six-tool /
large-edit / persistence checks pass. Packaged gameplay peaks around **3.57 GiB
private RAM / 1.40 GiB dedicated GPU**; installed content is **476.3 MB**, within
current sampled budgets, not proof of compatibility with every 4 GiB GPU.

![Native excavation with surrounding grass retained](images/gameplay-mined.png)
Packaged temporary-world regression, not a player save. GPU packet readbacks and
screenshots affect its displayed FPS; it is visual/correctness evidence only.
[Road playtest arrival](images/gameplay-arrival.png) and
[existing particle appearance](images/gameplay-effects.png) were also inspected.
Image sources, hashes and captions are in the evidence receipt.

Return with engine/physics/scheduling attribution for the pre-process stall,
zombie admission breakdown, foreground human playtesting, cave/ore/continuous
digging, long-session and weaker-hardware runs. No persistent post-jump slowdown
is demonstrated by these short routes; that does not exclude the player report.

## Collision readiness and actor state — 2026-10-29

- Loaded-model collision queries now prune a native bounds tree instead of
  scanning every loaded region. Exact compound/body checks stay unchanged;
  edits, admission, retirement, proxy changes and reload update the index.
  At the 4,096-group cap, node payload is 352 KiB per collection, plus allocator
  overhead. Incremental retirement also drains the old index incrementally.
- Zombie awareness reads native `state(id)` instead of building full route
  diagnostics every tick. Full diagnostics remain available; optional phase
  profiling is off during ordinary play. No AI, rendering or save rules changed.
- 2,048 readiness queries / 4,096 loaded regions: **37.564 → 1.179 ms**.
  Signed 3D groups **40.520 → 1.363 ms**; extended proxies **34.657 → 0.609 ms**.
  These are synthetic query batches, not whole-frame or city timings.
- 10,000 same-route state reads: full diagnostics **56.675 ms**, lightweight
  state **3.074 ms**; local/regional state equality checked through mutations.

Same disposable seed-1703 road, 248 m walking, 1080p/60 cap, RTX 4050 Laptop.
Baseline is source `87afcdfe` with profiling only; both final runs use the same
installed pack. AI/planning work is not lockstep; retain both repetitions:

| Mean CPU work per update | Before | Installed | Repeat |
| --- | ---: | ---: | ---: |
| Zombie residency/readiness | 0.2120 ms | 0.1146 ms | 0.1228 ms |
| Zombie perception/intent | 0.1477 ms | 0.1062 ms | 0.1138 ms |
| Zombie route planning | 0.1852 ms | 0.5043 ms | 0.3202 ms |
| Whole zombie update | 0.6328 ms | 0.8161 ms | 0.6511 ms |
| Whole-frame p95 | 19.940 ms | 20.089 ms | 21.085 ms |

Readiness and state-reading work improve, but **no total zombie-update or frame
speedup is demonstrated**: the final runs perform more route-planning work.
No density/distance/quality reductions. Both pack runs preserve the save hash,
capture no mouse and pass resource gates; peaks up to 3.88 GiB private RAM /
1.65 GiB dedicated GPU. Installed content 422.7 MB; both native builds rebuilt.

- **721 assertions across 11 runs pass**, plus export/native-hash smoke and
  both packaged walking checks. Includes 100,000-instance admission, edits,
  compound collision, retirement, reload, ground cover and zombie behavior.
- Existing regional-navigation tower/storey fixture fails the same two checks
  on old `87afcdfe` and current code. Not fixed or hidden: inspect its geometry,
  support and route trace, then require full fixture and real floor-to-floor travel.
- One admission run exceeded its timing gate (6.114 / 18.949 ms); the unchanged
  retry passed at 0.489 ms maximum. Cause remains unestablished; both retained.
- Rejected additional exclusion rewrites: one regressed a dense group from
  20.163 to 208.893 ms; batching still regressed small cases. Original exclusion
  code retained. Intermediate profiles are not final performance evidence.

[Measurements, hashes, tests and retained failures](readiness-evidence.json).
Dense per-object collision checks, publication, planning variability and earlier
endurance/cold-arrival/hardware/stall requirements remain open.

![Before loaded-readiness optimization](images/readiness-before.png)
Baseline `87afcdfe`, seed 1703: 2,963 trees / 376 owners.

![Installed loaded-readiness optimization](images/readiness-after.png)
Same road route and counts; camera/wind differ slightly. Engineering inspection,
not user visual approval. Saves and generated content are unchanged.

## Maintenance pass — 2026-10-29

- Native terrain planning reuses validated state for over-budget eviction, protecting
  the newly selected coverage. Unchanged cuts no longer rebuild collision columns
  or revisit scene entries; visible mesh replacements and reload invalidate reuse.
- Vegetation exclusion reuses the existing unavailable-model bounds tree, with
  per-candidate pruning and first-overlap exit. No extra spatial index or background
  scan. Existing conservative bounds, authoring, streaming and save rules remain.
- Same disposable seed-1703 save and 248 m route, 1080p/60 cap, RTX 4050 Laptop:
  mean terrain schedule/cut/evict **1.923 → 1.149 ms/update** (40% less CPU);
  idle **1.716 → 1.011 ms**. These are subsystem costs, not frame times.
- Synthetic 4,096-region exclusion: 1,024 two-candidate batches **21.017 → 0.875 ms**;
  signed axes, sparse coordinates, extended meshes and transforms pass too. This
  is in-memory query cost, not disk streaming or whole-city performance.
- **1,379 assertions + 15 Python checks pass**, plus packaged walking, native-hash
  smoke and resource gates. Source snapshot hashes stay unchanged, zero mouse
  captures. Both native configurations rebuilt; installed content 422.7 MB,
  observed pack peaks 3.89 GiB private RAM / 1.65 GiB dedicated GPU.

Walking frame p95 **20.035 → 20.168 ms**: no demonstrated whole-frame improvement.
The GPU, visual settings, density and distances are unchanged. Remaining costs
include surface-result publication and zombie updates; the historical unexplained
199 ms stall is not claimed fixed. Maximum-city, cold-arrival, loading/generation,
mining endurance and weaker-hardware qualification remain open. Resume with matched
frame traces and finer stage attribution, not reduced visuals or loosened budgets.
[Exact measurements, hashes, tests and rejected trials](maintenance-evidence.json).

![Before maintenance optimization](images/maintenance-before.png)
Baseline `304206cc`, road arrival: 2,963 trees / 376 owners.

![Installed maintenance optimization](images/maintenance-after.png)
Same route and counts; inspected for regressions, not user-approved or pixel-identical.

## Changes

- Forest residency refreshes only when its cell/radius/limit changes; settled
  forests skip full-owner searches. Edit resampling and reconciliation still run.
- Ground cover skips settled scheduling and obsolete constant-density scans.
  Density, draw distance, shadows and bounded retirement remain unchanged.
- Native terrain planning computes requests and coverage from one validated
  state, rather than decoding the same dictionaries twice. No cross-frame cache.
- Static collision readiness uses the existing unloaded-region bounds tree,
  including transformed extents and empty-region handling. Structure queries
  reuse the registered model array instead of allocating it on every call.

## Measurements

Same seed-1703 disposable save, approximately 248 m of actual walking along the
same asphalt route; 8 s idle, 45 s walking, 8 s recovery. RTX 4050 Laptop GPU,
1920×1080, 60 FPS cap, offscreen/no mouse capture. Saves unchanged. AI and timing
are not lockstep; these are scoped samples, not a general FPS guarantee.

| CPU work | Before | After |
| --- | ---: | ---: |
| Forest scheduler, mean walking frame | 202 µs | 79 µs |
| Forest scheduler, mean idle frame | 135 µs | 4 µs |
| Ground-cover coordinator, mean walking frame | 181 µs | 153 µs |
| Terrain schedule/coverage/eviction, mean update | 2.20 ms | 1.93 ms |
| Native request + available-coverage microbenchmark, median | 0.324 ms | 0.219 ms |
| 2,048 collision queries against 4,096 unloaded regions | 43.37 ms | 0.66 ms |

Walking frame p95 was **21.48 → 22.20 ms**, so this is not a demonstrated overall
frame-p95 improvement. A single 199 ms baseline interval did not repeat in the
first updated run (37.5 ms maximum); its cause is not established or closed.
GPU cost is not optimized by this change.

Installed-pack repetition: 248.18 m walked, forest 76 µs/frame, cover
137 µs/frame, terrain update 1.94 ms; frame p95 21.85 ms, maximum 43.64 ms.
Both native configurations build; export validates all 14 external DLL hashes.
The read-only source-save hash and zero-cursor-capture checks pass again.
[Packaged run and summaries](../../reports/runtime_performance/20261028T181805414845Z_packaged_roads/run.json).

[Baseline frames](../../reports/runtime_performance/20261028T175902800822Z_baseline_roads/frames.json),
[updated frames](../../reports/runtime_performance/20261028T180747834274Z_optimized_roads/frames.json),
[old-pack collision benchmark](../../reports/runtime_performance/old_pack_collision_retry/model_focus_discovery.json),
[new collision benchmark](../../reports/checks/20261028T181340947816Z/console.log).

## Verification and images

- 332 planner assertions, including fused/separate equality for stationary,
  targeted, travelling and navigation-interest cases over dirty/partial states.
  [Latest planner run](../../reports/checks/20261028T181803359516Z/run.json).
- 158 cover assertions: identical settled records, edits, harvest, partial and
  reversed replies, teleport retirement, reset and retry. Tree budget checks
  include idle, radius changes, reload, resampling and reconciliation.
  [Cover](../../reports/checks/20261028T181137770427Z/run.json),
  [trees](../../reports/checks/20261028T180714976009Z/run.json).
- 58 spatial-discovery assertions, 100,000-placement metadata reload, streamed
  terrain collision, density queries, vegetation support and edit recovery pass.
  [Metadata](../../reports/checks/20261028T180942617211Z/run.json),
  [terrain coverage](../../reports/checks/20261028T181326196848Z/run.json),
  [edit recovery](../../reports/checks/20261028T180945872140Z/run.json),
  [support](../../reports/checks/20261028T180947070513Z/run.json),
  [model regions](../../reports/checks/20261028T181959238763Z/run.json).
- Earlier failed harness runs are retained under `reports/runtime_performance`
  and `reports/checks`: bridge route accidentally started under its deck; old
  mocks/signatures and obsolete immediate-retirement expectations were corrected.
  The bridge trial is not a walking-performance baseline.

![Baseline road arrival](images/baseline-road.png)
Baseline arrival near (896, 57, 1500), seed 1703. 2,963 tree roots / 376 owners.

![Optimized road arrival](images/optimized-road.png)
Updated arrival on the same route with the same tree/owner counts. Camera
position and wind phase differ slightly; not a pixel-equality comparison.

## Remaining / reproduce

Run `python tools/profile_runtime.py --slot <disposable recipe_generated slot>`;
add `--pack` for the installed build. It rejects ordinary player-save names,
uses read-only loading, records hashes/timings, and removes only its own passed
temporary derived cache. Use a populated generated test fixture with asphalt roads.

Multi-hour walking/mining/driving, maximum cities, cold fast-travel and lower-end
hardware remain unqualified. Zombie phase timing is now available; return with
repeated frame traces and publication/planning attribution for the isolated stall;
do not treat an absent recurrence
as a fix. Loading/generation wall-time and GPU-bound rendering need separate
matched benchmarks before further changes. Preserve the same visual settings.
