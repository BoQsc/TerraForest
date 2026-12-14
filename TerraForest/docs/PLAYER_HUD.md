# Player HUD packages

Open **Esc → Addons** in a world. Enable `addon.player_hud` for the
survival layout. Leave `terraforest.player_hud` enabled to keep prompts,
target feedback, pickups, objectives and notices. Disable the survival
package to restore the classic layout immediately. With both packages
disabled, Tab still opens the inventory and the belt remains usable there.
The inventory, character, crafting, map, developer tools and session menu
have their own controllers and remain available across changes.

| Folder | Bundled default | What it provides |
| --- | --- | --- |
| `tf_ui` | On | Composition and lifetime of the HUD controls |
| `tf_player_hud` | On | The original interface and selection of shared overlays |
| `addon_player_hud` | Off | North-up minimap, health, energy, exertion, toolbelt and contextual counter |

The normal installation service records the choice in its local package
preferences. Older preference files default to an empty opt-in list.
Temporary worlds without that service apply the choice for the session.
Both HUD packages depend on `terraforest.ui` 2.x and work independently.
Player state and save formats are unchanged.

The minimap follows the player and uses the existing 2 km world survey,
destination and contacts. It displays the latest available survey textures.
The original crosshair stays in use. Health follows the session or local
life state. Energy shows remaining food time, with hunger and active effects
above the bars. The lung icon responds to movement. These are display choices
using existing state. There is no new stamina or oxygen simulation.

Optional project settings under `terraforest/player_hud/` apply to the
survival instruments on mount and resize. Each defaults to 1.0.
Scale ranges from 0.65 to 1.6, opacity from 0.15 to 1.0 and margin from
0.25 to 2.0. Use the lowercase keys `scale`, `opacity` and `margin`.

### Toolbelt

The survival package replaces the shared `toolbelt` slot with a ten-slot
strip during play. Keys **1–9** and **0** or the mouse wheel select a
slot. A gold marker follows selection even on an empty slot. The strip
reads the inventory's existing item textures, stack counts, bucket fill
and durability on HUD refresh. Occupied slots have a warmer lining and
a small cast shadow behind each item. Only the backing receives the wear
effect. The top draw uses the original inventory colors. See the
[toolbelt comparison](../issues/toolbelt-icon-contrast/README.md).
When the bottom corners leave too little room, the strip moves above them.

Open the backpack with **Tab** to use the original drag targets. Developer
mode also retains its own controls. The gameplay strip owns no input,
inventory or saved state. Another provider can replace or hide this slot
independently of the rest of the survival package.

Run `py -3 -B tools/run_godot_check.py toolbelt_cycle --isolated-render --require "failures=0"`
to check placement at four HUD scales, icon colors, co-op keyboard and
wheel selection, return to classic and inventory preservation. Use the rendered HUD check
below for a 1080p preview.

On 2026-12-14, receipts `20261214T111259178464Z` and
`20261214T111306104513Z` in `reports/checks/` passed 25 headless and
65 rendered toolbelt checks. The inspected `survival.jpg` in
`20261214T111405851161Z` shows the five starter items and five empty
slots. This capture includes the local arrow experiment. During the
short 3D sweep, median frame intervals were 4.695 ms for classic,
4.728 ms for survival with the standard arrow and 4.656 ms with the
experimental arrow. These differences are within control variation.
The isolated UI pass reported 212 draw calls for survival with either
arrow, versus 52 for classic. These figures cover each entire interface.
They do not measure the belt alone or qualify longer travel.

## Extending the HUD

Use a trusted schema 2 client package with live activation. Set
`"player_hud": true` to expose its toggle in temporary worlds and
`"enabled_by_default": false` for an opt-in bundled package. A scene
provider in the manifest's `providers` array can replace a single part.

```json
{
  "id": "example.clock.survival",
  "capability": "player.hud",
  "mode": "replace",
  "slot": "survival",
  "priority": 150,
  "scene": "survival.tscn"
}
```

The package-relative scene must have a Control root. Alternatively publish
the descriptor with `context.provide` and a RefCounted `factory` implementing
`create_hud_part(slot, hud)`. Return a fresh, unparented Control. Optional
`bind_hud(hud, slot)` runs before attachment and must return true. Use
`_ready` for layout, timers and signal subscriptions. Keep decorative
widgets mouse-transparent and release external resources on exit.

| Mode | Result |
| --- | --- |
| `extend` | Add a view alongside other parts without claiming a slot. |
| `replace` | Own one slot, creating it if needed. This is the default. |
| `hide` | Suppress one slot without creating a view. |
| `shared` | Use a world-owned display with its existing controller. |
| `whole` | Mount one exclusive HUD, suppressing all other HUD providers. |

