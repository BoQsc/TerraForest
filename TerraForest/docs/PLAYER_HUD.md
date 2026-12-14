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
