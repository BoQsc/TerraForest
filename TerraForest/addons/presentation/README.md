# Presentation policy

The game uses a **1920x1080 layout** with native window rendering, 100% 3D render scale and a saved fullscreen/windowed choice. Measurements record actual window and render dimensions separately.

A normal desktop window keeps its client area at 16:9. On Windows, [native sizing](../tf_runtime/engine/window_sizing.cpp) adjusts the proposed rectangle before Windows applies it. A side drag can move one pixel at a time. Top and bottom drags set the height. Corners choose the nearest proportional size. The fit leaves room for the title bar and borders. The canvas keeps a fixed layout and absorbs up to half a pixel of height rounding. Built-in menu fonts adjust after 150 ms without another resize.

[Window growth](../../issues/windowed-mode/README.md#redraw-during-growth) triggers one immediate draw at the new size so Windows can display the exposed pixels during a drag. This skips shrinking, hidden windows and manual frame pacing. It leaves VSync unchanged.

Programmatic off-ratio sizes and platforms without the native handler still use the deferred fit. Maximizing expands the canvas to the operating system work area. F11 fullscreen retains the original aspect policy. The lock skips embedded editor and headless sessions. [Resize checks and limitations](../../issues/windowed-mode/README.md#smooth-window-resizing).

`WorldSession` applies `fullscreen_policy.gd` before the initial scene, after scene changes and on focus return. F11 toggles the preference in the browser, generation/loading screens, gameplay and dialogs. Graphics settings persist independently of whether world edits are temporary. Session-only policy callers retain their choice across reapplication without writing the configuration file. Already-windowed stages preserve their size and position; minimized windows remain minimized on automatic reapplication. Windows' decorated maximized fallback is retained for the engine transition anomaly.

Godot loads `user://graphics.cfg` through `application/config/project_settings_override` before creating its native window and splash. Saving the graphics toggle writes both the runtime preference and the initial display mode/dimensions in that same file: fullscreen 1920×1080 or decorated windowed 1280×720. No saved preference defaults to fullscreen. This also works for direct executable and Steam launches without a wrapper. The earlier always-windowed splash is superseded. Legacy graphics files acquire the boot keys once during startup; `Worlds.cmd`'s headless icon check performs that migration before the visible launch. A legacy direct launch can need one corrective transition until its file is migrated.

The browser and normal launchers do not force a conflicting mode. World/photograph and external generation commands inherit the selected mode. Offscreen generation and photographs use SubViewports, never additional native windows. The graphical soak test requires fullscreen 1080p at full scale for comparable measurements; windowed/headless correctness tests are not FPS evidence.

The shared policy requests VSync after changing window mode. The main controller reapplies VSync when focus returns. Project settings explicitly enable VSync before scripts start, and the standalone structures demo uses the same policy. This uses Godot's normal presentation, with no custom swap chain. Borderless fullscreen replaces exclusive fullscreen as a mitigation for reported tearing; Windows/driver presentation behavior still needs visual confirmation on the affected display. The HUD reports the requested mode, not proof of tear-free physical scanout. A frame-rate cap is separate from synchronization.

`tests/presentation.gd` checks the fullscreen render dimensions and enabled VSync after restoring a deliberately disabled mode, and records the GPU, renderer and display refresh rate. Screenshots and engine getters cannot establish absence of monitor tearing. See `docs/VSYNC_PRESENTATION.md` for the validation scope.

`tests/window_modes.gd` checks repeated toggles and idempotence. `tests/windowed_stages.gd` observes every frame across browser, generation/cancellation, resource loading, gameplay, embedded dialogs, save/return and reopening; it also exercises F11, Graphics and focus recovery on the same native handle. It uses a disposable graphics file and worlds, and disables derived caching to isolate presentation from the existing cache-directory API error.

`tests/boot_settings.gd` checks migration, unrelated setting preservation and idempotence. `tools/check_window_boot.py [--pack]` uses isolated APPDATA, saves through the real policy, then samples native window decorations from the first visible window through browser startup in windowed, fullscreen and no-preference cases. It retains logs and screenshots without changing player settings.

Historical 1600×900 results remain historical; they must not be presented as 1080p comparisons.

## Gameplay build label

The top right shows the **commit date and time** (`YYYY-MM-DD HH:MM`) in
the committer's time zone, followed by the first eight characters of the
commit ID. Older stamps with only a date still display that date.
An amber **MODIFIED** means Git found staged, unstaged or
untracked changes in the checkout. Two modified copies of the same commit
may contain different changes. Ignored files are outside this check.
Use **Esc → Graphics → Show commit date, time and revision on HUD** to hide or
restore the label. This preference is saved in the local graphics settings.

Source games take one background snapshot at process startup. Restart the
game after switching commits. The TerraForest build identity editor plugin
embeds the same information at export time in `res://terraforest.revision`.
Unstamped packs, unavailable Git data and inconsistent snapshots show
**UNKNOWN**. For a detailed comparison, look for `TerraForest build` in
the game log. It includes the full revision and SHA-256 hashes of the
selected native library files where available.

From `TerraForest/`, run
`py -3 -B tools/run_godot_check.py build_stamp --headless --require BUILD_STAMP_PASS -- --expect-git`
in a Git checkout. Use `--isolated-render` in place of `--headless` to
inspect a crop from a temporary world. Each run admits 512 KiB for
reports and creates no save. The check runner keeps two ready runs plus
pins and archives older receipt-owned logs and crops after exit.
