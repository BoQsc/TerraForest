# Clyoan weapons

## Play VORAN

**VORAN is enabled by default with Survivor in first person.** Open a
saved game, including Last World, and equip the existing PX9 pistol.
The active belt slot, hints and ammunition display show VORAN. Carry
PX9 cartridges. An empty magazine reloads automatically when ammunition
is available. Crafting, loot and saves keep item 9 and cartridge 228.

Use **Esc → Addons → Clyoan weapons · VORAN** to switch the addon off
or back on. An explicit off setting survives relaunch. The addon leaves
the selected character, camera mode, Raise hands and Human survivor
settings alone. Earlier versions put Human survivor under the Calibration
Lab player view. No launch arguments, save conversion or equipment grant
are required.

| Control | Action |
| --- | --- |
| Left mouse | Fire once or hold to repeat at the game's pistol cadence |
| Right mouse | Hold to align the sights, release to lower |
| R | Reload up to 15 rounds |
| I | Inspect |
| G | Drop the equipped item |

The weapon preference is independent of the selected player. Original
keeps the existing PX9 implementation. Changing items, disabling the addon
or leaving the supported camera releases the pair and cancels any unfinished
reload. Weapons outside this first-person integration keep their prior
requirements. The multiplayer and third-person rigs have separate poses.

## Source and activation

[Selection](selection.gd) reads the saved `weapons/clyoan` preference
from `user://player_view.cfg`. Both a fresh profile and an existing
profile without that key inherit the default. The addon loads only its
bundled `voran.scn`. The shared Survivor hand library must match the
scene's GLB digest. After a source change, verify the fitted pair and
republish together. The earlier shipped Survivor has no hand library.
For that body the addon temporarily binds its six arm roots to the same
foreground renderer and restores them on release. Both bodies use the
same fitted pair, motion and ammunition logic. Empty hands, tools,
movement and the visible body belong to the selected player.

On 2026-12-31 the maintainer accepted the [measured foreground GPU
increase](../../issues/ranged-hand-rig/README.md#voran-in-a-saved-world)
of approximately 0.22 ms per frame over PX9 for this full-detail VORAN
presentation. This decision covers this first-person pistol only.

[The camera rig](voran.gd) samples the approved take under player
control. Each confirmed shot uses one kick, one slide cycle and one
muzzle event. A held aim can continue indefinitely. Reload is the
four-second magazine take. The host checks the active slot and world
epoch before applying ammunition once at completion. The visible eye
supplies the shot origin and direction. The camera's field of view is
unchanged.

## Reproduction

Run from TerraForest with the [protected launcher](../../authoring/ranged_weapons/check_game.py).
The bake requires the approved authoring sources. The game uses only
the published resource. See [asset provenance](NOTICE.md).

```powershell
py -3 -B authoring/ranged_weapons/check_game.py bake --isolated-render
py -3 -B authoring/ranged_weapons/check_game.py world --isolated-render
py -3 -B authoring/ranged_weapons/check_game.py gates --isolated-render
```

The world check uses the most recently played local save read-only. It
creates a temporary inventory fixture in memory, drives the game's own
input handlers, checks the original save digest and stores pictures in
the run receipt directory. No real inventory is changed. The cost check
repeats the same fixed actions under each presenter.
