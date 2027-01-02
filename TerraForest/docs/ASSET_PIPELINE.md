# Asset publication

Register new assets and replacements in the [catalog](../authoring/assets/catalog.json).
Run the [deprecation lookup](DEPRECATIONS.md) and [intake review](../CONTRIBUTING.md)
first. Keep the stable key across revisions. Preserve save IDs and existing
settings. Never derive replacement policy from a filename or generator.

## Default activation

KORVEN and VORAN are enabled by default on Survivor in first and third
person, including local and remote Survivor characters. Inventory icons and
dropped weapon profiles follow the same viewer preference. Choose **Esc →
Addons → Clyoan weapons** to opt out or switch back. Original keeps its
own character rig. Existing item IDs, ammunition and saves are unchanged.
No local bake, game argument or configuration migration is required.

From TerraForest run the protected comparison below. The first run tests
the ordinary default, disables it live and re-enables it. The second runs
the fixed workload with the explicit opt-out from the start. This is a
comparison of the two supported settings on the same publisher. See the
historical measurements below for the original implementation.

```powershell
py -3 -B tools/run_godot_check.py asset_presentations --isolated-render --timeout 60 --require "ASSET_PRESENTATIONS failures=0" -- --lab-exclusive-runtime
py -3 -B tools/run_godot_check.py asset_presentations --isolated-render --timeout 60 --require "ASSET_PRESENTATIONS failures=0" -- --lab-exclusive-runtime --baseline
```


The saved-world checks use the latest local slot read-only, inject an
inventory in memory and verify the save digest after shutdown. The
preference fixture lives in the check's report directory.

```powershell
py -3 -B tools/run_godot_check.py clyoan_saved --isolated-render --timeout 195 --require "WEAPON PASS world" -- --weapon-check=world --lab-exclusive-runtime
py -3 -B tools/run_godot_check.py clyoan_saved --isolated-render --timeout 195 --require "WEAPON PASS world" -- --weapon-check=world --lab-exclusive-runtime --korven
```
## Publish and verify

Run from TerraForest using the protected runner. No running editor is needed.

```powershell
py -3 -B tools/run_godot_check.py bake_assets --isolated-render --require "ASSET PUBLICATION current" -- --publish
py -3 -B tools/run_godot_check.py bake_assets --headless --require "ASSET PUBLICATION current"
py -3 -B tools/check_assets.py
py -3 -B tools/check_experience.py --plan
```

The [publisher](../tools/asset_pipeline.gd) fingerprints the catalog, builder,
runtime reader, sources, notices and hand-authored outputs. Matching receipts
skip rendering. A stale dependency rebuilds the registered set. Outputs are
reopened before installation, with the receipt installed last. Launch and export
call the same publisher through the [icon preflight](../tools/ensure_item_icons.gd).
Runtime lookups use [the published index](../addons/tf_content/asset_library.gd).
No source GLB, file scan or viewport is required in a packaged game.

Stage intentional input changes, the [receipt](../authoring/assets/publication.json),
[published resources](../addons/tf_content/published), script identities, notices,
role consumers and tests together. Run `py -3 -B tools/check_assets.py --staged`
and the affected protected experience checks. The index check reads the staged
blobs even in a checkout with other work. When retiring a key, explicitly review
and remove orphaned products after checking all old consumers and fallback rules.

## Register an asset

Choose a unique lower-case dotted asset key, an existing intake notice and a
source path under the project. Set `item` only for an inventory item. A building,
tree or animation does not need an item number. Use the existing inventory
catalog, placement and add-on registration for availability, recipes and rules.

* **rigid** imports a GLB and merges its rigid parts by material. Default output
  is a static body. Name moving groups in `parts`, list demonstration-only
  meshes in `exclude` and specify required source animation names in `clips`.
  Unlisted meshes go into the body. The optional `fit` applies Y yaw in degrees,
  then XYZ scale and metre offset. Check the published bounds and bind moving
  parts to actual sockets. Set `icon` and `drop` where applicable. `icon_yaw`
  defaults to 90 degrees. Inspect the profile for a useful silhouette.
