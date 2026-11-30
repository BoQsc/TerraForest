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
  Other items use the shared `pickups_0` / `pickup_stacks_0` batch and an original
  code-built parcel mesh. Custom ground art is optional. New item definitions do
  not add save providers, render batches, ticking nodes or per-type physics pools.
- Dropping and recollection transfer the complete native stack record, including
  exact quantity, wear and water volume. Labels identify the real contained item.
  E recollects the stack; an unsuccessful transfer leaves it intact.
- World readiness, supported clear reachable ground, capacity, revisions, focus,
  menus, death and on-foot checks still apply. A rejected drop retains the item.
  Holding G must not repeatedly drop through OS key repeat; typing in a text
  field and Ctrl/Alt/Meta+G must not invoke dropping.
- Dragging outside inventory panels/belt drops the whole stack; Shift-drag drops
  half. Worn clothing can first be moved into carried storage through Character.

**ESC → Player → Original-size dropped items** is optional and enabled by
default. Tools with `authored_scale` / `authored_size` mesh metadata use their
held-model dimensions; the six current tools carry that metadata. Off retains
the compact 35 cm bake. Items without size metadata keep their existing size.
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
proxies. Original-size tools use boxes enclosing their visible dimensions;
compact/fallback drops retain 34 cm boxes. Proxies do not rotate item art. Sleeping proxies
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