The first valid whole HUD wins. Otherwise the highest priority takes each
slot, with ascending provider ID breaking ties. Classic parts use −100 and
the survival layout uses 100 with a fallback shared crosshair at −110.
Untrusted providers are inert. A failed scene or binding falls through to
the next candidate. The host resolves contributions on package changes and
keeps unchanged controls mounted. Removing a winner restores the next view.

Classic view slots are `action_hint`, `interaction`, `ground_hint`, `controls`,
`survival`, `target_health`, `resource_feed` and `ammunition`. Shared slots
are `toolbelt`, `world_info`, `compass`, `objectives`, `notifications`,
`crosshair` and `build_stamp`. The survival package adds `minimap`.
Read the current state when binding and observe `hud_refreshed`,
`survival_changed`, `interaction_changed`, `target_changed` and
`menu_changed` as needed. The counter receives
`present_ammunition(title, count, capacity, reserve, pending)` while
visible and may report `bottom_clearance()` for the pickup feed.

The classic code was extracted from existing project controls. The new
layout and procedural drawing code were authored with Codex under 0BSD.
The supplied screenshot guided the design. No image, typeface or other
external asset was imported.

## Verification protocol

Use the main source checkout. The control is the original player_hud.gd
at 4b72326d (Git blob bb11e19ca89affe05d13cb1f65e425aef121502b).
For the optional local comparison, read only that blob into memory. Run
both implementations in the same Godot process on the same display, driver,
power setting, project graphics settings, native binaries and assets. Use
the in-memory starter loadout at 1920 × 1080 with no movement or world save.
Warm each view before measuring alternating pairs of 100 refreshes.
Start with five pairs of controls and five comparison pairs. If the
direction changes between short runs, extend to 35 pairs in each group,
still measuring controls first. Report the 12th and 24th ordered paired
differences as the distribution-free interval around the median in the
longer sample. Compare exact loadout bytes and,
when rendered, viewport pixels after layout settles. Record microseconds
per batch, paired median difference and control repeatability (largest
absolute control pair difference). A repeatable slowdown requires investigation.
This isolates the existing HUD refresh path. It does not qualify whole-world
frame times, cold startup, GPU budgets or interactions during travel.

Use the shared check runner with a cache-free temporary world for integrated
checks. Keep any screenshots outside the timed interval. No user worlds,
native builds or exports are required.

```powershell
py -3 -B tools/run_godot_check.py hud_packages --require "failures=0"
py -3 -B tools/run_godot_check.py hud_packages --isolated-render --timeout 120 --require "failures=0" -- --compare-hud
```

### Source verification on 2026-12-14

Receipts live under `reports/checks/`. The first comparison
(`20261214T102554957022Z`) was invalid because text decoding altered the
control. The harness now reads the raw Git bytes and checks the UTF-8.
The first integrated attempt (`20261214T103348507570Z`) exposed a missing
world context and premature fixture teardown. The fixture now supplies the
context and drains pending signals before release.

Headless receipt `20261214T104910988167Z` passed 38 checks. The short
rendered runs `20261214T104641461282Z` and `20261214T104925900577Z`
returned median paired differences of −234 and +760 µs per 100 refreshes.
The longer run `20261214T105110282081Z` passed 62 checks including exact
starter bytes and pixel equality in the isolated classic view. Its 35
control pairs had a maximum absolute difference of 7,324 µs. The 35
comparison pairs had a median difference of −937 µs, with the interval
from −3,445 to +535 µs inside the control repeatability range. There
was no repeatable slowdown in this refresh test or evidence of a speedup.

The inspected 1080p gameplay images are `classic.jpg` and `survival.jpg`
in the last receipt. The preview injects the sample 9 / 36 solely to
show the counter without changing any equipment. The game supplies its
own values and hides the counter when inapplicable. The comparison does
not cover an export, wider display ratios, sustained movement through
towns or visual approval. Recheck a populated survey, map edges, player
notices and inventory interaction at other sizes before accepting those
cases. For frame and memory claims, use the matched travel and resource
measurements in the [modding performance standard](MODDING_PERFORMANCE_STANDARD.md).

## Minimap responsiveness experiment

