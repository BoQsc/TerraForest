# Startup and saved-world browser latency

- Status: Improved-partial / complete source launch measured; post-reboot cold-cache test pending.
- Updated: 2026-12-13. First-UI changes build on `09974c9a`; earlier fixes include `83f09d30` and `39f97200`.
- User review: Pending.
- Symptom: Startup waits for save/photo work; filtering or changing worlds hitches. Quit can leave the last menu frame frozen.

## Browser Quit

On 2026-12-13 the [baseline on da7f62d8](../../reports/checks/browser_exit_20261212T225954032831Z/run.json)
left the Survey window fullscreen when the Quit click returned. The process
exited 229 ms after release during catalog loading and 211 ms after release
when idle. An active terrain preview could also block exit on a thread join.

[With the change](../../reports/checks/browser_exit_20261212T230140261695Z/run.json),
Godot reported a minimized window in the same click, in 10 ms and 7 ms
respectively. Process exit took 236 ms and 209 ms. These isolated Windows
runs measured window mode. Foreground review with a real generation or
photograph job is still needed to confirm perceived timing and clean exit.

The shared Quit handler in [worlds.gd](../../demo/worlds.gd) stops menu
updates, cancels pending loads and lets active jobs finish before exiting.
It skips the normal half-second status poll and catalog refresh. Closing to
the tray and in-world saving keep their existing behavior.

The [preview worker check](../../reports/checks/20261212T230310894512Z/run.json)
and [cancellation checks](../../reports/checks/quit_jobs_20261212T230657074806Z/run.json)
passed, but [a pending draw stalled](../../reports/checks/quit_jobs_20261212T230734537195Z/run.json)
when Windows minimized the game. Both diagnostic processes failed on forced
test shutdown. Quit now supplies an offscreen draw when an active job still
needs one. [Simulated generation and photo jobs and real preview loading](../../reports/checks/quit_jobs_20261212T230905720004Z/run.json)
then exited cleanly. The [combined regression](../../reports/checks/20261212T230850690469Z/run.json)
measured 8.22 ms for the click during a 300 ms worker and a simulated capture.
Run from TerraForest with the game closed.

```powershell
python tools/run_godot_check.py world_browser_responsiveness --isolated-render --timeout 20 --require "BROWSER_QUIT failures=0" -- --measure-quit
```

## Direct game startup, 2026-12-13

The normal Steam shortcut starts the project directly. The separate source
launcher's preparation timings below apply to a different route.

On the same machine, a fresh TerraForest.exe process launched the Survey menu
with Forward+, three existing saves and retained Windows and graphics caches.
The probe loaded the ordinary browser scene, waited for its first draw and
typed a filter key. Each run checked the resulting text on the next frame.
No world opened. All times are milliseconds.

| Measurement | Before, two runs | After, three runs |
| --- | --- | --- |
| Process start to first draw | 1781, 1703 | 1409, 1272, 1264 |
| Process start to successful input | 1786, 1707 | 1413, 1277, 1271 |
| Godot autoloads | 331, 354 | 53, 52, 51 |

[Baseline on 05f8a41c](../../reports/checks/menu_probe_20261212T223016905637Z/run.json)
and [comparison, final trials 7 through 9](../../reports/checks/menu_comparison_20261212T223615684690Z/run.json).
The median dropped from 1.75 s to 1.28 s. Engine setup also varied between
runs. The final probe additionally timed tab selection to draw after the input
measurement. Create world took 34–36 ms and Servers took 28–35 ms with
discovery offline. Both reopened in under 2 ms.

WorldSession loads joining, preparation and diagnostic scripts when requested.
The browser discovers addon descriptors once and attaches a live world context
only for menu providers. All five built-in designs keep the tabs available and
build the hidden panels on demand. The studio still constructs complete previews.
Opening a save no longer reads the creation form.

