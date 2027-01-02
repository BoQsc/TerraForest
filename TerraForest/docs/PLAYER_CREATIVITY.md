# Player creativity through reusable actions

## Scene workshop in a solo world

Enable **Scene workshop** (`example.scene_workshop`) in Addons. The same
workshop works on a new draft and on a draft reopened in the current world.
Selection and repetition use registered models. World construction requires
solo Development mode and flight. The ordinary carried-item and co-op rules
still apply outside this tool, including their 256-barrel placement limit.

### Make Clyoan's field

Hold the backtick key and press **F** once from ordinary play. This switches
on Development mode and flight. Fly over clear space, facing the nearest
cardinal direction along which the field should extend. Allow about 104 m
across and 96 m ahead. The tool builds a level deck, including in midair.
Choose the height carefully. It does not flatten or follow the ground.

1. Open **Esc → Authoring → Scene workshop → New scene**. Choose
   **Explosive Barrel**. Leave X, Y and Z at zero and use **Add object at
   coordinates**. The new object is selected.
2. Choose **Repeat…**. Enter 50 columns, 40 rows and 2 m for both spacings.
   The count includes the original. **Apply to draft** adds 1,999 barrels.
   Undo removes all copies in one step. Redo restores the same layout.
3. Optionally, for a firebreak, set X, Y, Z to 48, 0, 0 and W, H, D to 4, 2, 80.
   **Objects in box** selects the 80 origins at X = 48 or 50. The far face
   at X = 52 is excluded. Choose **Erase selection**. The nearest centres
   across the gap are now 6 m apart. Undo restores those two columns.
4. Choose **Build in world…** and confirm. This changes the world and can
   be saved. **Undo** only edits the draft. The near edge is about 3 m
   ahead and 1–2 m below you. Fly over the clear approach, allow a few
   seconds for collision to load and turn off Development mode to land.
5. Walk between the rows. To start the full chain, stand back on the
   approach about 8 m from the first row and shoot one barrel. The test
   used two handgun hits. Choose **Esc → Player → Fast barrel chain
   reactions** for the faster wave. The default still spaces out blasts.

Click an object in the preview, Shift-click to toggle more, or select from
the list. Repeat treats a mixed selection as one tile, preserving the model
keys, relative positions, rotations and scales. A single row or column
makes a line. The operation rejects invalid spacing, changed drafts and
requests beyond the existing 4,096-object draft limit.

[Model discovery](../addons/tf_authoring/prefab_sources.gd) reads the active
construction choices, addon model providers and carried placeables. A new
model with a registered collection and mesh follows the same path.
Construction presets keep their authored dimensions even when two choices
share a model, as the metal beam and floor panel do. The
[native operation](../addons/structures/native/authoring_document.cpp)
only needs attachment identities and transforms. There is no list of
repeatable objects. Carried-only models remain ineligible for saved
construction variants. A developer can build them directly in solo flight.
No admin override or free multiplayer construction is provided.

### Bounds and collision

- A world layout admits up to 2,048 registered, solid, floor-mounted
  objects on one level, within 108 × 96 × 32 m (width, depth, height).
  Wall mounts, unsupported elevations, mixed block drafts and missing
  models are refused. The existing prefab transaction checks structure
  overlap and publishes once. An edit, change of authority, movement or
  closing the tool can cancel preparation. Leave terrain and actors clear.
- The conservative checks include existing placements of each participating
  model and the floor panels. Each collection must fit within 2,048 bodies
  and 16,384 shapes. A layout also has a combined 16,384-shape limit.
  These limits can reduce the available count in a busy world.
- Registered model collections expand local body and shape capacity as
  demand grows. Activation still uses their distance and per-tick budgets.
  Geometry is shared and a fully covered move keeps the existing bodies.
  Cold pages remain subject to normal streaming and readiness checks.
- Blasts query placement origins in nearby native regions, in stable ID
  order, after waiting for cold neighbours. The strict 6 m test is
  unchanged. Fast chains process up to four blasts per tick under load
  and up to sixteen otherwise. The saved excavation queue holds 4,096
  pending records in the existing format. It can drain after the visuals end.

### Reproduce the checks

