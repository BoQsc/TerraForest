# Player creativity through reusable actions

**Design proposal.** The examples below describe proposed controls. They do
not run in the current console. Existing permissions and capacity limits stay
in force until the corresponding checks pass.

## What a player could do

Point at the ground, pick an object from the world or search by name, and
choose **Repeat**. Drag out a row, then drag sideways to add rows. Adjust the
spacing, rotate the whole arrangement, and see the count and blocked sites
before placing anything. Save the arrangement with a replaceable object slot.
Someone else can reuse the same layout with a different object.

For example, Clyoan could make a 50 by 40 field of explosive barrels with
2 m between centres. Remove the two middle columns in the preview to leave a
firebreak. On flat ground the [existing barrel rule](../addons/player_runtime/combat_world.gd)
requires a distance **strictly below 6 m**. The player can control the chain
with a gap, using only selection, repetition, deletion and ordinary damage.

| Columns removed from the middle | Closest centres across the gap | Barrels reachable from the left corner | Barrels outside the chain |
|---|---:|---:|---:|
| None | 2 m | 2,000 | 0 |
| One | 4 m | 1,960 | 0 |
| Two adjacent | 6 m | 960 | 960 |

These are geometric predictions for fixed positions with no other ignition
source. They give a test for the game, including the exact distance boundary.

The same row could hold chairs facing a stage or fence sections along a road.
Later, let players use a saved [workshop selection](../addons/tf_authoring/README.md)
as the repeated unit, so a table and chairs can become a dining hall.

## What should happen automatically

**Implement each action once for a kind of thing. Every compatible definition
inherits it.** A new chair should require no console, tool or pattern code.
A genuinely new behavior still needs an owner that knows how to perform it,
validate it, persist it and account for its cost.

| Existing source | What the tools can infer | What the owning system must decide |
|---|---|---|
| [Inventory](ITEM_DROP_STANDARD.md) | Search by name and ID, show an icon and stack quantity | Grant, drop, collect, wear and metadata rules. An inventory entry alone says nothing about placing a live object. |
| [Registered object packs](../addons/structures/pack_registry.gd) and [world models](../addons/tf_content/model_provider.gd) | Stable key, bounds, supported mount and available placement actions where defined | Support, fit, collision, ownership, cost, save identity and any special state |
| [Workshop designs](../addons/tf_authoring/README.md) | Select, copy, rotate and reuse a saved design | Dependencies, history, aggregate cost and compound placement |
| [Creatures and vehicles](../addons/player_runtime/developer_spawn.gd) | Discover available kinds and show spawn options | Population, residency, safe spawn and occupancy. Repeating a static model cannot create a working vehicle. |

Build a read-only view of the active providers and their player-facing
operations. Join by stable item and model identities. Display names can
change or collide. Give a barrel an ordinary placeable definition at its
[existing registration](../addons/player_runtime/combat_barrel.gd), retaining
item `222` and model `combat/explosive_barrel/v1`. Its combat owner keeps the
explosion behavior. Remove the need for separate barrel cases in each tool.

The 11 structure packs currently contain 110 distinct item IDs. Of these,
98 use floor mounting and 12 require a wall. That is a ready-made test set
for discovery and filtering. Mounting alone cannot establish that a site is
clear or a large batch is affordable.

Derive argument types and defaults from [registered handlers](../addons/tf_runtime/engine/command_dispatch.gd).
Supply player labels, units, useful ranges and permission checks once with the
action. Reflection alone cannot determine who may do something or whether it
can be repeated. Expose only operations intended for players. Keep internal
methods, raw scene paths and arbitrary script execution out of the console.

Use the same view for the Objects tool, pick-at-aim, F1 help, completion and
saved layouts. Refresh on provider or role changes. If a pack disappears,
keep its saved references intact, explain what is missing and prevent stale
previews from committing. Rebinding the same compatible pack restores use.

## One request from any interface

The proposed F1 shorthand for the initial field is
`place "Explosive barrel" grid 50 40 spacing 2m`. It opens the same preview
as dragging the grid. Resolve ambiguous names before proceeding. A saved
layout contains versioned data in local coordinates, never a permission
grant, a live object identity or an executable script.

1. **Select and arrange.** Start with one ordinary placeable and a rectangular
   repeat. One row is a line and one cell is single placement. Add rotation,
   selection masks and seeded scatter as shared operations. The existing
   [outdoor scatter](../addons/structures/outdoor_scatter.gd) is a useful
   example of seeded proposals and ground checks. Its fixed pack and
   one-candidate-per-frame loop are unsuitable for bulk placement.
2. **Preview.** Show requested count, footprint, required materials, invalid
   sites by reason and unavailable regions. Draw a batched ghost. Provide
   an explicit way to exclude invalid sites and review the revised count.
   Never silently truncate a pattern or turn an unavailable site into air.