[Browser and preview checks](../../reports/checks/20261212T224445035723Z/run.json),
[theme, presentation package and Continue Last World checks](../../reports/checks/menu_contracts_20261212T224528013160Z/run.json)
and [server checks](../../reports/checks/20261212T224215115582Z/run.json) passed.
Godot still warns that direct image loading of the general_world.png fallback
may fail on export. Check the fallback in the next packaged browser run.
The gameplay startup index check already differed for held_item.gd and
developer_spawn.gd before this change and still differs only there. Reconcile
those dependencies with their owners before the next gameplay index refresh.

These are isolated desktop measurements. To qualify the full player experience,
repeat on a cold machine from the Steam shortcut through first usable input
and verify the exported build. The observations exclude Steam startup, network
response and entering a world.

## Images

![Saved-world browser after background reads](images/browser.png)

After: 1920×1080 source browser, Forward+, 299 existing saves. Selected photograph
is the existing Exploration_1703_596a160e preview. UI layout and thumbnail were
inspected; a still image does not demonstrate latency. Source/hash and retained
asset provenance are in [the manifest](images/manifest.json).

## Changes and verification

One read worker handles the catalog and thumbnail decoding; an eight-entry cache
avoids repeat reads. Stale refresh/selection results cannot replace current UI.
Generation scripts load on demand on the owner thread. Continue-last waits for
the catalog. Save files and full-resolution photographs remain intact.

Three alternating rendered source comparisons: median first browser frame
1.75 → 1.24 s, filter update 45 → 2 ms. See [timings, commands, passing checks and
limitations](../../docs/evidence/browser_responsiveness/README.md).

The earlier matching installed package passes all 42 browser assertions and the rendered
credits check. Normal source/package exploration-world create and restore checks
also pass. The numbers above remain source-run observations.

### Staged world entry — 2026-11-02

Play now paints its cover before warming an indexed dependency graph. Assets load
through the threaded resource loader; script groups remain on the owner thread.
World setup yields between real named stages; private forest asset work uses a
joined worker. Generation cancellation, single-window ownership, elapsed time and
the 94% generation handoff are preserved. No runtime source scan, extra process,
gameplay-HUD performance rewrite, FPS-cap change or power-mode change.
[Implementation contract](../../docs/STARTUP_RESOURCES.md).

Same read-only seed-1703 fixture, fresh processes, Forward+, 1920×1080, 60 FPS:

| Measurement | Previous installed pack | Current installed pack |
| --- | ---: | ---: |
| Largest opening frame interval | 5427.535 ms | 596.857 ms |
| Largest preview frame interval | 143.220 ms | 70.923 ms |
| Largest selector frame interval | 63.519 ms | 133.574 ms |
| Play callback | 5.312 ms | 11.955 ms |
| Entire harness duration | 26.417 s | 29.210 s |
| Sampled private commit / dedicated GPU | 3.257 / 1.372 GiB | 3.225 / 1.380 GiB |

Receipts: [previous](../../reports/menu_transition/20261102T115638944118Z/run.json),
[current](../../reports/menu_transition/20261102T121246298821Z/run.json) and
[stage samples](../../reports/menu_transition/20261102T121246298821Z/latency.json).
Both pass cleanup, zero mouse captures and unchanged saved-world hash. This is a
matched offscreen pair with warm OS/plan caches, not a statistical speedup claim
or foreground presentation measurement. Total time did not improve in this pair;
the large uninterrupted stall did. Resource-wait time is not blocking-frame time.

Current pack SHA-256:
`fcafbcee37ecb0eb33a94c7efcf162d0b93b2a8822064b09755167ad39a9360a`.
All 14 native files match source/dist; the user's executable is unchanged.
Normal packaged generation and durable reload also pass; see
[player notices](../player-notices/README.md). Source startup loading/cancellation
passes five assertions in `reports/checks/20261102T120319454199Z`.

Rejected whole-script-thread and individual-script warming trials leaked native
or script references on exit. Retain their evidence, notably
`reports/menu_transition/20261102T114701427873Z` and
`reports/frontier_expedition/20261102T114941576580Z`. The latter passed 190 functional
route assertions but failed shutdown cleanliness, so it is not an overall pass.
Grouped owner-thread loading replaces those approaches; final package checks
have no reported engine errors or leak warnings.

