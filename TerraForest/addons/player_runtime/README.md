# Player inventory and construction

`NativePlayerMovement` remains the canonical motor for ordinary play and shared
sessions. Its explicit native input/state boundary is reused by authority and
bounded prediction/replay; `NativePlayerReplica` owns motion records, histories
and remote presentation. `player_driver.gd` binds the original controller/input/
presentation to that owner. An absent session keeps the original direct path.
Unsupported shared gameplay actions are restricted at this one driver boundary.
Optional avatar providers can supply a view without becoming physics owners.

## Experience and skills

Inventory → Skills exposes Mining, Woodcraft and Melee. Actual published mining,
natural harvesting, living-zombie damage and successful paid crafting earn XP;
levels grant points for native damage bonuses. The existing resource feed groups
XP notifications. `NativePlayerProgression` owns bounded transactions and the
binary `player_progression` compound-save component; old saves start at zero only
when that section is absent. Stable new skill IDs can be added through
`progression_rules.gd` without discarding saved ranks. Rules, limits, incomplete
survival/navigation features and evidence: [expansion contract](../../docs/GAMEPLAY_EXPANSION.md).

The [player UI guide](../../docs/PLAYER_UI.md) covers the Escape session menu, tool-owned Alt panels, development
mode, gameplay tools, selectable empty belt slots and player/chest drag-and-drop
controls. Existing IDs 1-4 now identify pickaxe, hatchet, building hammer and
assembly tool; inventory bytes and slots are unchanged.

The repair hammer now uses a Blender-authored R11 hand grip and strike. The
new shovel is item 5, crafted for two wood and two metal or obtained from the
developer pickup spawner. It has a two-handed digging animation, 200 durability,
static model icons and wear-preserving world drops. Existing starter belts and
saved inventories keep their contents. Both tools use the existing single
contact/recovery pipeline; see the [Blender sources and rebuild guide](../characters/authoring/Human.hammer_shovel.README.md).

Default world launches remain the free editor. `Play Gameplay Construction.cmd`
selects a separate `gameplay_construction` save slot and passes
`--gameplay-construction`. The HUD identifies the active construction mode.

Gameplay construction charges one unit per occupied prefab cell or individual
block: material IDs 0–3 map to inventory items 101–104 (brick, wood, concrete,
metal). All shapes currently have the same one-unit cost. Prefab totals are
cached in native code when the asset is configured; fetching costs is constant
work even for large prefabs. Removal gives no refund. Occupied individual cells
must be cleared before replacement. Construction undo/redo and free material
supply spawning are disabled in this mode. Editor behavior is unchanged.

This is not a complete survival mode. Gameplay terrain tools excavate only;
free terrain filling, grading and legacy terrain cubes are editor tools.
Static models use provisional recipes: metal beam costs 4 metal, floor panel
costs 8 metal, and doorway costs 8 concrete. The object palette shows the cost.
Gameplay placement debits inventory before native insertion and refunds native
rejection. Missing recipes reject placement. Object removal has no refund;
gameplay object undo/redo and resizing are disabled, while moving and rotating
existing objects remain available. Free editor placement and transform/history
controls are unchanged. Vehicle authoring still lacks a material recipe.
New gameplay inventories start with
tools and 64 units of each construction material. This is the default for a
missing loadout section, not a refill: saved inventories replace it exactly,
including depleted stocks and existing editor loadouts. Further supplies must
currently be prepared in the editor or crafted from mined stone/ore, except
wood, which can also be harvested from reachable forest trunks with E. The
mode defaults at launch and can be changed through the development menu; it is not stored in the world file or enforced by a
multiplayer authority. Opening the gameplay slot in editor mode allows editing.

Press **G** to drop one held item during active gameplay. Inventory selections,
menus, text entry and developer tools cannot invoke this shortcut. Every current
and future registered inventory item supports dropping when held, including
firearms, ammunition and coins. On foot,
this places one unit on clear supported ground in
front of the player. It rejects unavailable collision, occupied positions and
world updates without consuming the item. Native stack metadata preserves
quantity, tool wear and exact bucket contents. Text entry and menus suppress G.
Definitions live in `item_catalog.gd`, shared by inventory and pickup containers.
Legacy drops retain their save sections; the shared universal batch uses a small
parcel for items without dedicated ground art. See the
[required item-drop standard](../../docs/ITEM_DROP_STANDARD.md).
Pickaxe/hatchet world meshes now follow the current held R11 tools, including
wood/metal material detail. `tools/bake_tool_drops.gd` owns their separate
headless bake and freshness receipt; normal launch/export preflight repairs stale
drop outputs even when inventory icons are current. No icon atlas is rebuilt
solely to refresh these meshes. Restart a running game to replace cached meshes.
The editor uses the same paid inventory drop action; its separate free
supply authoring tool remains available.

