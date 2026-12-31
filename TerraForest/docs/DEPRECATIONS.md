# Deprecations

[The register](deprecations.json) tracks decisions across the repository.
It covers code, addons, APIs, content and tools. The in-game **Planned
deprecations** section shows player choices only. This register has no
runtime behavior.

## Look up a dependency

From `TerraForest`, run

```powershell
py -3 -B tools/deprecations.py
py -3 -B tools/deprecations.py ranger
py -3 -B tools/deprecations.py architecture/wooden_door/v1
py -3 -B tools/deprecations.py res://mods/bg5_runtime/door_leaf.glb
py -3 -B tools/deprecations.py --check
py -3 -B tools/deprecations.py --staged
```

Search covers IDs, names, stable keys, paths and replacements. Exit code
1 means no match, 2 means invalid data or a failed check. Check the
evidence before treating an unlisted item as a replacement. The registered
paths identify the implementation in scope. Stable keys are lookup aids
and remain valid for saves and gameplay.

| Status | How to use it |
| --- | --- |
| `review` | Record an unresolved candidate and what would settle it. No retirement decision yet. |
| `deprecated` | Avoid new dependencies. Keep existing use working while migrating. Use a successor only where it has been verified. |
| `retired` | No active use remains. Preserve the ID, old paths and evidence. Historical files may remain archived. |

## Record a decision

1. Copy a record in the JSON file. Give it a stable lowercase `id`, a
   `title`, `status`, the date first recorded in `since`, and the `reason`.
   Separate things that can migrate independently. Scope the decision to
   specific assets or behavior, including generated derivatives.
2. List exact repository-relative files in `paths` and supporting records
   in `evidence`. Include optional `keys` for serialized IDs or symbols.
   Describe the `replacement`, its availability and any fallback.
   Use optional `successors` for concrete replacement files. Record the
   trigger, compatibility obligations and closing checks in `remaining`.
3. Update the same record as work progresses. Link open work from
   [foundation status](WORLD_FOUNDATION_STATUS.md). Keep a record after
   removal and link evidence that consumers migrated. Preserve notices
   and update the [license inventory](LICENSE_INVENTORY.md) if scope changes.
4. Run both checks above. The [hook](../../.githooks/pre-commit) verifies
   the staged register, referenced files and continuity of IDs. It reports
   direct path mentions on added source lines for review. It cannot see
   every constructed path, alias or binary reference. Inspect the owning
   catalog and save readers too. For example, the [furniture catalog](../addons/structures/furniture_catalog.gd)
   constructs three mesh paths from their names.

## Art decisions recorded on 31 December 2026

The maintainer confirmed the five [BG5 masters](../authoring/bg5/provenance.json)
and [Ranger vehicle art](../addons/tf_ranger/PROVENANCE.md) as the set to
replace. Their current derivatives remain in use. The [Clyoan source library](../authoring/clyoan/README.md)
provides candidates. The earlier reference generator remains unverified.

| Current art | Evidence in the source GLB | Clyoan candidate |
| --- | --- | --- |
| BG5 door | Analytic reconstruction of `Door-To-Remake-V3.glb`, including a projected wood patch | Weathered Door 02 and Walnut Door 03 |
| Chest | Measured silhouette and newly constructed parts | IRONVAULT M-420 safe, pending a storage design decision |
| Bookshelf | Reference hash, new geometry, UVs and images | Library Bookcase 04 |
| Table | Measured surface fit, new topology and maps | Walnut Table 05 |
| Chair | `WoodenChair.glb` reference and hand-specified topology | Walnut Chair 01B |
| Ranger vehicle | Rebuilt geometry referencing `DragonRing_P3D_1024_00024_(1).glb` | SUV 06 |

The BG5 scope includes all five game prefabs, their twenty maps, the
six portable GLBs and the door motion. The frame is a separate portable
asset. Keep the existing doorway, hinge behavior and persistent identities.
Check the [geometry and motion contract](BG5_RUNTIME_ASSETS.md) and
[vehicle bindings](../addons/tf_ranger/car.gd) before switching. Verify
static and moving states, collision, saves, overrides, old and new worlds,
visuals and [matched system cost](FRAME_HEADROOM.md#comparing-system-cost).
Avoid mapping a wooden recipe, salvage or durability silently to a steel safe.

The [PX9 notes](../addons/characters/runtime/px9/reference/Weapon_Original_SOURCE_NOTES.txt)
identify a TRELLIS.2 reference. The [Astra package](../addons/characters/runtime/px9/PROVENANCE.json)
and [project-authored rifle](../addons/characters/authoring/Ranger.README.md)
are tracked for their superseded presentation. [VORAN and KORVEN](../addons/addon_clyoan_weapons/README.md)
already ship for Survivor first person. Keep the existing weapons for
Original, saved opt-outs and any remaining rigs. Item and ammo IDs stay valid.

There is no blanket decision against BG5 names, GLBs, AI assistance or
Sol/Astra content. [House lights](../addons/house_lights/assets/provenance.json),
[Homestead and outdoor packs](HOMESTEAD_PACKS.md), the [building post](../addons/addon_building_props/CONTENT_ORIGINS.json)
and unrelated art remain outside this decision. The wolf, vegetation
and additional weapon variants are available as sources without retiring
any other project assets.
