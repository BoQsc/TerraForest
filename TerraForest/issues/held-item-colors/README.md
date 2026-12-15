# Held items, placement and drops

## Selection and pickup review, 2026-12-15

Status is improved in source. Player review is pending. The player reported
plain yellow or untextured cube drops and objects on the palm. Keep the
existing textured building blocks. Selecting a block or a large object
should leave the hand free for the original pointing gesture.

The [item standard](../../docs/ITEM_DROP_STANDARD.md#what-goes-in-the-hand)
lists the roles. The old attachment treated everything outside a handful of
equipment IDs as a small item. That included furniture icons on a token and
a miniature vehicle. It centered most models at a fixed height. Using the
622 samples from the accepted hand pose, the baseline showed a 38.23 mm
gap under the lockpick and 29.16 mm of penetration for dry twigs. The
stone intersected the samples by 3.68 mm. The grass gap was 6.08 mm.

![Previous first-person hand views](images/hands-before.jpg)

Before, source `60386746`, first-person crops from a neutral in-memory
stage with a 75-degree vertical field of view. The third row shows actual
textured cubes occupying the hand. The bottom row includes the table
token and a miniature vehicle.

![Previous pickup meshes](images/drops-before.jpg)

Before, the same source, orthographic views of the pickup mesh resources.
The plain ochre boxes share batch zero. Textures on the separate building
block meshes are visible. This reproduces the generic box, without
establishing which item the player saw in their world.

![Fitted items, empty hands and the placement gesture](images/hands-after.jpg)

After, local changes to the first-person rig. Brick, concrete and the
wooden table show the existing placement gesture 26 frames into a 60 Hz
playback. Wood, metal and the vehicle show selection at rest. The same
rule applies to each of the four materials. These are close crops, so
some larger items extend outside the tile.

![Native pickups after dropping the same samples](images/drops-after.jpg)

After, one actual native pickup per tile. The original block textures are
visible on all four materials. The tied pouch replaces the generic box.
Coal, coins, the sample add-on and table use that shared pickup batch.
Each item was granted, dropped and recovered by ID. The camera fits each
model individually, so these views compare appearance and omit world scale.

All sheets use Godot 4.7.2 Forward+ with an RTX 4050 Laptop GPU on an
isolated desktop. No world, seed or player save is involved. See the
[capture manifest](images/manifest.json) for provenance and file hashes.
The original procedural mesh code is Codex-assisted 0BSD. New mount
measurements use the existing CC0 hand data and in-project meshes. No
external models or textures were added.

### Checks

The [catalog check](../../tests/item_presentation.gd) in
`reports/checks/20261215T013817141084Z` found 123 placement selections,
20 dedicated equipment states and 34 ordinary items. It checked a future
ID separately. Three ordinary entries share the fallback pouch. The
[palm fit](../../tools/bake_item_hold_mounts.gd) on all 32 distinct ordinary
meshes was within 0.048 mm of the 1 mm clearance target at the sampled
points. Stone measured 1.014 mm, grass 0.972 mm and the lockpick 1.035 mm.
This tests the underside in the accepted hold pose. It cannot certify
finger contact through every animation or optional add-on.

Blocks, objects and vehicles now use a common success receipt in
[co-op gameplay](../../addons/addon_coop_gameplay/gameplay_domain.gd).
The host and guest check which slot and item paid for placement. A
different active selection takes precedence over late feedback. The
[hand integration check](../../tests/item_hold_integration.gd) passed 126
checks in `20261215T014403953016Z`, including simulated host and guest
vehicle confirmation. Co-op construction passed 149 checks including
the serialized table receipt in `20261215T015122651906Z`. The carried
object and remote avatar checks passed in `20261215T015135171834Z`
and `20261215T015145949600Z`. Live two-client review remains open.

Earlier checks under `reports/checks/` include an unusable first capture
(`20261215T011258464492Z`), a failed check of the compact salvage bounds
(`20261215T011955250429Z`, corrected before the final run) and an earlier
passing view that missed the moving wrist (`20261215T013538269143Z`).
The final check steps the gesture and verifies wrist movement. The
universal item, physical drop, original-size and G-input checks passed
in `20261215T013600191002Z`, `20261215T013314977971Z`,
`20261215T013308576199Z` and `20261215T013323860720Z` respectively.

The movement checks used the existing Wild Forest save, uncapped at
1080p for 30 seconds with sprint and jump. The apartment route
(`20261215T014723967305Z`, 3,285 frames) and saved pose
(`20261215T014855651319Z`, 1,947 frames) both kept occlusion off with
zero terrain uploads and no block index. Both returned exit 2 with RAM
warnings and missed the separate frame capacity target. These runs
verify rendering safeguards only. The first saved and apartment runs
(`20261215T013352557569Z`, `20261215T014309620052Z`) were invalidated
by source changes during the runs. Town sign preparation passed 28 checks
in `20261215T013320653853Z`.

### Reproduce and finish review

Equip each building material, then furniture and a vehicle. Aim at a
valid surface, then an invalid one. Confirm a successful placement shows
the old gesture and a refusal leaves the hand idle. Check another
player's view and switch back to a small stone, grass and the lockpick.
Drop one of each with G, compare the pickup to its label and recollect
with E. Check a full stack and a last unit. Repeat in first and third
person during movement. Record an item ID, build, lighting and screenshot
if a dedicated model still looks untextured. Keep user acceptance and
two-computer comparison open until those views have been reviewed.

## Earlier material override fix

Updated 2026-12-12 · Improved in `7cbc37ff` · Player review pending.

The player reported white books and cubes. To check the same path, equip a
building material, select a field manual, alternate the manual with food and
a journal, then equip furniture. Repeat with first-person shadows on and off.
No image of the white item itself was supplied. The annotated HUD reference
shows the intended chat placement.

## Changes and checks

The manual and journal already have vertex colors. The first-person depth
helper registered the original surface count and overrides once. Reusing the
attachment for a different mesh could leave the previous surface material
active. The helper now refreshes every surface at the swap, preserving vertex
colors, textures and the initial sort offset. Materials, resources and clothing
reuse existing models where available. Other generic items use a faceted
holder with the catalog icon where one exists. The selected hand animation,
physical drop sizes and saved item data are unchanged.

The carried-object check `reports/checks/20261212T185356466629Z` passed 257
assertions, including ten consecutive mesh and protected material swaps.
`20261212T184219371254Z` missed a manual-use transaction on the slow equip
path. A queued click now follows the actual equip clip and cancels on an
item, slot, revision or session change. `20261212T185254353610Z` passed all
38 toolbelt checks, including successful reading and cancellation.

## Remaining review

Compare the reported items in the same camera and light on both clients.
Record item IDs for any remaining white surfaces, including whether the item
was held, previewed, placed or dropped. These checks cover material selection
and book use. They do not establish the appearance of every add-on item or
provide original models for all furniture. The earlier
[hand animation review](../generic-item-hand-pose/README.md) remains separate.
