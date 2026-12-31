# Fly wheel and Survivor flight

- Status: Fixed for reproduced case / scoped checks.
- Updated: 2026-12-31. Source check only for the Survivor fix.
- User review: Not yet playtested by the reporting player.
- Symptom: Fly highlights on the wheel, but releasing backtick leaves Survivor walking.

## Survivor flight, 2026-12-31

Hold the backtick (~) key until the wheel opens. Release over Fly or press
**1** to toggle. Use Space to climb and Ctrl to descend. A tap still
switches belts. Before the wheel opens, **~+F** enters development mode
and toggles flight without invoking the headlamp.

Both [first](../../reports/checks/20261231T074853587750Z/run.json) and
[second](../../reports/checks/20261231T075312359116Z/run.json) baseline
runs selected Fly, then reported `Flight requires Original movement`.
The session menu refused all 320 measured Survivor requests per run.
Original worked. Switching providers also saved a separate flight flag
that could restore a cancelled flight.

The [menu](../../addons/player_runtime/session_menu.gd) now switches the
world's existing flight mode. The [Survivor motor](../../addons/addon_character_calibration/motor.gd)
clears walking and traversal state on takeoff. The normal controller
already runs native flight displacement instead of the walking motor
while flying. The selected character, camera and inventory stay in place.
Switching views uses the current world state. Restoring flight from a
saved pose still requires a development session.

The [isolated replay](../../tests/player_action_hover.gd) uses a temporary
world and supplies a centred pointer through a SubViewport. The root
handles all keyboard events. The [first corrected run](../../reports/checks/20261231T075456359709Z/run.json)
passed 24 checks including actual ascent, gravity after landing, the chord,
Escape, switching both ways and the World tools button.
The [next run](../../reports/checks/20261231T075634635846Z/run.json) passed
27 checks including a developer pose round trip in memory. The world
restored the selected camera and flight without touching a player save.

### Input cost

The temporary world used the default Survivor, then switched to Original
in place. Each run warmed eight requests and measured five sets of 64
calls to `toggle_flight`. The table gives median main-thread cycles per
batch from `NativeResourceUsage`. All 64 requests in a fixed batch
changed state, with 32 on and 32 off. The baseline Survivor instead
published a rejection notice for every request.

| Source run | Survivor | Original | 64 flight steps, controller µs | Peak process RAM, bytes |
|---|---:|---:|---:|---:|
| Before 074853 | 24,395,013 | 2,068,601 | 6,626 | 3,511,676,928 |
| Before 075312 | 30,544,817 | 2,244,013 | 6,673 | 3,642,945,536 |
| Fixed 075456 | 615,316 | 555,650 | 6,617 | 3,516,387,328 |
| Fixed 075634 | 761,984 | 584,824 | 7,277 | 3,515,375,616 |

Median elapsed time per Survivor request fell from 891–924 µs to
3.8–4.7 µs, including the cost of the old log message. Each batch
created zero Godot objects by the ObjectID counter. Corrected batches
retained at most 160 heap bytes. Raw allocator events are unavailable.
The thread time counter rounds short samples to zero, so use cycles.
The change runs on input or player changes and adds no rendering pass.
The fixed second run took longer for the same forced flight steps,
prompting an alternating in-process comparison.

The [final run](../../reports/checks/20261231T080026996694Z/run.json)
passed 35 checks. Three alternating pairs compared setting the existing
flight flag directly with taking off via the menu. Both ran the same
controller code at 60 physics ticks per second. Every one of 384 steps
moved 14/60 m in the requested direction and the body returned to its
start each time. The three direct/menu controller totals in µs were
7,206/7,662, 6,449/6,696 and 7,912/7,743. The mean difference of 2.8 µs
per tick falls within the direct replay's 23 µs per-tick range. This
check can detect a sustained increase above that range. The change adds
no per-tick instructions. Both paths created zero Godot objects during
the sampled steps. Net engine heap changes ranged from 80 to 820,856
bytes during background loading, with 80 bytes on both final passes.
Peak RAM was 3,512,426,496 bytes. The median costs for 64 requests were
697,578 cycles for Survivor and 817,753 for Original.

The required [universal item](../../reports/checks/20261231T075511026320Z/run.json)
(1,287), [physical drop](../../reports/checks/20261231T080150878161Z/run.json)
(198) and [G input](../../reports/checks/20261231T080725754974Z/run.json)
(33) checks all passed on private desktops. G preserved the held item
and flight mode while airborne.

### Reproduction

```powershell
py -3 -B tools/run_godot_check.py player_action_hover --isolated-render --timeout 110 --require "PLAYER_ACTION_HOVER checks=" -- --no-captures --gameplay-construction --lab-exclusive-runtime
```

The [initial pointer experiment](../../reports/checks/20261231T074436564726Z/run.json)
could not centre a Windows cursor on the private desktop. An [early replay](../../reports/checks/20261231T074742454362Z/run.json)
tried advancing multiple host ticks per frame. Use one step per physics
frame. A [storage refusal](../../reports/checks/20261231T075108702301Z/run.json)
started no engine. Older logs follow [receipt retention](../../docs/DEVELOPMENT_RETENTION.md#windows-cursor-checks-2026-12-15).
No new screenshots or exports. Physical cursor behaviour at other DPI
settings and player review remain open.

## Original centre selection, 2026-10-26

The earlier issue required moving the mouse outward before releasing.
The images below document that separate hover correction.

## Images

![Before: centre is not selected](images/before.png)
Before, temporary seed 1703 at 1080p: cursor approximately five pixels from centre,
selection -1; releasing does not enable flight. The darker ring is unselected.

![After: centre is selected](images/after.png)
After, packaged temporary seed 1703 at 1080p: stationary centre selects Fly,
highlighted ring; release enables flight. Separate test slots, not a pixel-identical
world comparison. Original images inspected; [sources/hashes](images/manifest.json).

## Changes and verification

- Removed the single-action wheel's 48-pixel inner dead zone. The existing outer
  cancellation boundary stays unchanged; the vehicle wheel is not modified.
- Refresh selection from the current pointer on release/click, not the previous
  rendered hover state. Updated the outdated outward-motion hint.
- Actual-world source and packaged regressions pass 26 checks: stationary flight
  on/off, stale-hover release, outside cancellation, click, Escape/right-click,
  keyboard selection, short-tap developer mode and unchanged inventory.
- Full packaged ESC-priority regression and export/startup checks pass. Test worlds
  are temporary; no player save is selected or written.

Evidence: [pack result](evidence/pack.json), [pack command/build](evidence/pack-run.json),
[ESC regression](evidence/escape-pack-run.json), [baseline](evidence/before.json).
Earlier failed diagnostics remain: synthetic motion did not move the Windows
cursor, and one ESC launcher expected the wrong completion marker. One packaged
attempt lost the stationary-cursor assumption; its cause was not assigned. The
passing retry records pointer/focus/mode immediately before and after release.

## Reproduce / remaining

Hold backtick without moving the mouse; release to toggle flight. Move outside
the wheel or press Escape/right-click to cancel. A short tap still switches belts.

The historical capture used a graphical viewport and a stationary mouse.
Other DPI/window configurations and player acceptance remain unreviewed. Reopen
for another focused, stationary release failure using the recorded pointer trace.

Code: [player actions](../../addons/player_runtime/player_actions.gd),
[regression](../../tests/player_action_hover.gd).