* **supply** runs the existing [procedural pickup recipes](../tools/pickup_meshes.gd)
  offline. Each published `hand` mesh is reopened and compared with every
  source surface array. The seven existing shapes retain their dimensions
  and materials. The universal pouch has a stable key without an item ID.
  The publisher also builds one batch for apple, pouch and firearm profiles
  in both sizes. Prepare the batch and its textures with the world so the first
  visible drop only updates instance masks. Keep a separate set of masks
  per world.
* **published** registers an existing specialist bake or non-mesh asset.
  Declare its `source`, `license`, `notice` and named `roles` with runtime
  paths under `res://addons/`. Examples include a rigged scene, vehicle,
  collision resource, terrain material, sound and animation library. Run the
  specialist builder first, then pin the reviewed source and each role in
  `approved`. Look up any registered output with
  `AssetLibrary.role(key, role_name)`. Connect the consuming addon and add a
  representative test. The existing granite pick sound demonstrates this path.
  Registration alone does not spawn content or author
  an animation, collider, gameplay behavior or network protocol.
* Pin fitted inputs in `approved` by role and `source` SHA-256. A first-person
  role requires both pins. When a fit changes, rebuild it, check motion and
  alignment and update the reviewed pair. Do not copy new digests just to
  satisfy a check. Keep provenance and any compatibility decision current.

## Example of a specialist asset

A sound, rig, collider or scene can use `published` without inventing an
inventory item. For example, `audio.survivor_pick` records the reviewed
granite strike. The catalog pairs the authoring input with the shipped
output. Register any additional outputs by role. A changed input or output
requires review even if the filename stays the same. A consumer that uses
the published index reads the path and loads the resource as usual.

```gdscript
const AssetLibrary = preload("res://addons/tf_content/asset_library.gd")

func resource_for(key: String, role: String) -> Resource:
    var path := AssetLibrary.role(key, role)
    return load(path) if not path.is_empty() else null
```

## Human models

