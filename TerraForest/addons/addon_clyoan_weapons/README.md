# Clyoan weapons

The [deprecation register](../../docs/DEPRECATIONS.md) tracks the old
Ranger rifle and PX9 presentations. Their items, ammunition and saved
identities remain supported.

## Play KORVEN and VORAN

**Both weapons are enabled by default with Survivor.**
The [asset pipeline](../../docs/ASSET_PIPELINE.md#default-activation) publishes
the fitted first-person scenes, third-person and remote character models,
inventory icons and compact drops. The same saved setting controls all views.
The maintainer accepted the additional 103 KiB peak on first Survivor load
on 1 January 2027.
Open a saved game, including Last World. Craft or find the usual weapon
and matching cartridges. Equip the weapon to see its Clyoan name on the
belt, controls and ammunition counter. Existing inventory and saves keep
the same item numbers.

| Equip | Survivor shows | Cartridges | Magazine |
| --- | --- | --- | ---: |
| Ranger assault rifle (8) | KORVEN K20 iron sights | Ranger (223) | 30 |
| PX9 pistol (9) | VORAN | PX9 (228) | 15 |

Hold left mouse for automatic fire with KORVEN. It fires at the Ranger
rate of ten rounds per second. Release to stop. If you hold through an
empty magazine, the rifle reloads with available cartridges and resumes
fire. VORAN also reloads on empty with available cartridges.

Use **Esc → Addons → Clyoan weapons · VORAN and KORVEN** to switch the addon off
or back on. An explicit off setting survives relaunch. The addon leaves
the selected character, camera mode, Raise hands and Human survivor
settings alone. Earlier versions put Human survivor under the Calibration
Lab player view. No launch arguments, save conversion or equipment grant
are required.

| Control | Action |
| --- | --- |
| Left mouse | Fire once or hold to keep firing |
| Right mouse | Hold to align the sights, release to lower |
| R | Reload with matching cartridges |
| I | Inspect VORAN |
| G | Drop the equipped item |

The weapon preference is independent of the selected player. Original
keeps the existing Ranger and PX9. Changing items, disabling the addon
or leaving the supported camera releases the pair and cancels any unfinished
reload. Weapons outside this first-person integration keep their prior
requirements. The multiplayer and third-person rigs retain their own poses and action clocks.

## First-person movement

Walk with a weapon at the hip to see the hands shift with the feet.
Running lowers the gun and widens the swing. Crouching reduces it. Stop
or raise the sights to settle the pair. Each accepted shot gives the
hands a short kick, lighter when sighted. Neither the step nor the kick
moves the camera, the shot ray or the collision hull. The original fire
rate, reload, bolt, slide and muzzle events still come from the same
combat and animation clocks.

[Replay and measurements](../../issues/ranged-hand-rig/README.md#first-person-stride-and-shot-feedback)
cover the local fitted pair. Third-person and remote rigs keep their
own motion.

## Source and activation

[Selection](selection.gd) reads the saved `weapons/clyoan` preference
from `user://player_view.cfg`. Both a fresh profile and an existing
profile without that key inherit the default. The addon loads the equipped
weapon’s bundled `korven.scn` or `voran.scn`. The shared Survivor hand library must match the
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

Separately, on 2026-12-31 the maintainer accepted KORVEN's [measured
rendering costs](../../issues/ranged-hand-rig/README.md#korven-in-a-saved-world)
for the first-person iron sights. The comparison showed about 0.16 ms
more GPU time per frame and higher rendering CPU time, with about 87%
less animation CPU time. The K20 grip retains its existing index gap.
The Holo variant remains separate. [World models](world_model.gd) follow
the Survivor firearm presenter. KORVEN's magazine follows its separate grip
target. VORAN's frame, slide, magazine and trigger bind to existing sockets.
The viewer's preference controls presentation, leaving network item IDs,
shot authority and ammunition unchanged.

[The camera rig](weapon_view.gd) samples the approved take under player
control. Each confirmed shot uses one kick, one slide or bolt cycle and one
muzzle event. A held aim can continue indefinitely. Reload is the
four-second magazine take. The host checks the active slot and world
epoch before applying ammunition once at completion. The visible eye
supplies the shot origin and direction. The camera's field of view is
unchanged.

## KORVEN feedback

The palms stay on the grips while both forearms pivot at the wrists.
The support wrist travels farther back than the elbow. The firing arm
bends less. Hip fire keeps the hip stance, including through bursts.
See the [arm and mix checks](../../issues/ranged-hand-rig/README.md#korven-wrist-and-mix-1-january-2027).

As the stock presses into the shoulder the muzzle rises slightly, reaching its highest
point after the strongest backward movement. The next round carries the
remaining motion and velocity. Aiming reduces both the travel and lift.
Firing leaves the rendered background, aim ray and field of view still in
both foreground modes. The [fixed-camera replay](../../issues/ranged-hand-rig/README.md#korven-fixed-camera-1-january-2027)
checks the wrist path and a target in the rendered scene.

[Redwood and Quarry](../../authoring/ranged_weapons/NOTICE.md#redwood-and-quarry)
uses three prepared QOA voices through Stillwood. Your own shot
gets +10.5 dB before Weapons and Effects, matching the preview within
0.1 dB at 37% and 80%. Above that combination [Stillwood](../stillwood/README.md)
reduces the extra gain for burst headroom. Nearby players' shots and
the Ranger fallback retain their -2 dB trim. For listening checks record
the game mix without normalizing it. To rebuild an approved master,
invoke `res://tools/bake_stillwood.gd` through the protected headless
process. Use `-- --temporary --bake-korven-local` for `audio.korven.local`
or `-- --temporary --bake-korven` for the spatial `audio.korven` bank
(Timber Heavy). Update the corresponding pins and run
[asset publication](../../docs/ASSET_PIPELINE.md#publish-and-verify).
The base Stillwood bank does not need rebuilding.

## Reproduction

Run from TerraForest with the [protected launcher](../../authoring/ranged_weapons/check_game.py).
The bake requires the approved authoring sources. The game uses only
the published resource. See [asset provenance](NOTICE.md).

```powershell
py -3 -B tools/run_godot_check.py clyoan_motion --isolated-render --timeout 75 --require "CLYOAN_MOTION failures=0" -- --lab-exclusive-runtime
py -3 -B authoring/ranged_weapons/check_game.py bake --korven --isolated-render
py -3 -B authoring/ranged_weapons/check_game.py world --korven --isolated-render
py -3 -B authoring/ranged_weapons/check_game.py gates --korven --isolated-render
py -3 -B authoring/ranged_weapons/check_game.py bake --isolated-render
py -3 -B authoring/ranged_weapons/check_game.py world --isolated-render
py -3 -B authoring/ranged_weapons/check_game.py gates --isolated-render
```

The world check uses the most recently played local save read-only. It
creates a temporary inventory fixture in memory, drives the game's own
input handlers, checks the original save digest and stores pictures in
the run receipt directory. No real inventory is changed. The cost check
repeats the same fixed actions under each presenter.
