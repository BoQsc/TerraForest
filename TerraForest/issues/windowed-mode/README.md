# Windowed mode across stages

- Status: Improved-partial. The 16:9 lock remains. The trailing black strip is unresolved.
- Updated: 2026-12-13. The user rejected the forced redraw in cce1777e.
- Symptom: A temporary black strip followed the growing window even after the 16:9 lock stopped bouncing. Earlier versions also left persistent bars, blurred text or ignored the saved window mode outside gameplay.

## Redraw during growth

The user reported that the black strip persisted and dragging felt worse
with cce1777e. The 40-step test below took 2.356 s with that change and
2.000 s before it. Completing a draw inside the Windows size call added
work on the drag path. The timing check could not show the composed desktop.

The [window policy](../../addons/presentation/fullscreen_policy.gd) is back
to ee4691b7. Its native handler still locks the client to 16:9 before the
resize. Godot fills new pixels on the next regular frame. The revised
[window test](../../tests/window_modes.gd) caught [one synchronous draw](../../reports/checks/window_redraw_rollback_20261213T061555728330Z/run.json)
with cce1777e. [After removal](../../reports/checks/window_redraw_rollback_20261213T061616941298Z/run.json)
it counted zero, found the corner painted on the next frame and passed all
33 incremental sizes, maximize, restore, fullscreen, 122 menu checks, six
boot checks, 28 town sign checks and Quit. The 59 Python checks passed.

The rollback's 30-second Wild_Forest sprint checks both produced valid
1920x1080 samples. Both kept occlusion off, with zero terrain occlusion
uploads and no building occlusion state. Both missed the capacity target
and raised RAM warnings at 4.41 and 4.32 GiB respectively. The saved
route included a 132.782 ms hitch. Neither fullscreen run resized a window.

| Route and pacing | Frames | p95 ms | p99 ms | Worst ms | Over 16.3934 ms | Over 16.6667 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Saved position, gameplay](../../reports/checks/20261213T061725430751Z/walking_analysis.json) | 1798 | 19.450 | 22.136 | 132.782 | 1092 | 898 |
| [Apartment frontage, uncapped](../../reports/checks/20261213T061943353160Z/walking_analysis.json) | 3168 | 14.486 | 19.321 | 25.797 | 83 | 68 |

For the next comparison, record a foreground drag with the window border
visible in both a menu and a loaded world. Compare the exposed strip and
how closely the dragged edge follows the pointer during growth and reversal.
Confirm both on a packaged build before closing this issue.

### Rejected forced redraw in cce1777e