Drops reuse the native bounded pickup stores and batched renderer. **ESC → Player
→ Physical item drops** defaults on and persists between normal sessions. Drops
fall with a small forward impulse, collide, bounce and sleep. Off keeps new drops
at their validated ground position; existing physical drops continue normally.
**Original-size dropped items** is a separate default-on Player preference. Six
current tools use their authored model dimensions (pickaxe 0.841 m, hatchet
0.688 m, shovel 1.147 m tall); off keeps the compact 35 cm bake. Instance bases
are scaled natively without scaling world coordinates. A shared offset anchors
the bottom and keeps render, targeting and physics consistent across size changes
and old saves. Items without authored-size metadata keep their current size.
The engine owns at most 64 resident native physics proxies, without per-item
scene nodes. Proxies enclose original-size tool bounds, or use the compact 34 cm
box for other drops; item art stays in its existing
batched orientation. Sleeping proxies can retire when the pool is full, leaving
their ordinary saved pickups. If all 64 are moving, a further drop is refused
without consuming the item. Pause, loading and unavailable collision suspend
motion. Native position, velocity and sleeping state save with the world, and
collection removes the proxy atomically. The synchronous coordinator
reserves a native pickup before consuming the selected inventory slot with its
revision check; rejection retires that reservation. Change signals run only
after both sides commit, marking the compound world for autosave. E recollects
one unit through the existing reach/occlusion checks. This is local gameplay,
not network authority. Targeted tests: `tests/inventory_drop.gd` and
`tests/inventory_drop_scene.gd`. `tests/inventory_drop_persistence.gd` verifies
drop and recollection through two autosaves and fresh provider/worker reloads;
shutdown writes are disabled so they cannot mask a failed autosave.

`NativePlayerInventory.consume_items(costs, expected_revision)` accepts 1–32
item/count pairs and stages deductions across the fixed 32 inventory slots.
Duplicate item rows are cumulative. Failure preserves both slots and revision;
success advances revision once. `can_afford` performs the same validation
without mutation. Neither method scans world content.

`grant_items(items, expected_revision)` and `can_receive` provide the matching
all-or-nothing grant/preflight operations. They accept 1–32 item/count pairs,
reuse existing stacks before empty slots and treat duplicate rows cumulatively.
An invalid row or insufficient capacity leaves all slots and the revision
unchanged. Successful grants advance revision once. Starter supplies use this
batch path. The caller must retain or otherwise handle an unaccepted reward;
these operations do not create overflow storage or retry deliveries themselves.

Natural-resource attacks use `NativeWorldDurability.preview_harvest` and
`harvest_hit` for damage-proportional rewards at animation contact. A normal
pickaxe/hatchet hit gives one matching stone/ore/wood per 30 actual damage;
weaker hits accumulate toward the same total rather than increasing the yield.
The lethal contact adds one extra unit plus the original destruction payout.
Fresh-node examples: tree +1, +1, +6 wood; mineral stone eleven +1 ore hits,
then +10; boulder seven +1 stone hits, then +26. Small natural cover uses its
catalog item; twigs/woody bushes use their smaller damage intervals.

The native operation checks inventory identity/revision/capacity before damage
is committed. The final contact also preflights the combined destruction reward;
failed world removal restores its provisional damage and items. Full bags refuse
the paying hit without tool wear. Existing sparse damage and inventory snapshots
retain progress; old partial damage does not pay retroactively. This path adds
no ticking node, GPU job or save section. Player-authored vegetation, built blocks,
furniture and vehicles retain their previous salvage behavior to avoid farming.
Terrain excavation keeps its separate receipt-based rewards below. See
[harvesting evidence and balance review](../../issues/progressive-harvesting/README.md).

`NativeRewardInbox` provides bounded pending storage separately from the loadout.
The world registers it as `pending_rewards`; older worlds receive an empty
default. It holds at most 32 distinct item IDs and 10^12 units per item in a
fixed 400-byte format. `accept(items, receipt)` stages the entire batch and
requires a positive, strictly increasing receipt ID. The saved last receipt
rejects duplicates and older receipts after reload. A caller must serialize
one receipt stream per inbox; out-of-order delivery is not supported.

`claim(inventory, items, expected_revision)` atomically transfers a requested
portion through native `grant_items`. Capacity, catalog or revision failure
preserves the pending stock. No callback or await splits the two mutations.
Snapshot both components together using world persistence. Snapshot validation
is structural; the outer compound archive supplies integrity checking.
An inbox at its limit rejects new receipts without partial changes; callers
must handle that rejection. This API does not itself establish multiplayer authority.

Mining automatically transfers receipts into available inventory space; there is no player-facing Claim UI. The persisted inbox remains an internal safety journal and overflow buffer. Existing saved receipts also deliver automatically. Full inventories retain excess without loss and pause further mining until room is available. Successful automatic delivery marks the world dirty for autosave.

