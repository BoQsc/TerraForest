# Mouse wheel selection in co-op

Fixed for the reproduced input path on 2026-12-12 in `10db82da`. Live host
and client review remains open.

The host reported that scrolling stopped changing tools after another player
joined. The issue concerns wheel selection. The number keys take a separate
path. No screenshot was supplied. The checks record input and equipped item
state without capturing images.

## Cause and change

Hosting binds the [local player driver](../../addons/player_runtime/player_driver.gd)
as soon as the host's own actor enters play. The driver marked both wheel
directions handled whenever the session menu was closed. This stopped
[the menu's input handler](../../addons/player_runtime/session_menu.gd) before
it could call `cycle_toolbelt`. No remote input was required to trigger it.

An enabled co-op HUD now receives the same wheel handling as solo play.
Movement-only sessions keep the existing restriction. The normal focus,
inventory, overview and menu checks still decide where scrolling goes.

## Reproduction and evidence

With the game focused, hold the pickaxe in the first slot and put the hatchet
in the second. Host a local game, close the menu and scroll down once, then
up once. Repeat after a client joins. Expect the hatchet, then the pickaxe.

Run the [viewport regression](../../tests/toolbelt_cycle.gd) on an isolated
Windows desktop with a temporary world and the actual co-op control bindings.

```text
python tools/run_godot_check.py toolbelt_cycle --isolated-render --require "TOOLBELT_CYCLE checks=" --timeout 100
```

The [baseline](../../reports/checks/20261212T171934735717Z/run.json) passed
direct HUD cycling but failed the wheel-down event. The
[corrected run](../../reports/checks/20261212T172104847712Z/run.json) passed
all 12 checks, including independent wheel directions, disabled inventory,
focus loss and menu scrolling. The test injects local events without a socket.

[Universal drops](../../reports/checks/20261212T171727989905Z/run.json) passed
1,273 checks and [physical drops](../../reports/checks/20261212T171812032768Z/run.json)
passed 196. The first G-key launch stopped before testing because image archival
requires idle games. The log-only run now skips image maintenance and passed
[33 checks](../../reports/checks/20261212T172316859250Z/run.json).
All 17 check-launcher unit tests passed.

The [follow-up on unassigned co-op controls](../coop-item-input/README.md)
expanded the same check to 19 assertions, including the original wheel cases.

## Remaining verification

Both existing game processes stayed open during testing. On the next fresh
local session, verify physical wheel input before and after the join and
confirm each player can independently change tools. Record the build and
observed selections on both screens before closing live review.