On 2026-12-13 the user reported black space following an outward drag.
The [Windows backend](https://github.com/godotengine/godot/blob/4.7-stable/platform/windows/display_server_windows.cpp#L6082-L6085)
reports new bounds before the regular redraw. Each new strip can remain
unpainted until the next frame, which can look continuous during a drag.
The trial attached the new rectangle and asked Godot to draw inside the
size notification.
[Godot 4.7](https://github.com/godotengine/godot/blob/4.7-stable/scene/main/window.cpp#L1338-L1342)
normally attaches that rectangle after sizing the viewport. The trial ran
only during proportional growth in a visible, locked Windows window with
automatic rendering enabled.

The [initial timing probe](../../reports/checks/window_resize_latency_20261213T060430732064Z/run.json)
hit the work area limit. Its frame-gap summary reversed the subtraction,
so use the raw timestamps. The [modal trial](../../reports/checks/window_resize_modal_20261213T060619253096Z/run.json)
on a non-input desktop changed size only on release. To exercise live
updates the comparison applied 40 individual Windows sizing requests,
each six pixels wider, from 1280x720 to 1520x855. It compared the first
frame_post_draw at each width with the return of the Windows size call.

| Browser test | Draw completed by return | Median draw time relative to return | Total run of 40 requests |
| --- | ---: | ---: | ---: |
| [ee4691b7](../../reports/checks/window_resize_submit_20261213T060732002967Z/run.json) | 0/40 | +8.2 ms | 2.000 s |
| [Direct draw trial](../../reports/checks/window_redraw_trial_20261213T060745474507Z/run.json) | 40/40 | -1.4 ms | 2.175 s |
| [Rejected forced redraw](../../reports/checks/window_resize_submit_20261213T060854928284Z/run.json) | 40/40 | -1.5 ms | 2.356 s |

The extra draw can increase time spent in the resize call. These are isolated
measurements alongside another game session. They establish callback order.
They cannot establish when the desktop compositor displayed a frame or
confirm a one-second stall. A [Survey sweep](../../reports/checks/window_anchor_sweep_20261213T061003410668Z/run.json)
found all 96 growing sizes drawn before the next size listener. All 12 sampled
lower-right pixels were nonblack. All 192 steps kept the fixed edges anchored.
The [growth checks](../../reports/checks/window_growth_checks_20261213T060918840532Z/run.json)
covered the final pixel, skipped draws, mode transitions, 122 menu checks,
six boot checks, 28 town sign checks and Quit. [Frame pacing and fullscreen](../../reports/checks/window_growth_checks_20261213T061155874118Z/run.json)
passed, as did the 59 Python checks and refreshed API reference.

The idle guard blocked both sprint launches for cce1777e while the game
was running. The older checks below cover ee4691b7.

## Smooth window resizing

On 2026-12-13 the user reported vibration with the proportional window.
The first lock let Windows apply the drag and then resized the window again
in 16 by 9 pixel increments. The [native handler](../../addons/tf_runtime/engine/window_sizing.cpp)
now adjusts the proposed rectangle during WM_SIZING. The [window policy](../../addons/presentation/fullscreen_policy.gd)
accepts the result within half a pixel of height rounding and keeps a fixed
1920x1080 canvas. Maximizing still expands the canvas. The [browser](../../demo/worlds.gd)
waits for 150 ms of quiet before changing logical font sizes.

The isolated Windows desktop replayed 33 successive single-pixel increases
of the right edge, starting at 1280x720. Each proposal went through the
game window's sizing handler before the test applied it.

| Source | Size notifications | Corrections | Distinct widths |
| --- | ---: | ---: | ---: |
| [Deferred fit at 2bb60b0e](../../reports/checks/window_native_drag_20261213T002855113092Z/run.json) | 66 | 33 | 3 |
| [Native fit](../../reports/checks/window_native_drag_20261213T003139951340Z/run.json) | 33 | 0 | 33 |

The [first menu check](../../reports/checks/window_motion_20261213T003238758977Z/run.json)
still found one backward pixel in the Survey filter field and six frames
with a wider layout. With the [fixed layout and delayed font update](../../reports/checks/window_motion_20261213T003610633546Z/run.json),
the filter field, tabs and Quit button advanced at most one pixel per axis
and never reversed across 96 increasing widths. All 16 sampled render
targets matched the client size. The [final sweep](../../reports/checks/window_anchor_sweep_20261213T003713885718Z/run.json)
applied 12 outward and 12 inward steps to each of eight handles. All 192
changes kept the opposite edges fixed and each handle returned the window
to its original rectangle. The existing Survey image below shows the layout.
Motion evidence comes from event and coordinate measurements.

The [first suite](../../reports/checks/native_sizing_checks_20261213T003547564520Z/run.json)
caught a type inference error in the new test. After adding the explicit
type, the [suite](../../reports/checks/native_sizing_checks_20261213T003621928791Z/run.json)
passed window modes, 122 menu checks, six boot checks, 28 town sign checks
and Quit. Both Windows runtime builds matched their build receipts. The
59 Python regression checks passed. Regenerating the API reference after
the final UI changes cleared its stale source check.

Both 30-second Wild_Forest sprint checks ran at 1920x1080 with occlusion
off, zero terrain uploads for occlusion and no building occlusion state.
Both were valid samples. They still missed the strict capacity target
and raised RAM warnings at 4.41 and 4.44 GiB respectively.

| Route and pacing | Frames | p95 ms | p99 ms | Worst ms | Over 16.3934 ms | Over 16.6667 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Saved position, gameplay](../../reports/checks/20261213T003746141349Z/walking_analysis.json) | 1806 | 19.178 | 20.870 | 25.721 | 1089 | 885 |
| [Apartment frontage, uncapped](../../reports/checks/20261213T003915378484Z/walking_analysis.json) | 3380 | 12.958 | 15.440 | 21.643 | 18 | 16 |

For foreground review, use F11, drag slowly across the 1312 px width where
the filter moved backwards and try all sides and corners. Repeat after
maximize and restore and on monitors with different DPI settings. Confirm
steady borders, readable text and aligned clicks with a physical mouse.
Repeat on the next packaged build. Both reviews remain open.

## Locked window resizing

On 2026-12-13 the user requested a proportional game window. The
[previous version, a9f98cdb](../../reports/checks/window_aspect_20261213T001617287248Z/run.json)
kept the content at 16:9 inside an unconstrained window. A 1024x768 client
displayed a 1024x576 game with 96 px above and below. Once those bars
existed, changing only their height could skip Godot's size notification.

The initial lock in 2bb60b0e fitted the client to 16:9 after the OS reported
the new rectangle. Windowed canvas expansion kept both axes observable.
This remains the fallback for off-ratio programmatic requests and platforms
without the native handler.

![Survey menu after a height-only resize](images/locked-window-1360x765.png)

Survey, isolated Windows desktop, no world opened. After requesting a height
of 768 from 1024x576 the client and rendered frame both measured 1360x765.
The image shows the client content. The [edge checks](../../reports/checks/window_edges_20261213T002127738802Z/run.json)
recorded zero offset and zero off-ratio frames in 32 scripted changes. Top,
left and corner anchors, the taskbar boundary, maximize, minimize, restore
and fullscreen passed. The [initial fit](../../reports/checks/window_aspect_20261213T001830013768Z/run.json)
and [first edge check](../../reports/checks/window_edges_20261213T002030839691Z/run.json)
are retained. The [window and menu suite](../../reports/checks/window_lock_20261213T002139309893Z/run.json)
passed, including 117 UI checks, six boot checks, 28 town sign checks and
Quit. The 22 Python walking checks passed.

The 30-second Wild_Forest sprint checks retained every frame at 1920x1080.
Both kept occlusion off, with zero terrain occlusion uploads and no building
occlusion state. Both missed the strict capacity target and raised RAM
warnings at 4.41 and 4.45 GiB respectively.

| Route and pacing | Frames | p95 ms | p99 ms | Worst ms | Over 16.3934 ms | Over 16.6667 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Saved position, gameplay](../../reports/checks/20261213T002204087737Z/walking_analysis.json) | 1805 | 19.222 | 21.612 | 45.356 | 1115 | 898 |
| [Apartment frontage, uncapped](../../reports/checks/20261213T002337096880Z/walking_analysis.json) | 3307 | 13.667 | 16.536 | 21.744 | 34 | 30 |