3. **Authorize.** Send a compact pattern, stable source key, version and
   request identity through the [command boundary](../addons/tf_runtime/api/command.gd).
   The host resolves the actor, checks the anchor and permitted extent, and
   enforces the current role, resources and aggregate budgets. Use the same
   rules solo. Keep paid construction separate from privileged free placement.
   A client preview cannot grant reach, waive costs or supply trusted poses.
4. **Prepare and commit.** Follow the existing [construction job](../addons/addon_coop_gameplay/construction_actions.gd)
   and [native placement](../addons/structures/native/prefab_transaction.cpp)
   pattern. Check sizes before expansion. Prepare in bounded native steps,
   testing support, protected actors, overlap within the plan and world,
   collision readiness and publication capacity. Revalidate revisions,
   permissions and costs at commit. A duplicate request returns the same
   result. Cancellation or stale input before commit changes nothing.
5. **Account for the result.** Offer one undo for an unchanged placement
   group. Record the exact collection, instance and creation revision.
   Refuse a conflicting undo after damage, a container change or ID reuse.
   Never rewind a blast, duplicate inventory or remove someone else's work.
   Keep the first implementation within one atomic transaction. If a larger
   job needs multiple commits, require explicit progress, cancellation and
   save/reload semantics for completed portions before supporting that size.

## What stands between 256 and 2,000 barrels

| Current behavior | Adjustment to prove |
|---|---|
| [Local placement](../addons/player_runtime/object_placement.gd) and [co-op](../addons/addon_coop_gameplay/construction_actions.gd) each check a 256-barrel total. | Put capacity checks in one authoritative placement policy used by every route. Count existing, paged-out and reserved placements across actors. Retain the current limit during qualification. |
| [Barrel collision](../addons/player_runtime/combat_barrel.gd) configures a 96 m radius, 256 bodies and eight builds per tick. The entire example fits within 96 m of its centre. | Budget stored instances, visible instances and active collision separately. Prove walking, aiming, shots and interactions across the dense field, including beyond the nearest 256. Reject unsupported density before committing. |
| [Combat](../addons/player_runtime/combat_world.gd) scans resident IDs after each explosion and periodically scans all IDs to recover ignition. | Use the [native region index](../addons/structures/native/object_inspection.cpp) for candidates. Preserve the exact distance predicate and stable ID order. A truncated label query is insufficient. Wait for cold pages, continue bounded searches and recover pending ignition from saved state without recurring world scans. |
| Detonation admission, [saved crater backlog](../addons/player_runtime/combat_barrel.gd) and building damage have separate limits. | Preserve outstanding work when a queue fills. Budget propagation, terrain, water, building damage, presentation and replication independently. Keep ordinary chain timing, damage and excavation semantics. |

With all 2,000 barrels resident and each removed before its scan, a complete
chain would visit 1,999,000 remaining IDs. Only 22,668 unordered pairs on that
flat grid are within range. This is a geometry calculation, not a timing
result. It gives a reference for checking a local search. Count offsets
within two rows and two columns, excluding the source and clipping at edges.

## Delivery order and acceptance

1. **Prove automatic discovery.** Generate a coverage check from the active
   catalogs. For each placeable, require a matching action or a specific
   reason it is unavailable. In a fixture, add a new floor object with an
   unfamiliar key and a wall-only object. Search, pick, preview, console
   completion and role filtering must agree without changing consumer code.
   Reject a wall clock on the ground. Test pack removal and restoration,
   normal launch, Last World and live switching.
2. **Prove one useful tool.** Repeat a chair, fence and barrel with the same
   3 by 4 plan on suitable ground. Check all 12 results, blocked sites,
   cancelled and duplicate requests, stale previews, concurrent users,
   revocation, undo, save/reload and late join. Keep ordinary single placement
   and the existing cap. Start with [world placement](../tests/object_placement_world.gd)
   and [co-op construction](../tests/coop_construction.gd).
3. **Qualify scale separately.** Test the current boundary at 255, 256 and
   257 before running the 2,000-object target in an isolated candidate.
   Compare the connected field with a two-column gap (960 barrels per
   side), a sparse field, a cold page crossing and a save mid-chain with
   terrain busy. Verify every expected ID, pending effect and final terrain
   and building change exactly once. Extend [remote blasts](../tests/combat_remote_blast.gd)
   and [saved world chains](../tests/combat_remote_world.gd).

Follow [frame cost comparisons](FRAME_HEADROOM.md#comparing-system-cost) and
[addon performance checks](MODDING_PERFORMANCE_STANDARD.md). Run unchanged
controls twice first. Compare matched work at supported counts, then report
the new workload separately. Measure candidate visits, collision readiness,
queue age and drain time, CPU, applicable GPU time, allocations, peak memory,
save size and network traffic. Include normal play with the tools closed.
Do not raise a limit on the strength of a successful preview or idle frame rate.