`character.survivor` records the [lab GLB](../authoring/lab_survivor/survivor.glb)
and the specialized `body` output. Rebuild the
[playable package](../authoring/survivor_controls/README.md#publish-the-playable-survivor)
before refreshing the catalog hashes. The runtime checks that the fitted
hands carry the registered GLB hash and belong to that body. The publisher
verifies both files. Staged verification resolves the Git LFS object and
checks its byte count and hash against the indexed pointer.

The catalog's `seated` recipe derives the `seated` role from that same
body, including the two relaxed hand slots. The publisher builds Godot
distance levels for the dense surfaces and strips the material references.
The runtime [package](../addons/addon_character_calibration/anatomy/survivor_package.gd)
verifies the GLB hash and reuses the player's surface materials. The
[seat adapter](../addons/player_runtime/trader_seat.gd) applies the levels to
occupants only. The torso, rig, eyes' tracking data, joint shaders, clothing
and inventory choices keep their existing sources. Check the cap with an
unequipped passenger as well as both outfits. Rebuild through the shared
publisher after changing any recipe input.

When changing the body, compare the local first- and third-person views,
portrait, remote avatar, walking trader, seated driver, passenger and boat
crew. Check the [migration status](../issues/trader-presentation/README.md)
before assuming every consumer is active. Clothing remains a separate set
of inventory IDs, with one skeleton per wearer. Preserve the explicit
Original setting and the player's local H01 override.

## Weapons

Items 8 and 9 retain their original inventory, network and ammunition
identities. The Carbine (7) has no separate Clyoan match and remains unchanged.
The saved Clyoan preference also controls the inventory icons
and the appearance of dropped weapons. Original retains its own character model. The old weapon
meshes remain available for the explicit opt-out. Compatibility is recorded
in the [deprecation register](deprecations.json).

KORVEN and VORAN use the approved [Survivor takes](../addons/addon_clyoan_weapons/README.md).
Their fitted scenes remain separate from world art. The same source produces
a world model with a 256-pixel texture limit and a 128-pixel inventory view.
The publisher fits each extruded outline to the width, height and length of
the assembled weapon on its side. It measures the visible contour independently
of icon padding. The carbine uses only the rigid equipment surfaces from the
approved motion library. The shared mesh includes the old compact geometry
for live switching. Both sizes use the same material, instance order and
floor anchor. The published index supplies physical dimensions to a headless
host without loading weapon meshes. Keep the shared pouch for missing art.
The physical drop pool, save sections, ammunition and item identities remain
unchanged. See the [drop standard](ITEM_DROP_STANDARD.md) for sizing of
dedicated batches and fallback behavior.

The VORAN mesh binds each moving group to an existing Survivor action
socket. The character rig retains the [movement library](../authoring/survivor_controls/README.md#multiplayer-weapon-motion).
To republish its geometry-free mechanical rig after a motion change, run
`py -3 -B tools/run_godot_check.py bake_weapon_action --headless --require "ACTION CLOCK verified" -- --publish`.
Repeat without `-- --publish` to verify only. Review the socket bindings and
clip timings before updating the approved action resource in the catalog.
The ground-only bucket consumer uses the unchanged pickup resource directly.
The separate pail and bail stay with the held animation. The presentation
test checks identity against the previous mesh provider.

Test opt-out and re-enable, explicit Original, first and third person, two
observers, blocked controls, holster and reload interruption, mixed pickup
batches, item recovery and restart. Keep the [drop standard](ITEM_DROP_STANDARD.md)
and [paired hand review](PLAYER_VIEWS.md#paired-hand-standard). Use
`asset_presentations` with isolated rendering for the fixed 180-tick comparison.
Check both full session variants before retiring any compatibility resources.

## Comparison on 1 January 2027

Use the two protected runs under [Default activation](#default-activation). Each covers two
Survivors, 32 mixed drops, 180 measured frames and 360 actor advances with
fire and reload at the same ticks. The default run also exercises camera release,
cancelled and completed reloads, early fire denial, individual moving parts,
both icon identities, compact bounds and a live opt-out and re-enable.
The playback test uses local replicated characters. It cannot certify two
physical hosts.

The two matched comparisons against the original implementation used the
same protected scene on revision `da9bc15c` plus the test fixture. Find these
UTC run IDs under `reports/checks`. The two original runs are
`20270101T061120839708Z` and `20270101T061220824501Z`. The corresponding
published runs before adding the trial switch are `20270101T061143865237Z`
and `20270101T061244264115Z`.

| Measurement | Original runs | Published runs |
| --- | ---: | ---: |
| Setup, ms | 1133.128 / 1145.891 | 1146.025 / 1125.772 |
| Setup memory growth, bytes | 16,927,588 both | 16,496,074 both |
| Added objects after setup | 807 both | 770 both |
| Godot static memory peak, bytes | 219,110,550 both | 219,215,570 both |
| First visible pickup update, ms | 0.418 / 0.428 | 0.622 / 0.581 |
| Actor and pickup CPU total, ms | 50.322 / 50.074 | 51.048 / 48.974 |
| Render CPU per frame, ms | 0.175 / 0.170 | 0.145 / 0.142 |
| GPU per frame, ms | 1.598 / 1.665 | 1.140 / 1.299 |
| Mean draws per frame | 42.02 both | 19.02 both |
| Mean primitives per frame | 140,343 both | 140,231 both |

The loop added zero live objects at the sampled high point. Object counts
do not measure all allocator traffic. Both actor updates together with a
pickup update took 278–280 microseconds per tick originally and 272–284
with publication. The two comparisons support a draw reduction and lower
retained memory. CPU results overlap. GPU timing varied across other runs
and frozen pose windows. These numbers do not predict whole-game timings.

The first Survivor load increased the static allocation peak by 105,020
bytes and the first visible pickup update took up to 0.204 ms longer.
The final switch comparison, ordinary `20270101T061600085525Z` and trial
`20270101T061611778818Z`, showed the same direction with a 25,078-byte
difference and a 0.443 vs 0.540 ms first update. Both sides of that last
comparison already use published supplies. Keep the two baselines distinct.
On 1 January 2027 the maintainer accepted the roughly 103 KiB transient
peak increase for these two weapons and requested normal activation.
The publisher now ships one shared pickup batch. The explicit opt-out
selects the legacy appearances using the same instance masks.

Earlier runs `20270101T055848359271Z` and `20270101T055948485330Z` deferred
the batch until first use and took 18.301 and 19.807 ms on that update.
Do not reintroduce that delay. Run `20270101T052150542529Z` exposed a stalled
offline draw that prevented reloading. The offline camera now advances the
existing action clock, and the renderer can release it when switching views.
The trial passed this regression in `20270101T061837464578Z`.

## Default weapon verification on 1 January 2027

The read-only saved-world checks on the staged changes passed 94 VORAN
assertions (`20270101T085805888492Z`) and 89 KORVEN assertions
(`20270101T085848383256Z`). Both checks verified the original save digest,
a separate settings fixture, live opt-out and re-enable, ammunition,
camera transitions, the equipped slot and the ammunition counter. They
drove both normal and interrupted reloads through the game. KORVEN
also ran through a full magazine and resumed fire after reloading.
Solo third person carries the model and prompts the player to switch to
first person to fire. Session control remains with the existing authority.

The first saved-world check (`20270101T085036362735Z`) exposed a 0.122 mm
rounding error in the sight measurement far from the world origin. Both
drivers now walk the actual parent transforms back to the active eye,
reject detached parts and keep the original 0.1 mm tolerance. The first
third-person captures showed the old HUD titles despite the correct models.
The new checks require the displayed name to follow the equipped model.

The unforced presentation run (`20270101T085938017285Z`) measured 19.02
draws per frame, 53.106 ms of actor and pickup CPU time across the fixed
sequence, 0.151 ms render CPU and 0.982 ms GPU per frame. Setup added
16,496,074 bytes and 770 live objects. The static peak was 219,226,230
bytes. First visibility took 0.661 ms. The explicit opt-out
(`20270101T085411907635Z`) used 42.02 draws and peaked at 219,226,842
bytes with the same shared batch. These runs exercise the new activation
path. Use the matched pairs above for the before-and-after comparison.

### Save and interaction coverage

The Last World replay (`20270101T091127432636Z`) opened a playable read-only
snapshot, switched between Survivor and Original, exercised movement and
checked the source digest. The two physical drop fixtures
(`20270101T091059271177Z` and `20270101T091113480030Z`) used items 8 and 9.
Each verified pickup identity and position on disk, restored the pending
physics body, collected once and reopened again to exclude duplication.
Run from TerraForest with the protected launcher.

```powershell
py -3 -B tools/run_godot_check.py inventory_drop_persistence --headless --require "failures=0" -- --drop-item=8 --physical-drops
py -3 -B tools/run_godot_check.py inventory_drop_persistence --headless --require "failures=0" -- --drop-item=9 --physical-drops
py -3 -B tools/check_experience.py --run --id player.craft_firearms --id player.save_publication
```

The crafting check (`20270101T091305931847Z`) still addressed the first
four recipes as building materials after the firearms moved ahead of them.
Look up exact inputs and outputs, and check weapons 8 and 9 with cartridges
223 and 228. The failed-close fixture (`20270101T091400697573Z`) installed
a custom mining callback but omitted the shutdown protection installed by
`MiningRewards.attach`. Exercise that same protection and verify the previous
checkpoint digest before reopening. Neither fixture changes live recipes
or save handling. The corrected fixtures passed 22 crafting assertions
(`20270101T091836759846Z`) and 19 save-ordering assertions
(`20270101T091845300240Z`), including the exact checkpoint digest after
forced teardown.

Keep legacy presentations for explicit opt-outs and Original. Before a
release, complete physical multiplayer, export parity, combat, focus,
progression, movement and full vehicle travel reviews. See the
[experience registry](experience_registry.json) for the separate gates.
