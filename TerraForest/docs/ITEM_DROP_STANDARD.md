# Item dropping standard

Required behavior, 2026-11-04:

- **G drops one held item only during active gameplay** while aiming in the
  world. It does nothing in inventory, menus, text entry or developer tools.
  Selecting a backpack slot does not make it a G-drop target. G must never toggle
  flight. Equip an item on the gameplay belt before using G.
- Every registered inventory item is droppable, including tools, guns, ammunition,
  currency, consumables, clothing, materials, vehicles and filled buckets. There
  is no droppable whitelist, quest-item exclusion or opt-in flag.
- Register new item definitions and their stack/durability rules in
  `addons/player_runtime/item_catalog.gd` for built-ins, or package-owned
  `inventory.item` providers through `tf_gameplay/item_provider.gd` for optional
  packs. Bind the discovered world-owned catalog before restoring inventories.
  Immutable historical contracts preserve missing-pack IDs, stack rules and wear;
  actions/art withdraw while universal drop/recollection remains available.
  Player inventory and pickup containers
  share that schema. A host with an extended native schema passes it to
  `material_pickups.prepare(persistence, inventory_schema)` before loading saves.
- Existing item-specific pickup batches retain their save-section identities.
  Their visuals must follow the current held-item model, not an obsolete proxy.
  Pickaxe/hatchet are rebuilt by `tools/bake_tool_drops.gd` from current R11 tool
  geometry/materials. Launch/export preflight verifies model/import/recipe and
  output hashes independently of icon freshness. Run `tests/current_drop_models.gd`
  when changing their models or bake path; it compares every current tool triangle
  with the actual native pickup renderer. A generic fallback remains permitted
  when an item has no dedicated world model.
  Other items use the shared `pickups_0` / `pickup_stacks_0` batch and a tied
  cloth pouch when no specific art is available. Apples share that batch
  and display fruit using the existing instance order. The [asset pipeline](ASSET_PIPELINE.md)
  publishes textured profiles for the carbine and both Clyoan weapons.
  Each weapon lies on its side at its fitted world size. Native selection
  and physics resolve the shape from the carried item in the shared store. Custom ground art
  is optional. New item definitions do
  not add save providers, render batches, ticking nodes or per-type physics pools.
- Dropping and recollection transfer the complete native stack record, including
  exact quantity, wear and water volume. Labels identify the real contained item.
  E recollects the stack; an unsuccessful transfer leaves it intact.
- If E refills the highlighted empty gameplay belt slot, equip its contents
  once without requiring a wheel or number-key change. In co-op, wait for
  the host's inventory update. Collecting into a different slot must leave
  the current tool alone. Placement-only items keep their empty-hand pose.
- World readiness, supported clear reachable ground, capacity, revisions, focus,
  menus, death and on-foot checks still apply. A rejected drop retains the item.
  Holding G must not repeatedly drop through OS key repeat; typing in a text
  field and Ctrl/Alt/Meta+G must not invoke dropping.
- Dragging outside inventory panels/belt drops the whole stack; Shift-drag drops
  half. Worn clothing can first be moved into carried storage through Character.
- Right-click a stack of two or more to pick up half, rounded down, then
  left-click a destination. The source keeps any odd item. Escape cancels
  the split. Clicking outside a slot with this half never drops it into the
  world. Double-click a consumable to use one. Ctrl + right-click opens Use.
- Take All moves items from the container on the left into the backpack on
  the right. Fill compatible stacks first, then empty backpack slots. Leave
  overflow in the container and keep checking later stacks for a fit.
- While inspecting storage, Shift-click takes a whole stack into a compatible
  backpack stack or an empty backpack cell. If neither fits, leave it in
  storage. Shift-click a backpack or belt stack to store it. The separate
  toolbelt accepts deliberate drops. Keep all transfers on the same
  revision-checked inventory and container owners in solo and shared play.

**ESC → Player → Original-size dropped items** is optional and enabled by
default. Tools with `authored_scale` / `authored_size` mesh metadata use their
held-model dimensions. The publisher records spans for one-metre building
blocks, worn clothing and harvested ground models that the icon bake shrank.
The bucket already has its original dimensions and uses a fitted box.
The carbine, KORVEN and VORAN use their respective world dimensions
(77, 92 and 25 cm long). Turning the option off restores the compact bakes
and the carbine pouch. The Clyoan opt-out keeps its pouch in either mode.
Small supplies without authored size data keep their existing representation.
The native renderer scales instance bases, never world positions, and lifts the
model to preserve its bottom anchor. Physics boxes, ground/obstacle clearance,
collision-readiness bounds and pickup targeting use the same dimensions/offset.
Existing drops resize too; preference changes do not rewrite inventory or pickup
identities. Canonical coordinates and the existing motion snapshot format remain
unchanged, so both old saves and size-preference changes can reopen without a
position migration. Size is a saved global preference, not a per-save refill.
`tests/original_size_drops.gd` compares authored dimensions, actual native instance
transforms, floor contact, switching modes, preference reload and worn recovery.

