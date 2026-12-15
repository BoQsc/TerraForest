# Mouse capture during checks and play

## Background checks on Windows

**2026-12-15 · Verified in the shared Windows runner.** The player reported
that a hidden window seemed to center the desktop pointer and limit its
range until Alt+Tab or the Windows key released it. The original process
was unknown. Desktop use during normal work still needs player confirmation.

The old runner put each rendered check on a private desktop while retaining
access to the shared Windows cursor. Some older tools only moved a window
offscreen. Godot can [confine and center the pointer](https://github.com/godotengine/godot/blob/4.7/platform/windows/display_server_windows.cpp#L241-L272)
when a scene or test requests capture, including direct assignments to
`Input.mouse_mode`.

[IsolatedRenderProcess](../../tools/isolated_render_process.py) now passes a
single [inherited window station](https://learn.microsoft.com/en-us/windows/win32/winstation/process-connection-to-a-window-station)
without the right required by [ClipCursor](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-clipcursor)
and [SetCursorPos](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-setcursorpos).
The game can exercise capture internally. No desktop switch, system-wide
cursor reset or background watcher is needed. [The runner](../../tools/run_godot_check.py)
selects isolation for both headless and rendered Windows checks, including
older offscreen checks. Setup failure stops the launch.

Windows delivers user input to the [active desktop](https://learn.microsoft.com/en-us/windows/win32/winstation/desktops).
Before starting Godot, the runner verifies that the new desktop is inactive
using [UOI_IO](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-getuserobjectinformationw).
Test windows can take focus within their private desktop. Keyboard tests
simulate events in Godot without sending keys to Windows. Standard input
defaults to the null device. Server protocols use private command pipes.
The runner never reads keys or tries to restore focus by activating a window.
On Windows, look for `result.private_desktop: true` in the launch receipt.
`result.isolated_render` stays false for headless runs.

The [Python process helper](../../tools/godot_process.py) also covers validators,
benchmarks, release checks, temporary projects and icon preparation. New
checks should use the main runner. Custom drivers can call `godot_process.run`
or `godot_process.start` and keep their own storage admission and retention.
Callers of `start` supply a log and close the rendered process after it exits.

[Nested checks](../../addons/world_runtime/check_process.gd) use the headless
engine when requested. Each Windows child under automation starts through
the same Python helper, even if its parent is headless. A Windows job stops
the child when the supervising process is killed. The separate Launcher
project uses the same helper for its menu benchmark. The real Alt+Tab driver
requires `--attended`. Reserve that option and `--visible-render` for an
explicitly requested foreground session.

The [launch audit](../../tools/test_godot_launch_policy.py) scans tracked
and new non-ignored sources. The repository pre-commit hook checks the
staged versions. It detects common direct launches, explicit overrides and
host code that activates desktop windows, writes the cursor position,
installs keyboard hooks, polls keys or injects input.
It cannot intercept arbitrary commands typed outside the project. Human play
launchers remain interactive. The credited source archive retains its
hash-pinned headless editor import. Manual editor and source preparation
can still perform fixed headless imports outside the test runner.

From `TerraForest/`, run these without interacting with the desktop.

```powershell
py -3 -B tools/test_isolated_render_process.py
py -3 -B tools/test_godot_process.py
py -3 -B tools/test_godot_launch_policy.py
py -3 -B tools/run_godot_check.py focus_return --isolated-render --timeout 140 --require "FOCUS_RETURN checks=36 failures=0" -- --gameplay-construction --no-zombies
py -3 -B tools/run_godot_check.py loading_mouse_ownership --headless --timeout 140 --require "LOADING_MOUSE_OWNERSHIP checks=16 failures=0" -- --no-zombies
```

The [Windows probe](../../tools/test_isolated_render_process.py) checks the
child's actual desktop and permissions. Windows denied both `ClipCursor` and
`SetCursorPos` with error 5 in default, explicitly isolated and nested
renderers. The probe verifies the missing write permission first. It uses
the existing bounds and the position sampled by the parent, never a smaller
rectangle or a target at the screen center. The sample stays out of logs.
The run IDs below identify local receipts under `reports/checks/`.

| Run | Evidence |
| --- | --- |
| `20261215T115019167383Z` | All 36 rendered focus checks passed. Godot owned neither the active desktop's foreground window nor its keyboard focus in 10,209 samples. |
| `20261215T115119059055Z` | All 16 headless loading checks passed. Godot had zero foreground or keyboard focus observations in 9,303 samples. Both runs reported a private desktop. The observer checked window ownership without reading keys or window titles. |
| `20261215T114107747009Z` | All 36 focus checks passed. A read-only observer sampled the desktop 30,599 times across the launcher wait and run. The pointer moved between samples 4,034 times. No sample landed within two pixels of the screen center, and the bounds never changed. Sampling alone cannot exclude motion between observations. |
| `20261215T112614072081Z` | After migrating the launchers, all 36 focus checks passed. All 10,742 desktop samples retained the original 1920 × 1080 bounds. |
| `20261215T112722992054Z` | All 16 loading and teardown checks passed with the same bounds across 8,222 samples. |
| `20261215T105607020506Z` | All 36 simulated focus and menu assertions passed. An external read-only check sampled unchanged 1920 × 1080 cursor bounds 8,412 times during the launcher run. |
| `20261215T105656798299Z` | All 16 headless hidden-world and teardown assertions passed. |
| `20261215T104813614656Z` | All 33 G-input assertions passed. Cursor bounds stayed unchanged across 5,645 samples. |
| `20261215T105403515967Z` | Earlier run omitted construction supplies and failed the tool dropdown fixture. The passing run above used the intended construction flag. |
| `20261215T104349351049Z`, `20261215T104517423444Z`, `20261215T104735575112Z` | Rejected a separate noninteractive station. The same item render took 51.0 s and 50.1 s there, then 8.6 s with the restricted handle. These are check durations only. |

This protection applies to processes started by the shared launcher. Direct
graphical invocations and attended foreground play can still capture the
mouse. If the symptom returns, identify the process and command, check
`result.private_desktop` in its receipt and rerun the permission probe before
changing gameplay. No real desktop task switches were sent in this check.

## World entry and focus return

- Status: Fixed for reproduced cases; player review pending.
- Updated: 2026-10-31. Supersedes the October 28 click-to-play behavior below.
- User clarification: Alt+Tab away/back must resume play without a click. The
  loading symptom was uncertain; source inspection confirmed that path was also
  still click-only. Esc and other real interfaces must retain their cursor.

## Changes and verification

The October 28 controller revoked the capture request on focus loss and did not
renew it on focus return. Its loading completion also required a click. The old
Alt-tool recovery could not pass the new request gate. A baseline run reproduced
17 failures in 31 focus/input assertions.

`world.gd` now applies one UI-aware rule on world readiness and main-window focus
return. It authorizes play before requesting capture, preserves visible menus,
and retries native capture for at most four frames while rechecking ownership.
Retries use one-shot bound callbacks that disconnect when the scene is freed.
The Alt tool HUD delegates recovery to the same rule. No watchdog, pointer-position
test, foreground activation or inference from mouse mode at focus-out is used.
Loading, shutdown and hidden SubViewports cannot capture the gameplay cursor.
Menu closure after returning focus resumes an authorized gameplay session.

Source verification:

- Focus/input integration: **36 checks pass**, including no-click world readiness,
  OS release before focus-out, both focus event orders, immediate WASD/mouse look,
  stale Alt/dropdown cleanup, four modal interfaces, a menu opening during deferred
  focus return, and loading while unfocused.
- Actual Windows Alt+Tab: **42 checks pass**, including two OS round trips with
  observed foreground process changes. Gameplay recaptures without a click; an
  open Esc menu retains visible mode for more than half a second after return.
- Hidden-world ownership and teardown: **16 headless checks pass**, including zero
  global mouse changes/captures from background loading and UI cleanup, plus
  disposal of a primary world with a pending capture retry and no stale callback.
- `escape_ui_priority` passes its current interface/confirmation/wheel/storage
  matrix. These checks use isolated temporary worlds, not player saves.
- The rebuilt and locally installed PCK repeats all **42 focus assertions** and
  both real Windows round trips, with zero runtime diagnostics. Exported startup
  passes with 14 external native libraries. No player-save files were selected.

Code: [world policy](../../demo/world.gd), [focus hook](../../demo/controller.gd),
[tool recovery](../../addons/player_runtime/developer_hud.gd),
[regression test](../../tests/focus_return.gd),
[Windows driver](../../tools/check_focus_desktop.py).
Evidence and exact run IDs: [qualification](qualification.json).

A first package attempt never acquired foreground and performed zero OS switches;
its cursor assertions therefore failed. That run also exposed a real teardown
error from an awaited retry after the scene was freed. The callback lifetime was
corrected and the desktop fixture now requests initial focus before loading;
it fails early if that prerequisite is unavailable. The failed record is retained.
The first teardown-specific fixture attempted to reparent a live world and hit
unrelated duplicate-disconnect errors; it was replaced by a fresh primary-world
fixture. That rejected test record is retained too.

## Earlier diagnostic findings

The original handoff is retained in Git at `fd11ccf3`; this issue is now the
canonical record. It reported the problem in `Copper_Creek` on Windows with
Godot 4.7.2 Steam, Forward+ and borderless fullscreen. Keep these rejected
approaches in mind if the bug returns:

- Windows/Godot had already released capture before focus-out was delivered.
  Reading `Input.mouse_mode` there lost the previous gameplay intent.
- Pointer-inside-window checks reported an outside position immediately after
  focus changes, even while the pointer was over the game, and blocked recapture.
- A capture watchdog every 30 physics frames reclaimed the Esc menu cursor about
  every half second. Ownership must be checked at the relevant transitions.
- Foreground-window observations confirmed the game was activated after Alt+Tab;
  capture intent and UI ownership, rather than forced activation, needed repair.

The handoff's temporary diagnostic switches and working-tree reset advice are
historical. Use the current reproduction commands below.

## October 31 reproduction and remaining review

The original Windows task-switch checks below are for attended review only.
Use the [background checks](#background-checks-on-windows) during development.

```powershell
python tools/check_focus_desktop.py
python tools/check_focus_desktop.py --pack
python tools/run_godot_check.py loading_mouse_ownership --headless --timeout 150 --require 'failures=0' -- --gameplay-construction --no-zombies
python tools/run_godot_check.py escape_ui_priority --timeout 150 --require 'COMBINED_RESOURCE_ROUTE failures=0' -- --gameplay-construction --no-zombies
```

After requesting initial fixture focus before loading, the desktop check sends
only Alt+Tab, after confirming the expected test process
owns the foreground, and observes focus returning without a click or forced
activation. Leave the test window foreground while it runs. A source/PCK check
does not establish every Steam overlay, multi-monitor or user-save combination.
Player review of the usual Last World launch remains open: load without clicking,
Alt+Tab twice, move/look immediately, then repeat with Esc open. Reopen this issue
if any of those cases require a click or take the cursor from a menu.

## Evidence provenance / images

No screenshot can establish mouse-capture ownership. The evidence is engine
assertions and Windows foreground PID/handle observations. New implementation and
test code is original 0BSD work, AI-assisted with Codex from the user's report and
existing repository code; no external code or assets were imported. Local logs
and run manifests retain failures as well as passing results.

## October 28 history — superseded

- Status: Corrected / scoped checks; desktop playtest review pending.
- Updated: 2026-10-28.
- Cause: finishing loading requested captured mode without player input; focus loss
  left that mode active. Captured mode inherently centres the system pointer.
- Gameplay now captures only after a focused, unhandled left click in the world.
  Loading and focus loss revoke capture; returning focus does not reclaim it.
  The first click is consumed, not an attack. Closing a gameplay menu still resumes
  an already authorized session. Background viewports cannot change global modes.
- No mouse warps, extra windows, launcher policy files or helper processes added.
- `tests/loading_mouse_ownership.gd`: 13 passing headless checks;
  `reports/checks/20261028T070529313843Z/`. The earlier headless run retained four
  assumptions about captured mode/native windows unsupported by that display driver.
- No screenshot establishes desktop input ownership. Still review actual launch,
  loading, Alt-Tab and click-to-resume on the player's desktop.
- Installed package repeats all 13 assertions with zero diagnostics:
  `reports/checks/20261028T082918413737Z_queued_pack/loading_mouse_ownership/`.
  Actual production generation and read-only game reopen also leave capture
  unauthorized: `reports/checks/20261028T081755681198Z/`.