To review, leave fullscreen with F11 and drag each edge and corner. Check
that the opposite edge stays still until the title bar or border reaches the
work area. Maximize and restore, then resize again. Physical mouse drag feel,
mixed-DPI monitor changes and packaged behavior still need foreground review.

## Resize quality

Resizing the game made menu labels difficult to read. A [comparison based
on 2b032405](../../reports/checks/resize_quality_20261212T235827131721Z/run.json)
showed the source drawing a complete 1920x1080 frame even when the window
was 1280x720. Godot then resized every pixel, including the text.

The [project](../../project.godot) and [shared window policy](../../addons/presentation/fullscreen_policy.gd)
now use canvas item scaling at startup and when restoring the window. The
1920x1080 layout keeps its aspect ratio. The root renders at the physical
size of the content area, with the 3D scale at 100%. Fractional scales snap
2D vertices to pixels. The [built-in browsers](../../demo/worlds.gd) also
increase the control and caption sizes in smaller windows, including pages
created after startup. Resizing back restores their original sizes.

![Native resolution alone](images/resize-native-trial.png)

Intermediate Survey trial at 1280x720. The [font comparison](../../reports/checks/resize_fonts_20261212T235922715379Z/run.json)
found that changing the oversampling override alone produced identical
pixels. [Snapping vertices](../../reports/checks/resize_fonts_20261212T235950497161Z/run.json)
improved the edges of the glyphs.

![Survey with pixel snapping and larger controls](images/resize-survey.png)

Same Survey region, 1280x720, with 14 px controls. Both crops are native
Godot render output from the isolated Windows desktop. The first is a trial
after switching to native rendering. The original composited desktop image
was unavailable.

![Create world with adjusted captions and footer](images/resize-create.png)

Final Survey form with seed 1703, before preview planning. No world was
created. I inspected the menu, creation and offline server captures at
1280x720 and 1024x768. The [initial change](../../reports/checks/resize_quality_20261213T000440939149Z/run.json)
left small captions. The [updated captions and filter click checks](../../reports/checks/browser_text_20261213T000759167532Z/run.json)
cover both sizes, 1573x901, 1600x900 and a return to 1920x1080 fullscreen.
In that earlier version the 4:3 window still had bars above and below its 1024x576 content. The locked resize change supersedes that result.
Very small windows still have less room for text. Captures and hashes are
recorded in [the manifest](images/manifest.json).