Run the [fixture](../tests/creative_repetition.gd) from `TerraForest`.
The [world check](../tests/layout_world.gd) uses the read-only Blue Grove
fixture and checks its file hash. To exercise another compatible existing
save, pass `--layout-source-slot=NAME` after the separator to the world check.

```powershell
py -3 -B tools/run_godot_check.py creative_repetition --timeout 90 --require failures=0 -- --lab-exclusive-runtime --repeat-control
py -3 -B tools/run_godot_check.py creative_repetition --timeout 90 --require failures=0 -- --lab-exclusive-runtime --chain
py -3 -B tools/run_godot_check.py creative_repetition --isolated-render --timeout 90 --require failures=0 -- --lab-exclusive-runtime --capture
py -3 -B tools/check_experience.py --run --id developer.repetition --id developer.world_layout
py -3 -B tools/run_godot_check.py layout_world --isolated-render --timeout 300 --require failures=0 -- --lab-exclusive-runtime
```

Receipts below are local IDs under `reports/checks/`. Each has a
`run.json` and `console.log`. Use the storage registry for archived evidence.

### January 2 measurements

- Unchanged chain controls `20270102T071321779858Z` and
  `20270102T071425857803Z` took 2.137 and 2.053 s for 2,000 blasts,
  1.226 and 1.233 s for the 960-blast firebreak. With native lookup
  (`20270102T072008303922Z`, `20270102T072033425934Z`) they took
  0.658 and 0.812 s, 0.285 and 0.517 s respectively. Identical counts,
  strict boundary and one request per blast. Whole-probe process CPU
  fell from 10.03/9.39 to 5.61/6.86 s. Peak working sets were 432.5/432.7
  and 432.2/431.3 MB. Draft apply and refresh took 37/41 and 36/36 ms.
  This comparison leaves the standalone 256-body control intact.
- `20270102T073850078734Z` repeated all 138 installed pack definitions,
  and checked a new compound model independently. Its 2,000
  bodies used 4,000 shapes with two builds and 3,998 reuses. The test
  also exercises exhaustion of the shape budget alone and snapshot restore.
  The native edit took 16.16 ms median against 43.12 ms for Copy,
  with 1.11 MB of live allocation growth and one undo record.
- The first busy-terrain standard chain blocked (`20270102T072059886087Z`).
  Queuing delayed excavation at either speed fixed it
  (`20270102T073834542237Z`). The first detached workshop failed on a
  missing world (`20270102T072313288823Z`). The guarded host passed all
  49 checks in `20270102T073818442763Z`.
- Initial fast propagation with up to 16 blasts per tick had a 7.01 ms
  p95 for the measured blast and effect step (`20270102T072411237806Z`).
  With the dense budget, private render `20270102T073500892140Z` placed
  the field in 34 frames, with 15.8 MB of live allocation growth.
  2,000 active bodies shared one shape, with zero deferred and zero
  evictions. The scripted body traversed 87.8 m. Two handgun projectiles
  consumed two rounds and ignited one barrel. The wave consumed all
  2,000 in 497 physics ticks. The blast and effect step took 2.89 ms p95
  and 7.63 ms maximum. The 1,504 queued records round-tripped exactly
  and drained in 25.06 s. Process peak working set was 2.45 GB.
  Six GPU samples per view gave medians of 6.63 ms overhead, 5.58 ms
  in the aisle and 6.89 ms above the chain. These are viewport samples,
  taken over short intervals. The earlier overview in
  `20270102T073103739335Z` was rejected because gameplay took the camera.
- The first selectable fixture run picked up the runner's reserved output
  slot (`20270102T074257913169Z`). The input now has its own argument.
  Private render `20270102T074410542838Z` passed 36 checks. The player
  used the normal movement controller and readiness checks for 87.8 m
  through the rows and stopped against a barrel when walking sideways.
  Two rounds ignited one barrel. With the world running, 497 complete
  combat updates took 1.387 s of measured step time over 8.42 s elapsed
  (p95 3.19 ms, max 8.55 ms). The player survived on the approach.
  All 1,504 outstanding requests drained in 25.06 s. The save hash matched.
  The runner reported a 4.02 GiB private commit warning against a 6 GiB
  limit, a 2.31 GiB working set and 1.66 GiB of dedicated GPU memory.
  GPU medians were 6.71, 3.84 and 4.65 ms for the overview, player and
  chain views. The two overview captures use a second viewport.