Physical dropping, added 2026-11-04, is an optional global preference under
**ESC → Player → Physical item drops**, enabled by default. It applies to new
drops; disabling it leaves the existing static ground-placement path available.
Existing physical drops keep their simulation. The engine integrates gravity,
linear impulse, collision and bounce through a maximum of 64 native physics
proxies. Original-size items use boxes enclosing their visible dimensions.
Compact and fallback drops retain 34 cm boxes. Proxies do not rotate item art. Sleeping proxies
may be retired for new drops; if all proxies are moving, reject the new drop
before debiting inventory. Pickup identity, stack metadata, position, velocity
and sleeping state survive saves. Pause/readiness suspension freezes integration
while retaining collision registration. A missing `pickup_physics` section in
an older save restores empty physical state. Recollection removes a proxy only
after the native inventory transfer succeeds. This is a bounded drop simulation,
not unlimited persistent rigid-body residency for every loose world object.

Use the shared `NativePickupPhysics` pool and
[engine PhysicsServer3D](https://docs.godotengine.org/en/stable/classes/class_physicsserver3d.html),
never one script or active scene body per world pickup. `tests/physical_item_drops.gd`
checks defaults, preference reload, gravity, bounce, floor contact, pause/readiness,
mid-flight restore, metadata recovery, all item types and pool exhaustion.

Required regressions: `tests/universal_item_drop.gd` exercises every registered
definition and two future definitions without dedicated art, including metadata,
stack transfers, capacity rejection and fresh-provider reload. `tests/drop_key_standard.gd`
sends real G input through the actual world and gameplay belt, and checks that
inventory, menus, typing and developer tools cannot invoke it.
`tests/inventory_drop_persistence.gd -- --drop-item=601` checks universal
drops through two autosaves and three worker/provider lifetimes.

Evidence and scoped acceptance: [universal item-drop issue](../issues/item-dropping/README.md).

## What goes in the hand

The inventory ID determines ownership. The selected item's role determines
what the character shows. `ItemCatalog.placement_only()` is the shared test
for an empty hand. It does not change the placement rules or grant permission.

| Selection | In the hand | On placement or use | Dropped with G |
| --- | --- | --- | --- |
| Brick, wood, concrete, metal (101–104) | Empty | Point when the block is accepted | Original textured block |
| Furniture, fixtures, installed object packs and the barrel | Empty | Aim with the existing placement preview and point on success | Shared pouch |
| Vehicle (501) | Empty | Point on successful deployment | Existing vehicle pickup |
| Stone (201), grass clump (205), other harvested resources | Fitted resource mesh | Keep the existing terrain or planting action | Matching resource mesh |
| Books, food, clothing, salvage | Fitted item | Keep existing use or wear rules | Dedicated pickup |
| Carbine (7), KORVEN (8), VORAN (9) | Equipped weapon | Existing weapon controls | Fitted weapon profile when available |
| Apple (229) | Red fruit with a stem and leaf | Eat to restore 15% food | Same fruit in the shared batch |
| Water bottle (230) | Blue bottle with a narrow spout | Drink sweetened lemon water for 5% food | Same bottle in the shared batch |
| Coal and coins | Coal pieces or a coin stack | Keep existing item rules | Shared pouch |
| Dedicated equipment and filled buckets | Existing equipment presentation | Existing action | Existing batch or shared pouch |
| Other supplies and unavailable add-ons | Pouch unless an active pack supplies art | Only registered actions | Shared pouch |

Small stones are ground cover before collection. Collecting one grants
Stone, the same resource mining can yield. Harvesting grass grants Grass
clump. The item actually awarded by `ground_catalog.gd` matters. For example,
dry twigs can award Wood, which follows the building block rule. Eligibility
to plant a resource or fill terrain does not make it furniture.

Use the existing `FP_Place_Relaxed` one-shot. Selecting an object or aiming
at a preview never plays it. A rejected or pending request cannot trigger it.
Spending the last unit can clear a slot during the gesture. Switching to
another item must restore that item's presentation. Apply the same selection
rule to the local player, remote rig and any floating display fallback.

For new hand models, share the pickup mesh when appropriate. Keep the
accepted `Human.item_hold.res` animation. Set the intended span in
`item_models.gd`, then run `tools/bake_item_hold_mounts.gd` in Godot to fit
the underside to the sampled right palm. The target clearance is 1 mm.
Do this offline. Unfitted optional meshes use their own dimensions and the
palm plane. Inspect the result from multiple views since a sampled contact
test cannot establish a plausible grasp. Use a shaped pouch for missing
art and keep the label tied to the native stack. No icon cards, featureless
boxes or extra per-drop nodes.

Run `py -3 -B tools/run_godot_check.py item_presentation --isolated-render --require "ITEM_PRESENTATION failures=0" -- --measure`
for the catalog audit, hand and drop sheets. Also run `carried_objects`,
`item_hold_integration`, `player_presentation` and the drop checks above.
See the [visual issue](../issues/held-item-colors/README.md).