In gameplay, `mining_rewards.gd` maps native removed samples 0/1 to stone (201),
8 to iron ore (202), 9 to copper ore (203), and receipt category 10 to Topsoil (211). Natural unpainted samples within two metres of original surface height classify as Topsoil during removal accounting; terrain material IDs and existing mesh shading are unchanged. One newly removed solid lattice
sample yields one raw unit; this is not exact physical volume. Other painted
materials yield nothing. Publication delivers one receipt identified by terrain
density revision. No-op/repeated cuts do not accrue resources. The terrain
admission callback rejects additive/road edits and conservatively checks inbox
headroom before excavation. This is bounded orchestration over at most four
commands and three reward types; accounting and inventory mutations are native.

Normal window close drains publication before saving. Direct synchronous
teardown with a pending gameplay edit disables new snapshot writes, retaining
the previous consistent save; unsaved progress can be lost in that fallback.
Receipt rejection likewise protects the prior save and stops further gameplay
excavation. Abrupt process termination cannot save uncommitted progress. The
free editor has no mining reward adapter or additive-edit restriction.

The Craft supplies row converts claimed resources using starter recipes:
2 stone → 1 brick, 3 stone → 1 concrete, and 2 iron ore or 2 copper ore → 1 metal.
These are provisional game rules, not physical manufacturing ratios. Select
1–1000 batches; `NativePlayerInventory.exchange_items` consumes inputs and
grants outputs as one main-thread transaction with one revision. Rejected
outputs restore all inputs and the original revision, and consumed input slots
can hold outputs. Recipes live in `crafting.gd` for bounded modding/UI use;
inventory work stays native. No crafting stations, timers or multiplayer recipe
authority are implemented yet. Successful crafting marks the world for autosave.

`construction_inventory.gd` coordinates synchronous main-thread native edits.
It debits before placement so successful building change signals observe the
paid inventory. Native placement rejection does not alter blocks; the
coordinator then restores the previous slots with the debit revision as a
guard. Rollback advances revision rather than making stale commands valid
again. No await occurs in this transaction. Reentrant construction is rejected;
a conflicting inventory mutation during rejected placement is reported rather
than overwritten. This is not a distributed transaction protocol.

Targeted checks: `tests/player_inventory.gd` and
`tests/construction_inventory.gd` and `tests/gameplay_loadout.gd` (headless). These verify inventory correctness,
native prefab accounting and placement rollback, not rendering performance.

## Wooden chest storage

`NativeContainerStore` supplies sparse inventories (up to 32 slots) keyed by placement ID
within one asset collection. Configure once from a registered player inventory;
nonempty entries share a private immutable item catalog. `snapshot(id)` returns a
`store_revision`; deposit/withdraw require that token plus the player's revision.
Successful transfers update both sides atomically. Empty views allocate no records;
withdrawing the final stack frees its contents row. Malformed snapshots reject
before mutation. Mutations are main-thread only; configured validation is immutable.

`storage.gd` connects the native store to the wooden chest model, E interaction,
reach/occlusion checks, inventory UI, native removal protection and compound saves.
The world uses 16 visible chest slots and a shared cap of 4,096 identities with
contents or locks. Unlocked version-three storage is 16 + 528*N bytes. Version
four adds an eight-byte lock count and 24 bytes per lock: stable ID, remaining /
maximum health and persisted random state. Old v1-v3 snapshots still load. Cold
contents remain resident. Accounting/encoding are native; UI is event-driven.
See [usage, verification and limits](../../docs/evidence/chest_storage/README.md).

Pass a registered `pick_item` as the optional fourth configure argument to enable
locks; the default disables them, and corpse stores reject the capability.
`seed_lock`, `lock_state`, `attempt_unlock` and `damage_lock` retain the same native
revision/atomicity boundary as transfers. Locked transfers reject even without UI.
`requires_protection` covers locked empty chests as well as nonempty inventories.
Lock picking has a ten-percent break chance; success reuses the pick, failure
consumes one and advances saved random state. Forced entry unlocks, never deletes
contents. No idle lock processing, model replacement or per-frame inventory scan.

`container_rules.gd` is the generation/balance boundary: one in five generated
chests, 180 lock health (twice normal chest health), lockpick item 213. Native
selection-independent storage validates all changes. This seeding runs only in
new-world generation, never on restore or existing player-placed containers.
Craft one metal into three picks or buy from a new world's trader. Existing
trader stock is not refilled on load. Test native debug/release with
`python tools/check_container_locks.py [--release]`; the separate
`container_lock_gameplay` adapter test does not qualify actual world picking.

### Host-owned world browser

Before adding `session_menu.gd` to the tree, the host may assign `world_browser_path` to its own PackedScene resource path. The default is empty, which omits the browser action. A missing/unconfigured destination refuses departure before saving or shutdown. TerraForest supplies its demo browser path from `demo/world.gd`; the player addon does not require that scene. The menu still requires its documented world-controller adapter contract.

Upright ladder instances support vertical scale from 0.25 to 4 while preserving
unit width/depth. Native movement keeps climbing speed in world metres per second;
rotated upright instances remain supported, while tilt, shear and horizontal
resizing are rejected. The prefab cellar uses a taller ladder through its floor
opening. Collision remains the shared batched model proxy.