## Remaining / resume here

### Follow-through, 2026-11-02

The earlier "structure materials" label grouped actor/vegetation/pickup setup too.
Splitting it measured pickup initialization at 400 ms. The fixed pickup meshes
are now warmed through the authoring-time index; texture mipmaps are baked once,
byte-verified, and reused. Developer catalog construction yields between groups.
Graphical texture readback passes all 17 checks in
`reports/block_texture_bake_gpu/console.log`; startup/cancellation passes five in
`reports/checks/20261102T144302281206Z`, and atomic pickup initialization passes in
`reports/checks/20261102T144310741363Z`.

Installed pack `5b8c7c63...638920`: read-only seed-1703 test, 1920x1080 Forward+,
60 FPS, zero captures, clean teardown, unchanged world hash. Play callback 6.065 ms,
largest opening interval 309.931 ms, selector 91.150 ms, preview 93.063 ms; entire
harness 36.339 s. Pickup setup 62.685 ms, structure material setup 41.852 ms.
Sampled private commit 3.37 GiB / dedicated GPU 1.39 GiB, within configured budgets.
Receipt: `reports/menu_transition/20261102T144641939776Z/run.json` and `latency.json`.
This is another warm-cache/offscreen observation, not a matched statistical speedup
or reduced total-time claim. Resource/setup/restore calls still reach about 0.3 s.

Rejected broad literal-`load()` indexing leaked one RefCounted on shutdown:
`reports/menu_transition/20261102T141939119237Z`. Restricting the added warmup to
the explicit pickup catalog restores clean shutdown. Both this failed trial and
earlier failures remain evidence, not passing qualification.

Not instant: the previous package had a roughly 0.6-second opening interval. Its recorded main-thread
steps include structure materials (595 ms), menu construction (341 ms), terrain
initialization (296 ms) and first-person setup (260 ms). The forest phase's 591 ms
includes yielded worker waiting and is not itself a blocking-frame measurement.
An 8 ms soft budget cannot interrupt a single engine/native call. Return for
incremental native material/setup APIs or measured asset prebaking; require
matched repeated package timings, cancellation/clean teardown and foreground
review before calling entry seamless. Do not move scene-tree work onto workers.

The source launcher's icon preflight remains. Pause/inventory performance is
excluded from this task; existing HUD processing has not been redesigned.
Broader seeds, cold filesystem caches, repeated exported filter/continue timings
and user review remain unqualified. Saves and test evidence were not deleted.

## Reproduce / history

Open My worlds with a substantial save library, type in the filter, switch worlds,
refresh and use Continue last. The regression uses a unique disposable fixture
and checks saved bytes. Source benchmarks read the existing library without
opening worlds; no player save is overwritten.


## Generation photographs removed from the wait — 2026-11-03

Normal Generate & play now reaches control in 57.579–66.623 seconds across three
warm-cache exported runs (median 59.073), versus 86.535 / 95.697 seconds in two
matched before runs. The previous scene toured three photograph destinations
before publishing. Photos are now optional through My worlds → Create / refresh
photographs. Existing photos and canonical saves remain intact. Nearby arrival
validation, verified publication and the full playable-world readiness gates remain.
Saved-world reopening alone is unchanged at roughly 26 seconds in the paired test.

