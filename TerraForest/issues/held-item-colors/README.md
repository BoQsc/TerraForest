# Held items, placement and drops

## Owner choice

On 2026-12-15 the owner requested control over the one-time stocking
pass introduced in `f8dba78f`. Previously an ordinary writable load
could start stocking a town without confirmation. Existing worlds now
wait for **My worlds → Manage world → Town supplies → Update & play**.
Town supplies starts checked when available. Uncheck it to update only
Blackridge. Cancel remembers the choice and leaves the save unopened.
New worlds keep their generated supplies. The tab image below records
the earlier interface before the [checklist](../trader-travel/README.md#manage-world).

The checklist test `20261215T082741931025Z` used an in-memory town
to confirm a single save for supplies and a road stop. The new
[selector capture](../../reports/checks/20261215T082835008789Z/first_ui.png)
shows both choices checked on the disposable world_09.

![Manage world with Town supplies selected](images/manage-town-supplies.png)

The local source check `20261215T080744347153Z` passed 92 assertions.
The [capture](images/manifest.json) shows the disposable world_09 with
Town supplies selected, its permanent-save warning and Cancel focused.
The browser check covers stale previews, changed slots, switching tabs,
one launch per confirmation and suppression of repeated offers. The
earlier `20261215T080458894980Z` passed in Godot but post-run archival
encountered a busy engine. The rerun completed through retention.

The headless room test `20261215T081208419740Z` used an in-memory save
callback. It verified that unapproved and partially stocked towns wait,
an approved pass saves its outstanding furniture, and completed passes
cannot restart. The 29 trade and chest checks in `20261215T081234941690Z`
include old empty chests, occupied chests and no refill after collection.
The separate TraderRide shop harness now requests supplies for its private
legacy fixture. The fresh-copy ride campaign was not run for this change.

The project compiler caught three outdated browser test overrides in
`reports/project_script_compilation/5e778de4fff67b72706324f9a2f5e6c888b33f3c73854870640452c56ca01c83`.
After matching the optional update argument, all 1,946 scripts compiled
in `7e7550cc066aa78c87a7ae9e0911a58ee8c5010f08aac59a0fb95e45252f6f0e`.
The compiler does not execute the Continue, cancellation or generation
test bodies.

The read-only island test `20261215T080812586165Z` passed the supply
checks but failed to find a shortcut door in the final mine check. The
capture shows the door. Repeating the same command without changing
the door or its check passed all 18 assertions in `20261215T080953833702Z`.
Both verified unchanged fixture files. The intermittent door lookup
remains unexplained. If it recurs, capture the door collection's paging
state and the returned placement patch at the lookup. The runs also
reported a RAM warning and the existing general_world.png export warning.

See the [supply rules](../../docs/GAMEPLAY_EXPANSION.md#loose-food-and-reading-material-2026-12-15)
and [remaining checks](../../docs/WORLD_FOUNDATION_STATUS.md#2026-12-15--apples-and-loose-town-supplies).
No owner save was used to test a writable update. Packaged UI, player
feedback and a two-computer session remain open.

## Loose town supplies

Source review on 2026-12-15. See the [placement and use rules](../../docs/GAMEPLAY_EXPANSION.md#loose-food-and-reading-material-2026-12-15).
Pick up a red apple from a kitchen counter and a book from a writing
desk with E. Equip each and left-click, or double-click it in inventory.
Try dropping an apple beside a coin pouch. Each should keep its own shape
and return the corresponding item.

![Apple in the open hand in row six](images/hands-supplies.jpg)

Row six shows the red apple, stem and leaf on the palm. The sampled
gap is 1.034 mm. Field manual and can crops on the bottom row show why
these close views alone cannot establish visibility while moving.

![Apple and pouch pickups, plus four stocked surfaces](images/drops-supplies.jpg)

Row six shows the apple and two pouches in the shared pickup batch. The
bottom row shows an apple on a counter, a field manual and survey journal
on two desks, and a letter on a table. These four views use the same
camera size. They are in-memory fixtures with normal models and a fixed
seed. See the [capture manifest](images/manifest.json).

The isolated render `20261215T023148963622Z` checked 178 catalog entries
and recovered 11 supplies from 12 surfaces. A fully covered table stayed
clear. Read-only data stayed unchanged. The check resumed four unloaded
tables after restoring the old chest ledger and the new partial record.
Collected items did not reappear after restoration. Player feedback,
whole-town frequency and two-client review remain open as described in
[foundation status](../../docs/WORLD_FOUNDATION_STATUS.md#2026-12-15--apples-and-loose-town-supplies).

The furnished-building check `20261215T024844348897Z` used seed 1703
on 12 catalog layouts at four rotations each. It placed 23 apples, 13
field manuals, 16 survey journals, 20 letters, 10 tins of beans, 19
loaves and 15 portions of berries. The full in-memory placement loop
took 52,609 microseconds across all 48 buildings. A second pass added
nothing. This is a fixture measurement. It cannot predict frame times
while streaming. The survival UI and condition checks passed in
`20261215T024938315012Z` and `20261215T024955816744Z`.

The trade fixture `20261215T030210070760Z` found apples in five and
reading material in three of its 15 unlocked chests. All 26 checks passed,
including unchanged occupied storage and 12 apples for a fresh trader.
Earlier run `20261215T025719745176Z` had a stale expectation that only
copper wire matched "wire". Both copper ore and wire already have that
keyword. The new check verifies both results and the unique apple match
for "fresh fruit".

The read-only Wild_Forest sprint and jump routes used 30 seconds of
uncapped movement from the saved pose (`20261215T023853872276Z`, 2,045
frames) and the apartment front (`20261215T025012196166Z`, 3,666 frames).
Both were valid with occlusion off, zero terrain uploads and no block
index. Both reported a RAM warning and exited 2 on the separate capacity
target. They check rendering safeguards. The read-only routes skip
stocking, so neither measures a writable town upgrade.

Keep the failed runs under `reports/checks`. The first run
`20261215T020441148243Z` exposed a script type error. The second rendered
attempt `20261215T022854040004Z` used an inventory missing the fixture's
add-on item. The passing run registers it in both inventories. Earlier
launches blocked by busy runtime ownership or storage admission supplied
no game results.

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
