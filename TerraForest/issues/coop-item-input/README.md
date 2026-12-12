# Unavailable co-op item controls

2026-12-12 · Improved in `aa80fc49`. Action support and player review remain open.

The host reported that right-click placement and R did nothing for some
items despite the displayed prompts. The earlier
[wheel fix](../coop-toolbelt-wheel/README.md) addressed a separate event.

## Cause and change

[The world](../../demo/world.gd) sends gameplay events to the
[session driver](../../addons/player_runtime/player_driver.gd) during co-op.
That driver routes right click and R for shared construction. It previously
returned silently for other selections while the HUD still listed solo controls.
The primary button has an independent route, so its response alone cannot
confirm support for another action.

The [HUD](../../addons/player_runtime/player_hud.gd) and equip message use
session-specific hints. Unassigned right click and R now display feedback
in active play. Leaving restores the solo hints. No additional inventory or
world mutations were enabled.

## Reproduce and verify

Select a carried table during co-op. Check the prompt and try right click
and R in focused gameplay, then in the menu. Leave and check that solo
prompts return. The [isolated viewport test](../../tests/toolbelt_cycle.gd)
passed [19 checks](../../reports/checks/20261212T173908004178Z/run.json)
with the actual game scene and session input bindings. It records label
text and inventory state. No screenshots were taken.

[Co-op controls](../../reports/checks/20261212T174230618896Z/run.json)
passed 93 checks and [notices](../../reports/checks/20261212T174224995340Z/run.json)
passed 15. [G input](../../reports/checks/20261212T174116055339Z/run.json),
[physical drops](../../reports/checks/20261212T174141668672Z/run.json) and
[universal drops](../../reports/checks/20261212T174150699491Z/run.json)
passed 33, 196 and 1,273 checks.

## Remaining work

The reported barrel placement and reload actions still lack shared session
support. Keep them open until an authoritative implementation is available
and both players verify the result in a live session. Confirm the new
feedback on both screens at the next local join.