- The deck was above the ground. This proves queue completion, without
  measuring excavation through soil or nearby buildings. Full save and
  restart mid-wave, packed launch, co-op bulk building, ground-fitting
  placement and arbitrary actor spawning are outside this evidence.

### December 31 draft trial history

- Unchanged workshop round trips passed 66 checks twice
  (`20261231T081945563215Z`, `20261231T082005708405Z`). The first Copy
  fixture failed two pose assertions (`20261231T082144187857Z`). Copy
  appends in reverse order. Using complete power-of-two prefixes fixed the
  input. Unchanged Copy took 52.060 and 51.833 ms (`20261231T082423970856Z`).
- Six alternating pairs in `20261231T084100176825Z` produced identical
  sets of 2,000 poses. Median elapsed time for the native edit was 14.844 ms
  for Repeat against 45.242 ms for 13 Copy edits. History used 267,216 and
  270,528 bytes respectively. Warm live memory deltas were 1,111,380 and
  1,113,304 bytes. These deltas omit transient allocation counts. The whole
  combined test sampled 5,500 ms of process CPU and a peak working set of
  401,260,544 bytes. A complete workshop refresh took 53.431 ms.
- Both routes round-tripped their own draft (264,576 bytes) and native model
  snapshot (112,074 bytes) exactly. Order and checksums differ because Repeat
  appends by row. Preparation took 32 slices of up to 64 models, then one
  commit in the isolated structure store. No player save was loaded.
- Rejected the small field framing in `20261231T083637533382Z`. Inspected the
  corrected `repeat.jpg` and `field.jpg` in `20261231T084055326177Z`.
  One 600 × 340 preview batch took 0.857 ms median GPU time over eight
  redraws after six warm frames. Applying and refreshing took 38.503 ms.
- `20261231T084411336003Z` repeated every one of 110 pack definitions.
  A new key and a rotated, scaled mixed group also worked. The connected
  field produced 2,000 detonations and 2,000 unique terrain requests. The
  split field produced 960 of each with the other 960 barrels intact. Peak
  ignition queues were 158 and 90. The combat fixture applies direct damage
  and advances time explicitly. Its terrain receiver accepts requests without
  digging craters. At the centre, 256 of 2,000 collision bodies were active
  and 1,744 deferred. The split field deferred 1,664.
- `20261231T084829380628Z` passed 121 checks with the ordinary carried-object
  registry. Simulated clicks on opposite corners of the preview verified
  selection, Shift-click and stale confirmation. Disabling and re-enabling
  the workshop returned the exact draft with all 2,000 objects selectable.
- The final isolated render (`20261231T085142795240Z`, 110 checks) also
  covered two presets sharing one model. The field took 0.778 ms median
  GPU time, with 40.533 ms for apply and refresh. The process peaked at
  830,590,976 bytes working set and 274,944,000 bytes dedicated GPU memory.
  The earlier experience run could not acquire the launch lease
  (`20261231T085227815128Z`). Its inputs also predated the preset change.
  The fresh ordinary workshop control (`20261231T085458521003Z`) passed
  all 49 checks with the trial disabled.
- A player runtime library changed between probes, invalidating the first
  full set (`20261231T085458521003Z`, `20261231T090416554696Z`,
  `20261231T091331086824Z`). The rerun of `developer.repetition` under one
  runtime lease passed all 208 checks. Ordinary authoring passed 49
  (`20261231T091422195417Z`), repetition passed 128
  (`20261231T091435420774Z`) and shared authoring passed 31
  (`20261231T091500799851Z`). Headless medians were 14.755 ms for
  Repeat and 42.270 ms for Copy. Applying and refreshing took 39.544 ms.
- After another player runtime rebuild the full 208 checks passed again
  (`20261231T091834958986Z`, `20261231T091858773753Z`,
  `20261231T091926286469Z`). Repeat took 15.020 ms median against 42.131 ms
  for Copy. The workshop apply and refresh took 43.949 ms. Both chain
  results, the collision counts and all 110 pack definitions matched.

## Further ideas for player tools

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
source. The isolated combat checks above cover the first and last rows.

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

## Original constraints and wider placement goals

| Original constraint | Wider goal |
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