Pin source, assets and native inputs to `7713620a`, including minimap Git
blob `288ecafa92daf6086582d033ef4361060aa5b8d9`. Record the engine and
native hashes in the check logs. Use the same cache-free seed 1703 starter
scene, Godot 4.7.2 Forward+ Vulkan, 1920 × 1080, i5-12450H, RTX 4050 Laptop
driver 32.0.16.1742 and Legion Quiet Mode. Keep the world graphics settings.
Disable the frame cap and vsync in the isolated process. Measure a stationary
camera turn through the angle wrap, one degree per rendered frame. Separate
the frozen 2D pass from the rendered world. Repeat in 3D with a controlled
three-metre lateral sweep so survey redraws overlap the turn. Use 30 lead-in frames and 90
measured frames. First run five pairs of the pinned implementation to
record absolute control differences. Then alternate the order of the four
layouts for five rounds. Record render intervals, CPU and GPU viewport
timings, late frames above 16.393 ms, draw calls, memory, map redraws and
wrapped heading errors after draw. Compare median paired differences
against the largest absolute paired control difference for each metric.
Check heading every frame to 0.01 degrees. Separately cap at 60 FPS and
check direction changes and arrow pixels outside all timed intervals.
This measures camera tracking,
not latency from the physical mouse to the display. Keep the trial local
until the [frame-time return criteria](FRAME_HEADROOM.md#delivery-order-and-return-criteria)
are satisfied.

### Results on 2026-12-14

```powershell
py -3 -B tools/run_godot_check.py hud_packages --require "failures=0" --isolated-render --timeout 265 -- --measure-minimap
```

The original arrow shares the 80 ms terrain timer. The local trial rotates
one child at pre-draw without resampling terrain or rebuilding the map
when only the camera turns. For the original, the fixture reads the pinned
script from Git, resolves its base script path and mounts it in place of
the current widget. Each layout uses the same survey. The test scene
contains no roads. The counter preview occurs before timing.

Receipt `reports/checks/20261214T110401305054Z` passed 270 assertions.
At 60 FPS the original changed direction on 19 of 90 frames and trailed
the camera by up to 4° at one degree per frame. The trial tracked 90 of
90 with no full map redraws. Nine readbacks verified the visible pointer,
including reversals, a 0.05° change and crossing ±180°. In the uncapped
world it matched within 0.01° on all 900 measured turn and sweep frames.
During the sweeps, the map redrew 26 times for 450 frames of motion.

The following are pooled frame intervals in ms for 450 uncapped frames
per cell. The slowest 60 column is the highest mean of 60 consecutive
frames within one run. The late column counts intervals over 16.393 ms.

| Scene | Layout | Median | p95 | p99 | Worst | Slowest 60 | Late |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Turn | Classic | 4.919 | 6.019 | 6.483 | 34.818 | 5.449 | 1 |
| Turn | Survival without map | 5.109 | 6.134 | 6.547 | 7.335 | 5.496 | 0 |
| Turn | Survival original | 5.141 | 6.261 | 6.607 | 10.281 | 5.581 | 0 |
| Turn | Survival trial | 5.013 | 6.154 | 6.411 | 12.359 | 5.324 | 0 |
| Sweep | Classic | 4.574 | 5.675 | 5.888 | 6.102 | 4.822 | 0 |
| Sweep | Survival without map | 4.656 | 5.773 | 6.104 | 32.134 | 5.429 | 1 |
| Sweep | Survival original | 4.827 | 6.052 | 6.537 | 8.626 | 5.204 | 0 |
| Sweep | Survival trial | 4.914 | 6.053 | 6.670 | 14.955 | 5.607 | 0 |

Using the median of five paired median differences, the trial added
0.069 ms turning and 0.304 ms moving over classic. Compared with survival
without a map the corresponding differences were +0.040 and +0.251 ms.
Against the original arrow, turn differences ranged from −0.455 to
+0.348 ms with median −0.106 ms. Sweep differences ranged from −0.611
to +0.354 ms with median +0.160 ms. Both medians were inside the control
variation of 0.522 and 0.384 ms respectively. The earlier stationary
comparison in `20261214T110114397737Z` included one late frame in each
survival version, 34.095 ms original and 17.721 ms trial.

The isolated UI pass showed about 0.040 ms additional viewport CPU
and 0.007 ms GPU time for the minimap over the rest of the survival
layout. The map added 60 draw calls. Both arrows used the same draw
count and median GPU time. The trial used about 17 KiB more engine
static memory. Process peaks over the full comparison were 3.26 GiB
RAM and 1.40 GiB VRAM. Per-layout worker time, allocation count, upload
volume, queue ages and cold start were not isolated.

**Local trial only.** Responsiveness improved. The frame-time comparison
is mixed, including the slowest moving window, and does not qualify a
performance commit. Before promotion, rerun paired long travel with
comparable clocks, populated roads and contacts, interaction and moving
visual checks, and confirm the frame and memory return criteria.