The [first automated checks](../../reports/checks/window_contracts_20261213T000215253135Z/run.json)
caught incorrect render-size reporting and simulated clicks in layout
coordinates. The [diagnostic](../../reports/checks/resize_metrics_20261213T000246742156Z/run.json)
showed the texture size accessor applying the scale twice. Measurements
now use the layout transform without the letterbox offset and tests compare
against a pixel readback. Input probes use actual window coordinates.
[The repeated checks](../../reports/checks/window_contracts_20261213T000329611770Z/run.json)
passed. A separate [early capture script](../../reports/checks/resize_quality_20261213T000431028745Z/run.json)
failed to parse before exercising the UI and was corrected for the images above.

The [final suite](../../reports/checks/window_contracts_20261213T001204176285Z/run.json)
passed 117 UI checks across five built-in themes, window mode and pixel
readback checks, six boot assertions, 28 town sign checks and the Quit test.
The [window test](../../tests/window_modes.gd) reads back the render target
after resizing. The [UI tests](../../tests/ui_sets.gd) exercise both
1280x720 and 1600x900 with the creation page already constructed.
The 56 Python checks for walking, check launching and retention passed.

The [first gameplay run](../../reports/checks/20261213T000509614519Z/run.json)
correctly failed resolution validation. The decorated window had only
1055 client pixels vertically, with 1875x1055 content. The [walking test](../../tests/walking_performance.gd)
now uses fullscreen on the private 1080p desktop without saving the choice.
Both 30-second Wild_Forest sprint and jump routes below recorded 1920x1080,
full scale, no missing or invalid frames, no occlusion policy changes,
zero terrain uploads for occlusion and no building occlusion state.

| Route and pacing | Frames | p95 ms | p99 ms | Worst ms | Over 16.3934 ms | Over 16.6667 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Saved position, gameplay](../../reports/checks/20261213T000819271057Z/walking_analysis.json) | 1806 | 19.742 | 21.961 | 28.797 | 1024 | 895 |
| [Apartment frontage, uncapped](../../reports/checks/20261213T000952284984Z/walking_analysis.json) | 3025 | 15.266 | 18.445 | 42.813 | 95 | 80 |

Both missed the strict capacity target and raised RAM warnings at 4.41
and 4.44 GiB respectively. The routes and pacing differ. These checks
establish resolution and occlusion behavior only.

Reproduce by using F11 and resizing the window with My worlds, Create world
and Servers open in turn. Check the filter, recipe summary and footer actions,
then return to fullscreen. Foreground review on other DPI settings and a
fresh packaged run remain open. The 2026-11-04 package evidence below predates
these changes.

## Changes and verification

The persistent `WorldSession` host now applies the shared preference before the
initial scene, after scene changes and on focus return. It handles F11 before
scene input, including generation/loading and embedded dialogs. Graphics choices
persist even in temporary worlds; explicitly non-persisted API choices survive
scene changes for the current process. Godot now reads saved display keys from
`user://graphics.cfg` before window/splash creation: fullscreen 1920x1080 or
decorated windowed 1280x720. No preference defaults to fullscreen. Browser, normal
Python/desktop launchers and world/photograph/generation command construction no
longer unconditionally force fullscreen. Fullscreen still defaults on when no
preference exists. Already-windowed geometry and minimized windows are preserved.

The first fix (`c69f93ff`) always started the splash windowed and applied
fullscreen afterwards. The user rejected that intermediate transition on
2026-11-04. The follow-up uses Godot's supported early project-settings override,
saving native boot keys and the runtime choice in one file/write. Direct EXE
and Steam launches therefore need no wrapper. Older graphics-only files acquire
the boot keys once; the browser launcher's headless check migrates before the
visible window. A direct legacy-file launch can correct once during migration.
The current installation has been migrated without changing the selected mode.

Fresh source startup checks pass for windowed (576 native samples), fullscreen
(451) and no preference (414), with zero mismatches. Settings migration and
preservation pass six headless assertions; repeated graphical mode checks pass
including native boot dimensions. Source evidence:
[startup run](../../reports/window_boot/20261104T012025479140Z/run.json).
The rebuilt package also passes windowed/fullscreen/default startup with
598/436/400 native samples and zero mismatches. Tests use isolated APPDATA and
save preferences through the real policy, leaving player settings untouched.
[Packaged startup run](../../reports/window_boot/20261104T012305300154Z/run.json).
Installed PCK: `487512951ea5989cfa9838722f8409da0630d278307a8396992449e05e84d369`;
all 14 native DLLs match. Required export gates pass. New code and test tools are
original AI-assisted work for this follow-up, under 0BSD, with no external imports.
The source/package stage-transition baseline below remains historical evidence.