All 15 optional-photo browser checks pass, including cancellation during startup,
clean teardown, full-size PNGs, thumbnail refresh and unchanged saved bytes.
The initial map-UI warmup dependency and early-cancellation cleanup failures were
corrected; their failed receipts remain visible. Repeated full-control generation,
fresh-process opening, resource and export gates pass.
[Exact builds, timings, evidence and remaining work](../../docs/WORLD_STARTUP_ARCHITECTURE.md#optional-photographs-and-local-generation-validation--2026-11-03).

[After: inspected browser with an optional captured thumbnail](../../reports/startup_optimization/preview_photographs_20261103T000934Z/browser.png).
The image renders existing inventoried project assets in Godot 4.7.2 on an owned
benchmark world; no new external assets were imported. Its hash and scope are in
[the performance evidence](../../docs/evidence/world_startup_optimization/preview_results.json).
This still does not qualify cold caches, broader seeds, foreground frame pacing,
weak hardware or general world quality. Those remain open in the linked contract.

## First visible and responsive UI — 2026-11-26

The separate launcher now paints before starting preparation. Executable/native
hashing and log validation join the existing background work; Close responds immediately and keeps
the checkout lease until the active worker exits, without launching the next stage.
Godot rejects hiding its main window, so handoff and pending Close now minimize it.
The browser loads only its selected built-in UI design. Custom designs retain
full discovery. Last-played dates come from the catalog worker, removing metadata
file reads from drawing. Invalid selections return empty details.

Matched source observations, Godot 4.7.2, RTX 4050, Forward+, 1920×1080, 60 FPS,
Survey UI and 415 existing saves, sequential processes on an isolated Windows desktop:

| Measurement | Before | After run 1 | After run 2 |
| --- | ---: | ---: | ---: |
| Engine clock to first browser paint | 2034.684 ms | 1370.943 ms | 1389.934 ms |
| Browser scene construction | 487.322 ms | 306.823 ms | 263.313 ms |
| First filter input through next frame | 4.712 ms | 3.838 ms | 4.175 ms |
| Largest subsequent sampled frame | 16.903 ms | 16.936 ms | 17.164 ms |

[Comparison admission and source hashes](../../reports/checks/first_ui_20261126T191351710067Z/run.json),
[before](../../reports/checks/first_ui_20261126T191351710067Z/before/first_ui.json),
[after 1](../../reports/checks/first_ui_20261126T191351710067Z/after_1/first_ui.json),
[after 2](../../reports/checks/first_ui_20261126T191351710067Z/after_2/first_ui.json).
The four UI scripts were compared against `09974c9a` in the same checkout and
restored before subsequent checks. These are warm OS-cache observations, one
before and two after; engine ticks exclude the time before engine initialization.
They do not measure the full launcher preparation interval or cold boot.

The rendered GL Compatibility launcher contract observed first paint at
621.106 ms and Close dispatch at 1.599 ms during a controlled worker. A final run
with worker log-validation coverage recorded 614.814 ms / 2.872 ms. Native
preparation/import/icon checks still run normally; this does not claim they finish
sooner. The actual native build/import pipeline was not timed again here.
[Launcher contract](../../reports/checks/first_ui_20261126T191351710067Z/launcher_log_final/receipt.json),
[browser contract](../../reports/checks/first_ui_20261126T191351710067Z/browser_final/receipt.json),
[72 rendered UI-set checks](../../reports/checks/first_ui_20261126T191351710067Z/ui_sets_final/receipt.json) and
[six dependency-loading/cancellation checks](../../reports/checks/first_ui_20261126T191351710067Z/startup_index_final/receipt.json)
pass. The authored dependency index was refreshed for the already committed
object packs and other runtime additions; no graph scan is added to menu startup.
The final launcher suite emits four expected error logs for intentional failure cases.
Twelve Python launcher/retention tests and dependency-index freshness also pass.

Retained failed trials: `launcher_contract` exposed the unsupported main-window
hide; `browser_contract` exposed invalid-slot details and obsolete expectations
that an asynchronous preview loads immediately; `ui_sets` attempted real GUI
activation without a rendered window. Final checks above cover the corrections.
These failed receipts remain in the same pinned bundle.

![After: responsive source world browser](../../reports/checks/first_ui_20261126T191351710067Z/after_2/first_ui.png)

Inspected after: Survey browser with the existing Homestead_Valley photograph,
415 saves; no world opened or modified. This image is captured after the initial
180-frame observation, not at first paint. The still demonstrates layout only;
input/cadence evidence is in the timing records. [Image provenance](images/manifest.json).

Reproduce the bounded source observation with the normal admission/retention runner:

```text
python tools/run_godot_check.py world_browser_responsiveness --isolated-render --require failures=0 --timeout 45 -- --measure-first-ui
```

Remaining: first UI is not literally instant. Engine/window initialization remains,
and native preparation can keep the launcher visible before the browser opens.
Cold filesystem/driver caches, the final exported package and ordinary foreground
launch-to-input timing are unqualified. Return when preparing that package or when
foreground startup remains noticeably delayed; require repeated launch-to-paint
and first-input measurements plus cancellation/clean teardown on the same build.
This scoped work does not close the world-entry and broader hardware limitations above.

## Complete source launch — 2026-11-26

The normal launcher previously ran native checks, a full import pass and preview
checks before every menu process. The measured baseline needed 40.488 s from
external process creation to the first successful menu input. Its preparation
phases took about 5.3 s native, 7.3 s import, 25.1 s previews and 0.7 s identity.
The first run refreshed stale item/shape previews against existing local inputs.

Windows now reuses successful preparation through `tools/source_launch_cache.py`.
Directory enumeration supplies file sizes and high-resolution timestamps without
opening every asset. Changed/new/deleted source, DLLs, assets or imports invalidate
reuse; small import-index contents and engine identity also participate. Only the
completed native/import/bake pipeline records readiness. Input edits during that
pipeline reject the record. The metadata cache has an explicit `--force-prepare`
escape for tools that preserve size and timestamps. Checkout ownership, immediate
Close and visible preparation failures remain enforced.

| Full process-to-menu measurement | Initial baseline | Reuse run 1 | Reuse run 2 |
| --- | ---: | ---: | ---: |
| First menu paint | 40484.159 ms | 2723.235 ms | 2063.489 ms |
| First successful menu input | 40488.159 ms | 2727.235 ms | 2067.489 ms |
| Input dispatch through next frame | 4.135 ms | 4.183 ms | 4.183 ms |
| Largest subsequent sampled frame | 16.746 ms | 16.840 ms | 17.766 ms |

[Admission and scope](../../reports/checks/full_launch_20261126T192359792537Z/run.json),
[baseline](../../reports/checks/full_launch_20261126T192359792537Z/before/first_ui.json),
[reuse 1](../../reports/checks/full_launch_20261126T192359792537Z/after_1/run.json), [reuse 2](../../reports/checks/full_launch_20261126T192359792537Z/after_2/run.json).
These are fresh launcher and game processes, using the actual local
`TerraForest.exe` and normal source preparation, Godot 4.7.2, RTX 4050,
Forward+, 1920×1080, Survey and 415 existing saves. The test substitutes a read-only
menu driver for the child scene entry to inject one filter key, observe 180 frames
and close. The external wall clock includes launcher startup and all preparation.
No world is opened or saved. Windows filesystem and driver caches were retained;
this is not yet a post-reboot cold-cache result or an instantaneous-launch claim.

The forced preparation path still passes and takes 15.65 s to menu input with
already-current previews. [Final forced preparation](../../reports/checks/full_launch_20261126T192359792537Z/native_guard_prepare/receipt.json)
and [launcher failure/cancellation contracts](../../reports/checks/full_launch_20261126T192359792537Z/launcher_contract/receipt.json)
pass. [All 22 Python checks, dependency-index freshness and ready-record verification](../../reports/checks/full_launch_20261126T192359792537Z/checks.json)
pass, including invalidation, edits during preparation, corrupt records, missing
imports, active native-build ownership and receipt-owned two-ready capture retention. The launcher suite's four
intentional failure logs are expected. No engine errors were reported by the two
complete reuse runs.

![After: full source launch to a responsive main menu](../../reports/checks/full_launch_20261126T192359792537Z/after_2/first_ui.png)

Inspected after: the actual Survey menu and existing Homestead_Valley photograph,
with 415 saves. Captured after the timing observation; a still does not demonstrate
latency. [Image provenance](images/manifest.json). Normal source preparation also
updated three existing preview artifacts against the pre-existing local settings;
they remain unstaged with those inputs. Their before/after hashes are retained in
[the generated-preview receipt](../../reports/checks/full_launch_20261126T192359792537Z/generated_previews.json).

Reproduce from `TerraForest` after closing the game:

```text
python tools/benchmark_source_launch.py
python tools/benchmark_source_launch.py --force-prepare
```

The runner admits its bounded output before starting the external clock, uses an
isolated rendered desktop, preserves player saves and archives old owned captures
after process exit. The prepared record remains local; first use in a new checkout
still performs required preparation.

**Pending actual cold-cache test:** restart Windows once, return to this chat
without opening TerraForest, record Windows uptime, then run the first command
before any engine/version/hash probe. A restart clears OS file-cache residency;
retain the normal on-disk imports, prepared record and driver caches. Require the
full launch-to-paint/input receipt, no errors, correct cache invalidation and clean
exit before recording that result. Restart is deferred to the user because it
interrupts other applications. Ordinary foreground review and exported-package
startup remain unqualified. The remaining roughly two seconds include launching
two Godot processes and graphics-device initialization; removing that cost needs
a separate bootstrap/renderer architecture change, not skipping validation.

## Generation and loading parallelism review — 2026-11-26

[Current audit, measurements and implementation order](../../docs/WORLD_STARTUP_ARCHITECTURE.md#parallelism-review--2026-11-26).
Generation/loading already use background workers, native multicore batches and
four resource requests in flight, but expensive serial dependencies remain.
The existing furnished-world creation spent 44.335 s placing 684 outdoor objects,
26.042 s planning even with a cache hit, 25.330 s saving and 17.895 s caching the
saved map. Outdoor support probes still await one request per viable candidate.

A fresh read-only direct load reached ready in 39.790 s, averaging 1.59 busy
logical cores over its 41.529 s process lifetime on 12 logical processors.
World-wide object visuals dominate the final sampled progress labels; that
reader has only two requests in flight and budgeted owner-thread publication.
This diagnostic bypasses browser prefetch and the ordinary map-ready gate; it
is not a normal Play-to-control or cold-cache benchmark. Original save hashes
are unchanged. Its fixed run exits zero with no failures; the initial stale
harness failure is retained in the same admitted bundle.

Status remains improved-partial: no production scheduling changed in this
review. Outdoor support batching is now implemented in the follow-up below. Remaining
work now includes measuring and tuning object-horizon loading; repeated cached
recipe hydration and independent asset overlap are implemented below. Require
deterministic layouts/snapshots, cancellation,
bounded memory and matched normal generation/Play-to-control measurements before
closing those items. Post-reboot launch and foreground/package acceptance above
remain separately pending. No new visual acceptance claim is made.


## Outdoor terrain-query batching — 2026-11-26

Implemented: per-lot bounded support queries replace per-object waits, while
collision checks and native insertion keep the original order. One matched
ordinary Frontier expedition pair records outdoor placement **44.577 → 16.628 s**,
generation **154.030 → 129.840 s**, and Generate to loading complete
**198.304 → 176.133 s**. All 684 ordered placements and exact native transforms/IDs
match; skipped count remains 919. The pass uses 50 density requests; 11 focused
checks and both normal generation/publication/reopen flows pass. RAM/VRAM stay
within recorded budgets. [Implementation, receipts and limits](../../docs/WORLD_STARTUP_ARCHITECTURE.md#batched-outdoor-support-queries--2026-11-26).

This is a single warm-cache pair, before intro completion, not universal loading
performance or visual acceptance. Plan/cache setup is improved below;
object-horizon loading, save/map overlap, post-reboot launch and foreground/package
qualification remain open. No existing player world was used as a writable benchmark fixture.


## Cached planning and resource overlap — 2026-11-26

Cached district recipes are built once per kind and copied for repeated sites;
independent art/audio loads overlap the planner with four requests in flight.
One normal warm-cache generation comparison reduces planning **26.707 → 16.809 s**,
creation **129.840 → 121.050 s**, and Generate to loading complete
**176.133 → 163.333 s**. No separate prefetch-only gain is claimed. All 50 hydrated
lot fingerprints, the plan, 684 outdoor placements and generated content records
match. Native expanded terrain snapshots are byte-identical; verification leaves
all 5,590 fixture files unchanged. Thirteen resource/cancellation checks pass,
and final source preparation refreshes the startup cache and Godot test identity.

[Evidence, retained failed probe/index check and scope](../../docs/WORLD_STARTUP_ARCHITECTURE.md#cached-planning-and-resource-overlap--2026-11-26).
RAM/VRAM remain within budget. This closes the measured repeated-recipe and safe
asset-overlap change; it does not close remaining first-recipe/identity cost,
object-horizon throughput, save/map work, cold launch or foreground/package
acceptance. No new visual acceptance claim is made.


## Object-read completion delay — 2026-11-26

Completed native object reads now consume their first record immediately within
the existing time/record/upload budgets. The two-read window, memory limits,
checkpoint checks and mutation precedence are unchanged. The same furnished
fixture loads read-only in **33.948 s versus 41.838 s**; its 4,750 objects, 826
render pages and every saved file remain intact. The normal Generate & play
comparison improves creation **121.050 → 116.760 s** and loading complete
**163.333 → 149.580 s**. All 684 exact outdoor placements and reported generated
content match; the native-library rekey is independently verified against the
complete plan payload and 50 prefab fingerprints. Seventy native object checks
and seven retention tests pass; RAM/VRAM remain within budget. Expanded native
terrain snapshots are byte-identical, and final verification leaves all 5,592
fixture files unchanged. Thirteen resource/cancellation checks and final source
preparation also pass; debug/release native libraries are rebuilt.

[Exact receipts, retained failed harness attempts and limits](../../docs/WORLD_STARTUP_ARCHITECTURE.md#object-read-completion-without-an-extra-frame--2026-11-26).
Single warm-cache samples establish a scoped improvement. Read-only load excludes
the writable map gate, while normal generation exercises it. Wider seed/cache
coverage, frame cadence, first player control, final package and post-reboot
launch acceptance remain separate requirements. No visual approval is implied.


## Saving and map preparation — 2026-11-27

Bounded native collection-save workers reduce saving **25.4 → 10.8 s**. A larger
warm-map source ceiling, with the existing time check, reduces generation map
preparation **16.6 → 4.9 s**. Normal creation improves **137.1 → 105.9 s**;
Generate-to-ready improves **168.8 → 135.9 s**. All outdoor placements, terrain,
structures and map pixels match. Water content/common occupancy matches, while
nine extra empty ocean-cap records in the baseline prevent a raw-water-byte
identity claim. These are warm-cache source measurements, not visual acceptance.

Reload map preparation improves **4.7 → 1.3 s**; whole read-only loading varies
**31.2 s before / 35.3 and 28.4 s after**, so a total-load speedup is unconfirmed.
Publication/read regressions and production-renderer cancellation checks pass.
The earlier overstrict baseline map assertion, strict water-byte comparison and
headless DummyTexture shutdown diagnostic remain retained and explained.
[Measurements, proof and remaining gates](../../docs/WORLD_STARTUP_ARCHITECTURE.md#bounded-saving-and-map-preparation--2026-11-27).
Further work needs repeated matched whole-load timings, wider seeds, foreground
cadence, first control and final-package/cold-launch evidence. Headless teardown
requires its own reproduction; no production-renderer leak was observed.

Final source preparation passes and its ready record is current. Verification
leaves all 5,592 fixture files unchanged (lock files excluded).


## Object mesh preparation — 2026-11-27

Reusing source bounds, arrays and texture images cuts explicit renderer surface
reads from 1,202 to 441. The rendered preparation sample improves **10.1 to
2.7 s**; a matched saved-world load improves **39.4 to 33.4 s**. All 110 mesh
buffer/LOD fingerprints and four comparison PNGs match exactly; 238 checks pass.
Saved-world files remain unchanged and all 4,750 objects load.

The first generation comparisons were variable (**135.9/123.4 s** and
**117.5/130.5 s**) and included a real coastal-water quantity failure. That
historical failure remains retained. The subsequent native fix makes initial sea
volume independent of construction claiming a region or supplying its hulls
before the first terrain sample. Two full generations now pass the unchanged
saved-water, terrain and structure comparison, including contacts and vacancies.
All placements and map pixels match, and all 166 focused water assertions pass.
Rejected waits and an insufficient ownership-only fix remain documented.

With the same fixed water code, optimized generation takes **123.5 s**, versus
**126.5 s** with original mesh code. The optimized run is **26.8% faster** than the
earlier **168.8 s** pre-save/map baseline, a cumulative warm-cache observation.
The 3.0 s control difference is smaller than earlier variability, so a stable
mesh-only generation speedup remains unqualified. Wider seeds/cache states,
first control, foreground cadence and packaged/cold launch remain open.
[Water fix and exact comparison evidence](../../docs/WORLD_STARTUP_ARCHITECTURE.md#fixing-initial-sea-fill-ordering--2026-11-27).

[Evidence, precise scope and remaining gates](../../docs/WORLD_STARTUP_ARCHITECTURE.md#reusing-object-mesh-source-reads--2026-11-27).
This is an engineering improvement, not world-quality or final-package approval.

Final source preparation passes; its reusable ready record is current.


## Scoped prefab-input retention — 2026-11-27

Planning now retains validated raw furniture inputs across its prefab factories,
with bounded loading and explicit worker lifetime. The full warm-cache generation
sample improves **123.5 → 102.8 s (16.8%)**; planning falls **15.1 → 2.7 s** and
initialization **18.6 → 8.2 s**. Prefab identities, all outdoor placements, maps,
expanded terrain/structures and common water records match. Three extra empty
above-sea caps are allowed by the existing comparison; no wet record differs.
All 5,592 checked fixture files remain unchanged. Twenty cancellation/lifetime/
startup checks and final source preparation pass.

A slower ordinary-loading prefetch attempt was removed. Final loading is
**27.4 s versus 28.7 s**; a reliable whole-load gain remains unqualified. The full
generation timing predates removal of that redundant post-generation loading
branch; generation preparation remains unchanged and final loading is checked
separately. Failed scope-lifetime assertions and the older fixture's stale map
cache remain recorded. [Exact evidence and boundaries](../../docs/WORLD_STARTUP_ARCHITECTURE.md#retaining-prefab-inputs-during-planning--2026-11-27).
Outdoor placement, saving, earthworks and landscape loading remain substantial.
Return with repeated matched timings and saved-content checks before additional
pipeline changes; broader seed/cache, first-control, foreground, cold and package
gates remain open. Engineering evidence does not confer visual approval.


## Generation/loading stage review — 2026-11-27

Audit complete, runtime unchanged. The latest retained observations are 102.8 s
Generate-to-loading-ready and 27.4 s read-only load. Resource loading, planning,
water and model saves already have bounded concurrency. Ordinary terrain loading
still uses one owning mesh worker: the 64 coarse landscape roots cost 12.9 worker-
seconds, including 10.9 s native construction. This is the next focused experiment
candidate; GPU attachment and restore decoding are not the largest measured cost.

[Flow, source hashes, measurements and decision gates](../../docs/WORLD_STARTUP_ARCHITECTURE.md#generation-loading-and-generate--play-flow--2026-11-27).
Prototype private immutable readers only with identical geometry/collision and
unchanged readiness, bounded memory, cancellation and repeated full-load results.
Outdoor attribution and separate publication/first-control timestamps are still
needed. Save/map overlap and live-scene transfer remain deferred architectural
work. This review reuses evidence; no new speedup, visual or package acceptance is
claimed. The existing warm-cache/read-only/intro and foreground limitations remain.