- `tests/window_modes.gd`: repeated fullscreen/windowed cycles, same native handle,
  saved and session-only choices, and idempotent application pass.
- `tests/windowed_stages.gd`: 22 source assertions pass, 1,515 observed frames,
  zero windowed-mode violations across browser, native generation/cancellation,
  resource loading, gameplay, embedded confirmation, save/return and reopening.
  F11, held-key suppression, Graphics and focus recovery also pass.
  [Source run](../../reports/checks/20261104T010843706484Z/run.json),
  [console](../../reports/checks/20261104T010843706484Z/console.log).
- Actual main executable with rebuilt PCK: the same 22 assertions pass across
  1,464 observed frames with zero windowed-mode violations. All 14 native DLLs
  match. Fresh source and packed starts have 241/239 native decorated-window
  samples with zero undecorated samples; the player graphics file hash is unchanged.
  [Pack run](../../reports/windowed_pack/run.json),
  [fresh-start observations](../../reports/windowed_boot/result.json), and
  [retained verification identities](verification.json). Installed PCK SHA-256:
  `b2cf4535e0727de402c4e539e257dbc87b2eb44b9f771e3ca5f2e8f7ced56cb5`.
- Export notice, startup index, authored asset, building contract/catalog, release
  and packaged smoke/house-light gates pass. Ten launcher/process-runner tests pass.
- F11 also synchronizes an already-open Graphics checkbox. The first clean
  source run before that addition passed 20 assertions/1,509 observed frames
  ([earlier run](../../reports/checks/20261104T010619615964Z/run.json)).
- Startup dependency index refreshed for the changed command builders; regeneration
  also includes previously stale committed trade/storage dependency edges.
- Original AI-assisted implementation and test code for this request; new standalone
  code is 0BSD. No external source, dependency or asset was imported.

## Images

![Direct windowed start](images/direct-windowed-start.png)

![Direct fullscreen start](images/direct-fullscreen-start.png)

Follow-up, actual executable with rebuilt PCK and isolated empty save catalog.
Both start in the chosen mode without CLI mode flags. Captures are taken after
1.5 seconds of visible native-window sampling; all earlier samples also match.
The windowed image is still an early black surface with native controls; the
fullscreen image has drawn the browser. These are different rendering stages,
and qualify the window mode only. Agent inspected; user desktop review pending.

![Fresh packaged launch with native window controls](images/packaged-browser-native.png)

Actual main executable and rebuilt PCK, saved windowed startup; visible OS title
bar and minimize/maximize/close controls. Agent inspected, user review pending.

![Graphics set to windowed in the packaged game](images/packaged-graphics.png)

Isolated woodland seed 1703, Graphics off after F11 and toggle round trips.
This is the 1920x1080 render viewport, not the physical window dimensions.

![Generation starts while windowed](images/source-generation.png)

Source seed 1703, native generation before cancellation; render viewport only.
DisplayServer mode, decorations and native handle are observed by the test.
Hashes and capture origins are in `images/manifest.json`; inherited project asset
notices still apply.

## Remaining / resume here

Source/package qualification and agent image inspection pass within the scopes
above. User desktop review remains separate from the automated checks. The existing Windows decorated
maximized fallback remains for the engine fullscreen-exit anomaly. No monitor
tearing, multi-monitor or other-hardware acceptance claim is made.

The first test attempt passed its window checks but failed strict diagnostics:
a missing test-lambda null guard and the pre-existing `DirAccess.include_hidden`
cache API error. The guard is fixed; the presentation fixture now disables
derived caching. [Retained first run](../../reports/checks/20261104T010509177703Z/console.log).
Cache API compatibility remains separate work; a normal cached run reporting that
error is the return trigger for that investigation.

## Reproduce

Turn Fullscreen off in ESC > Graphics, then save/return, open another world,
generate/cancel, or restart via `Worlds.cmd`/the main executable. The browser,
loading screens and gameplay must remain decorated/windowed. F11 must switch once
per press on each stage, and the next launch must retain the selection.

Also turn Fullscreen on and restart: its first window/splash must already be
fullscreen. `python tools/check_window_boot.py` and the `--pack` variant check
both settings and the no-preference default with isolated APPDATA.

For isolated checks run `python tools/run_godot_check.py windowed_stages --timeout
240 --require "WINDOWED_STAGES checks=22 failures=0"`. The test uses a unique
graphics configuration and generated worlds; it does not rewrite player saves.
